-- ============================================================================
--  إغلاق الطلب بمشاركة الطرفين — «أتممت» عند المزوّد، والإغلاق في يد العميل
--  (يُطبَّق بعد 20261130152500 الذي أضاف قيمة awaiting_completion وحدها.)
--
--  القواعد المعتمدة (2026-11-30):
--   * المزوّد يضغط «أتممت» → awaiting_completion + إشعار فوري للعميل.
--   * العميل يختار: «تمّت بشكل مرضي» (إغلاق) أو «عندي مشكلة» (شكوى إلزامية
--     تُعلَّم context='at_closure' والطلب يُغلق برضه). في الحالتين يظهر التقييم.
--     المزوّد لا يعلم بالشكوى (نفس عقد الخصوصية: لا يُبلَّغ المتَّهم إلا بعد
--     تأكيد الإدارة).
--   * العميل السّاكت: تذكير t+30د ثم t+60د ثم كل ساعة، وإغلاق تلقائي مكتمل
--     بعد 24 ساعة. طوال التعليق ممنوع على العميل إنشاء أي طلب جديد — بما فيه
--     النجدة — وحارس BEFORE INSERT على orders يفرض ذلك على السيرفر حتى لو
--     العميل على نسخة تطبيق قديمة.
--   * شكوى المزوّد بعد ساعة تعليق (context='closure_stall') بعلامة تصل للأدمن
--     ومعه زرار «إغلاق إداري»: يغلق الطلب مكتملًا + تحذير تلقائي للعميل
--     (مخالفة سلوك التطبيق) + إشعار للطرفين + سجل تدقيق.
--   * get_order_contact يسمح أيضًا بحالة awaiting_completion (المزوّد يتابع
--     العميل لإتمام الإغلاق؛ الرقم لم يُكشف إلا بعد confirmed أصلاً).
--
--  threat model:
--   * كل الدوال SECURITY DEFINER بـ search_path='' وREVOKE ثم GRANT محدد.
--   * لا يغيّر حالة الطلب إلا مالكه (تأكيد) أو cron مؤمّن أو admin عبر
--     assert_admin() — لا سياسات UPDATE مباشرة على orders للعميل.
--   * شكوى الإغلاق عند العميل تُنشأ ذريًّا مع الإغلاق في دالة واحدة حتى لا
--     يبقى طلب مغلق بلا شكوى أو شكوى بلا إغلاق.
--   * الإغلاق الإداري لا يعمل إلا على طلب معلّق فعلاً وعليه شكوى تعليق
--     مفتوحة — لا «إغلاق عشوائي» من اللوحة.
-- ============================================================================

-- ---------------------------------------------------------------------------
-- 1) أعمدة التتبع على الطلب
-- ---------------------------------------------------------------------------
alter table public.orders
  add column if not exists completion_requested_at  timestamptz,
  add column if not exists completion_confirmed_at  timestamptz,
  add column if not exists completion_reminders_sent smallint not null default 0,
  add column if not exists completion_last_reminder_at timestamptz;

comment on column public.orders.completion_requested_at is
  'لحظة ضغط المزوّد «أتممت» ودخول الطلب awaiting_completion.';
comment on column public.orders.completion_confirmed_at is
  'لحظة خروج الطلب من التعليق إلى completed (تأكيد عميل / إغلاق تلقائي / إغلاق إداري).';

create index if not exists orders_owner_awaiting_completion_idx
  on public.orders (car_owner_id)
  where status = 'awaiting_completion';

-- ---------------------------------------------------------------------------
-- 2) سياق الشكوى: شكوى عند الإغلاق أم شكوى تعليق إغلاق؟
-- ---------------------------------------------------------------------------
alter table public.order_reports
  add column if not exists context text;

alter table public.order_reports
  drop constraint if exists order_reports_context_check;
alter table public.order_reports
  add constraint order_reports_context_check
  check (context is null or context in ('at_closure', 'closure_stall'));

comment on column public.order_reports.context is
  'at_closure = العميل قال «عندي مشكلة» أثناء تأكيد الإغلاق، closure_stall = المزوّد شكا من صمت العميل بعد ساعة تعليق.';

-- ---------------------------------------------------------------------------
-- 3) حدث الطلب الجديد: completion_requested
-- ---------------------------------------------------------------------------
do $$
declare
  c record;
begin
  -- الاسم الافتراضي للقيد قد يختلف؛ نحذف أي قيد check على العمود event يذكر
  -- الأحداث القديمة، ثم نضيف القيد الموسّع باسم صريح.
  for c in
    select conname from pg_constraint
     where conrelid = 'public.order_events'::regclass
       and contype = 'c'
       and pg_get_constraintdef(oid) like '%notified%'
  loop
    execute format('alter table public.order_events drop constraint %I', c.conname);
  end loop;
end $$;

alter table public.order_events
  drop constraint if exists order_events_event_check_v2;
alter table public.order_events add constraint order_events_event_check_v2
  check (event in (
    'notified','viewed','priced','confirmed','completed',
    'rejected_provider','rejected_owner','cancelled',
    'completion_requested'
  ));

create or replace function public.record_order_status_event()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_event text;
begin
  v_event := case new.status
    when 'priced' then 'priced'
    when 'confirmed' then 'confirmed'
    when 'awaiting_completion' then 'completion_requested'
    when 'completed' then 'completed'
    when 'rejected_by_provider' then 'rejected_provider'
    when 'rejected_by_owner' then 'rejected_owner'
    when 'cancelled' then 'cancelled'
    else null
  end;
  if v_event is null then
    return new;
  end if;
  insert into public.order_events (order_id, event, actor_id)
  values (new.id, v_event, auth.uid());
  return new;
end;
$$;

-- ---------------------------------------------------------------------------
-- 4) provider_complete_order — من «مؤكد» إلى «معلّق بانتظار العميل».
--    بقية الحروسة كما هي حرفيًا: تعديل سعر معلّق يمنع الإتمام، وموقع حديث
--    للطرفين شرط (5 دقائق للمزوّد / 15 دقيقة للعميل).
-- ---------------------------------------------------------------------------
create or replace function public.provider_complete_order(p_order_id uuid)
returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner uuid;
  v_service text;
  v_row public.orders;
begin
  select car_owner_id, service_type_id into v_owner, v_service
  from public.orders where id = p_order_id;

  if not exists (
    select 1 from public.orders
    where id = p_order_id and provider_id = auth.uid() and status = 'confirmed'
  ) then
    raise exception 'NOT_CONFIRMED_OR_NOT_PROVIDER';
  end if;

  if exists (
    select 1 from public.order_price_revisions
    where order_id = p_order_id and status = 'pending'
  ) then
    raise exception 'PRICE_REVISION_PENDING';
  end if;

  if not exists (
    select 1 from public.order_provider_locations l
    where l.order_id = p_order_id
      and l.updated_at > now() - interval '5 minutes'
  ) then
    raise exception 'PROVIDER_LOCATION_STALE';
  end if;

  if not exists (
    select 1 from public.order_live_locations l
    where l.order_id = p_order_id
      and l.updated_at > now() - interval '15 minutes'
  ) then
    raise exception 'OWNER_LOCATION_STALE';
  end if;

  update public.orders
  set status = 'awaiting_completion',
      completion_requested_at = now(),
      completion_reminders_sent = 0,
      completion_last_reminder_at = null,
      updated_at = now()
  where id = p_order_id
  returning * into v_row;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_owner,
    p_order_id,
    'order_completion_request',
    jsonb_build_object(
      'service_type_id', v_service,
      'service_name', (select name_ar from public.service_types st where st.id = v_service)
    )
  );

  return v_row;
end;
$$;

revoke all on function public.provider_complete_order(uuid) from public, anon;
grant execute on function public.provider_complete_order(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 5) owner_confirm_order_completion — قرار العميل: إغلاق (مع شكوى اختيارية).
--    الشكوى هنا إلزامية النص عند اختيارها (نفس عقد submit_order_report)
--    وتُسجَّل ذريًّا مع الإغلاق في نفس الترانزاكشن.
-- ---------------------------------------------------------------------------
create or replace function public.owner_confirm_order_completion(
  p_order_id uuid,
  p_category text default null,
  p_body     text default null
)
returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid    uuid := auth.uid();
  v_order  public.orders%rowtype;
  v_cat    text := nullif(btrim(coalesce(p_category, '')), '');
  v_body   text := nullif(btrim(coalesce(p_body, '')), '');
  v_report uuid;
  v_row    public.orders;
begin
  if v_uid is null then
    raise exception 'UNAUTHENTICATED';
  end if;

  select * into v_order from public.orders where id = p_order_id for update;
  if not found then
    raise exception 'ORDER_NOT_FOUND';
  end if;
  if v_order.car_owner_id <> v_uid then
    raise exception 'NOT_OWNER';
  end if;
  if v_order.status <> 'awaiting_completion' then
    raise exception 'ORDER_NOT_AWAITING';
  end if;
  if v_order.provider_id is null then
    raise exception 'NO_PROVIDER';
  end if;

  if v_cat is not null then
    if v_cat not in ('no_show', 'price_mismatch', 'wrong_service',
                     'rude', 'safety', 'fraud', 'other') then
      raise exception 'INVALID_REPORT_CATEGORY';
    end if;
    if v_body is null or char_length(v_body) < 10 then
      raise exception 'REPORT_BODY_TOO_SHORT';
    end if;
    if char_length(v_body) > 1500 then
      raise exception 'REPORT_BODY_TOO_LONG';
    end if;

    insert into public.order_reports (
      order_id, reporter_id, reporter_role, accused_id, accused_role,
      category, body, context
    )
    values (
      p_order_id, v_uid, 'owner', v_order.provider_id, 'provider',
      v_cat, v_body, 'at_closure'
    )
    on conflict (order_id, reporter_id) do update
      set category   = excluded.category,
          body       = excluded.body,
          context    = 'at_closure',
          created_at = now()
      where public.order_reports.status = 'open'
    returning id into v_report;
  end if;

  update public.orders
  set status = 'completed',
      completion_confirmed_at = now(),
      updated_at = now()
  where id = p_order_id
  returning * into v_row;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_order.provider_id,
    p_order_id,
    'order_completed',
    jsonb_build_object(
      'service_type_id', v_order.service_type_id,
      'service_name', (select name_ar from public.service_types st where st.id = v_order.service_type_id)
    )
  );

  return v_row;
end;
$$;

revoke all on function public.owner_confirm_order_completion(uuid, text, text) from public, anon;
grant execute on function public.owner_confirm_order_completion(uuid, text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 6) submit_order_report — إضافة سياق الشكوى (اختياري، افتراضيًا null).
--    closure_stall: للمزوّد فقط، على طلب معلّق فعلاً، وبعد ساعة من طلب الإتمام.
--    الحالات القابلة للتبليغ تشمل الآن awaiting_completion.
-- ---------------------------------------------------------------------------
drop function if exists public.submit_order_report(uuid, text, text);

create or replace function public.submit_order_report(
  p_order_id uuid,
  p_category text,
  p_body     text,
  p_context  text default null
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid      uuid := auth.uid();
  v_order    public.orders%rowtype;
  v_role     text;
  v_accused  uuid;
  v_acc_role text;
  v_category text := nullif(btrim(coalesce(p_category, '')), '');
  v_body     text := nullif(btrim(coalesce(p_body, '')), '');
  v_context  text := nullif(btrim(coalesce(p_context, '')), '');
  v_id       uuid;
begin
  if v_uid is null then
    raise exception 'UNAUTHENTICATED';
  end if;

  select * into v_order from public.orders where id = p_order_id;
  if not found then
    raise exception 'ORDER_NOT_FOUND';
  end if;

  if v_order.car_owner_id = v_uid then
    v_role     := 'owner';
    v_accused  := v_order.provider_id;
    v_acc_role := 'provider';
  elsif v_order.provider_id = v_uid then
    v_role     := 'provider';
    v_accused  := v_order.car_owner_id;
    v_acc_role := 'owner';
  else
    raise exception 'NOT_REPORT_PARTICIPANT';
  end if;

  if v_accused is null then
    raise exception 'NO_COUNTERPARTY';
  end if;

  if v_order.status not in ('priced', 'confirmed', 'awaiting_completion',
                            'completed', 'cancelled',
                            'rejected_by_provider', 'rejected_by_owner') then
    raise exception 'ORDER_NOT_REPORTABLE';
  end if;

  if v_category is null or v_category not in ('no_show', 'price_mismatch', 'wrong_service',
                                              'rude', 'safety', 'fraud', 'other') then
    raise exception 'INVALID_REPORT_CATEGORY';
  end if;

  if v_body is null or char_length(v_body) < 10 then
    raise exception 'REPORT_BODY_TOO_SHORT';
  end if;
  if char_length(v_body) > 1500 then
    raise exception 'REPORT_BODY_TOO_LONG';
  end if;

  if v_context is not null then
    if v_context <> 'closure_stall' then
      raise exception 'INVALID_REPORT_CONTEXT';
    end if;
    if v_role <> 'provider' then
      raise exception 'NOT_REPORT_PARTICIPANT';
    end if;
    if v_order.status <> 'awaiting_completion' then
      raise exception 'ORDER_NOT_REPORTABLE';
    end if;
    if v_order.completion_requested_at is null
       or v_order.completion_requested_at > now() - interval '1 hour' then
      raise exception 'COMPLAINT_TOO_EARLY';
    end if;
  end if;

  insert into public.order_reports (
    order_id, reporter_id, reporter_role, accused_id, accused_role,
    category, body, context
  )
  values (p_order_id, v_uid, v_role, v_accused, v_acc_role, v_category, v_body, v_context)
  returning id into v_id;

  return v_id;
exception
  when unique_violation then
    raise exception 'REPORT_ALREADY_SUBMITTED';
end;
$$;

revoke all on function public.submit_order_report(uuid, text, text, text) from public, anon, authenticated;
grant execute on function public.submit_order_report(uuid, text, text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 7) حارس السيرفر: لا طلب جديد (ولا نجدة) والعميل عنده طلب معلّق.
--    على مستوى الجدول نفسه حتى يغطي كل مسارات الإنشاء الحالية والمستقبلية.
--    (النجدة تُدرج pending أيضًا، فتُحجب بنفس الشرط.)
-- ---------------------------------------------------------------------------
create or replace function public.enforce_no_new_order_while_awaiting_closure()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if new.status = 'pending' and exists (
    select 1 from public.orders o
    where o.car_owner_id = new.car_owner_id
      and o.status = 'awaiting_completion'
  ) then
    raise exception 'ORDER_CLOSURE_REQUIRED';
  end if;
  return new;
end;
$$;

revoke all on function public.enforce_no_new_order_while_awaiting_closure() from public, anon, authenticated;

drop trigger if exists trg_orders_enforce_closure_required on public.orders;
create trigger trg_orders_enforce_closure_required
before insert on public.orders
for each row
execute function public.enforce_no_new_order_while_awaiting_closure();

-- ---------------------------------------------------------------------------
-- 8) الإغلاق الإداري — الطلب مكتمل + تحذير تلقائي للعميل + إشعار للطرفين
--    + سجل تدقيق. لا يعمل إلا على طلب معلّق وعليه شكوى تعليق إغلاق مفتوحة.
-- ---------------------------------------------------------------------------
create or replace function public.admin_force_close_order(
  p_order_id  uuid,
  p_report_id uuid default null,
  p_note      text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_order    public.orders%rowtype;
  v_report   public.order_reports%rowtype;
  v_note     text := nullif(btrim(coalesce(p_note, '')), '');
  v_warning  uuid;
  v_body     text;
  v_service  text;
begin
  perform public.assert_admin();

  select * into v_order from public.orders where id = p_order_id for update;
  if not found then
    raise exception 'ORDER_NOT_FOUND';
  end if;
  if v_order.status <> 'awaiting_completion' then
    raise exception 'ORDER_NOT_AWAITING';
  end if;

  select * into v_report
  from public.order_reports r
  where r.order_id = p_order_id
    and r.context = 'closure_stall'
    and (p_report_id is null or r.id = p_report_id)
  order by r.created_at desc
  limit 1;

  if not found then
    raise exception 'NO_OPEN_CLOSURE_COMPLAINT';
  end if;

  if v_note is not null and char_length(v_note) > 500 then
    raise exception 'ADMIN_NOTE_TOO_LONG';
  end if;

  v_body := coalesce(
    v_note,
    'مخالفة سلوك التطبيق: لم يؤكّد العميل إغلاق الطلب بعد إتمام الخدمة رغم تذكيرات الإغلاق. أُغلق الطلب إداريًا بالسلامة.'
  );

  -- لو الأدمن أكّد الشكوى قبل الإغلاق الإداري فالتحذير موجود بالفعل — لا
  -- نكرّره، ونعيد استخدام نفس التحذير المرتبط بالبلاغ.
  if v_report.status = 'open' then
    insert into public.account_warnings (user_id, report_id, category, message, issued_by)
    values (v_order.car_owner_id, v_report.id, 'other', v_body, auth.uid())
    returning id into v_warning;
  else
    v_warning := v_report.warning_id;
  end if;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_order.car_owner_id,
    p_order_id,
    'account_warning',
    jsonb_build_object(
      'title',    'تحذير من إدارة محور',
      'body',     v_body,
      'note',     v_body,
      'category', 'other',
      'order_id', p_order_id,
      'report_id', v_report.id
    )
  );

  update public.orders
  set status = 'completed',
      completion_confirmed_at = now(),
      updated_at = now()
  where id = p_order_id
  returning * into v_order;

  select name_ar into v_service from public.service_types where id = v_order.service_type_id;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_order.car_owner_id,
    p_order_id,
    'order_completed',
    jsonb_build_object('service_type_id', v_order.service_type_id, 'service_name', v_service)
  );

  if v_order.provider_id is not null then
    insert into public.notifications (user_id, order_id, type, metadata)
    values (
      v_order.provider_id,
      p_order_id,
      'order_completed',
      jsonb_build_object('service_type_id', v_order.service_type_id, 'service_name', v_service)
    );
  end if;

  update public.order_reports
  set status     = 'confirmed',
      admin_note = coalesce(admin_note, v_note),
      decided_by = coalesce(decided_by, auth.uid()),
      decided_at = coalesce(decided_at, now()),
      warning_id = coalesce(warning_id, v_warning)
  where id = v_report.id;

  insert into public.admin_audit_log (admin_id, action, target_user_id, details)
  values (
    auth.uid(),
    'force_close_order',
    v_order.car_owner_id,
    jsonb_build_object(
      'order_id',   p_order_id,
      'report_id',  v_report.id,
      'warning_id', v_warning,
      'note',       v_note
    )
  );

  return jsonb_build_object(
    'order_id',   p_order_id,
    'status',     'completed',
    'report_id',  v_report.id,
    'warning_id', v_warning
  );
end;
$$;

revoke all on function public.admin_force_close_order(uuid, uuid, text) from public, anon, authenticated;
grant execute on function public.admin_force_close_order(uuid, uuid, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 9) معالجة التعليق: تذكيرات 30د/60د/كل ساعة + إغلاق تلقائي مكتمل بعد 24 ساعة.
--    cron فقط (لا صلاحية للعميل)؛ التذكيرات تُدرج notifications فيتولى trigger
--    الإرسال الفوري (FCM) عنها.
-- ---------------------------------------------------------------------------
create or replace function public.process_awaiting_completion_orders()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  r        record;
  v_done   integer := 0;
begin
  for r in
    select * from public.orders
     where status = 'awaiting_completion'
     order by completion_requested_at
     for update skip locked
  loop
    -- (أ) الإغلاق التلقائي بعد 24 ساعة — بلا تحذير، إغلاق + إشعار للطرفين.
    if r.completion_requested_at is not null
       and r.completion_requested_at <= now() - interval '24 hours' then
      update public.orders
         set status = 'completed',
             completion_confirmed_at = now(),
             updated_at = now()
       where id = r.id;

      insert into public.notifications (user_id, order_id, type, metadata)
      values (
        r.car_owner_id, r.id, 'order_completed',
        jsonb_build_object(
          'service_type_id', r.service_type_id,
          'service_name', (select name_ar from public.service_types st where st.id = r.service_type_id)
        )
      );
      if r.provider_id is not null then
        insert into public.notifications (user_id, order_id, type, metadata)
        values (
          r.provider_id, r.id, 'order_completed',
          jsonb_build_object(
            'service_type_id', r.service_type_id,
            'service_name', (select name_ar from public.service_types st where st.id = r.service_type_id)
          )
        );
      end if;

      v_done := v_done + 1;
      continue;
    end if;

    -- (ب) التذكيرات: 30د ثم 60د ثم كل ساعة (كرون كل 5 دقائق).
    if (r.completion_reminders_sent = 0
        and r.completion_requested_at <= now() - interval '30 minutes')
       or (r.completion_reminders_sent = 1
           and r.completion_requested_at <= now() - interval '60 minutes')
       or (r.completion_reminders_sent >= 2
           and r.completion_last_reminder_at is not null
           and r.completion_last_reminder_at <= now() - interval '60 minutes') then
      insert into public.notifications (user_id, order_id, type, metadata)
      values (
        r.car_owner_id, r.id, 'order_completion_reminder',
        jsonb_build_object(
          'service_type_id', r.service_type_id,
          'service_name', (select name_ar from public.service_types st where st.id = r.service_type_id)
        )
      );

      update public.orders
         set completion_reminders_sent  = completion_reminders_sent + 1,
             completion_last_reminder_at = now()
       where id = r.id;

      v_done := v_done + 1;
    end if;
  end loop;

  return v_done;
end;
$$;

revoke all on function public.process_awaiting_completion_orders() from public, anon, authenticated;
grant execute on function public.process_awaiting_completion_orders() to service_role;

do $$
begin
  perform cron.unschedule('process-awaiting-completion-orders');
exception when others then
  null; -- الجدولة غير موجودة بعد
end $$;

select cron.schedule(
  'process-awaiting-completion-orders',
  '*/5 * * * *',
  'select public.process_awaiting_completion_orders();'
);

-- ---------------------------------------------------------------------------
-- 10) الشكاوى للإدارة: إظهار السياق (عند الإغلاق / تعليق إغلاق).
-- ---------------------------------------------------------------------------
-- إضافة عمود context إلى RETURNS TABLE تغيّر توقيع الإرجاع، فلا بد من الحذف
-- أولاً (CREATE OR REPLACE لا يغيّر نوع الإرجاع).
drop function if exists public.admin_list_reports(text, text, integer, integer);

create or replace function public.admin_list_reports(
  p_status    text    default null,
  p_search    text    default null,
  p_page      integer default 1,
  p_page_size integer default 25
)
returns table (
  id                      uuid,
  status                  text,
  category                text,
  context                 text,
  body                    text,
  order_id                uuid,
  order_status            text,
  service_name            text,
  reporter_id             uuid,
  reporter_name           text,
  reporter_role           text,
  accused_id              uuid,
  accused_name            text,
  accused_role            text,
  accused_banned          boolean,
  accused_confirmed_count bigint,
  order_created_at        timestamptz,
  created_at              timestamptz,
  decided_at              timestamptz,
  total_count             bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_page   int  := greatest(coalesce(p_page, 1), 1);
  v_size   int  := least(greatest(coalesce(p_page_size, 25), 1), 100);
  v_status text := nullif(btrim(coalesce(p_status, '')), '');
  v_search text := nullif(btrim(coalesce(p_search, '')), '');
begin
  perform public.assert_admin();

  if v_status is not null and v_status not in ('open', 'confirmed', 'dismissed') then
    raise exception 'REPORT_INVALID_STATUS';
  end if;

  return query
  select r.id, r.status, r.category, r.context, r.body,
         r.order_id, o.status::text, st.name_ar,
         r.reporter_id, rp.full_name, r.reporter_role,
         r.accused_id, ap.full_name, r.accused_role,
         exists (
           select 1 from auth.users u
           where u.id = r.accused_id
             and u.banned_until is not null
             and u.banned_until > now()) as accused_banned,
         (select count(*) from public.order_reports x
           where x.accused_id = r.accused_id and x.status = 'confirmed') as accused_confirmed_count,
         o.created_at, r.created_at, r.decided_at,
         count(*) over () as total_count
  from public.order_reports r
  join public.orders o    on o.id = r.order_id
  left join public.service_types st on st.id = o.service_type_id
  left join public.profiles rp on rp.id = r.reporter_id
  left join public.profiles ap on ap.id = r.accused_id
  where (v_status is null or r.status = v_status)
    and (v_search is null
         or rp.full_name ilike '%' || v_search || '%'
         or ap.full_name ilike '%' || v_search || '%'
         or r.body      ilike '%' || v_search || '%')
  order by
    case when r.context = 'closure_stall' and r.status = 'open' then 0 else 1 end,
    case when r.status = 'open' then 0 else 1 end,
    r.created_at desc,
    r.id desc
  limit v_size offset (v_page - 1) * v_size;
end;
$$;

revoke all on function public.admin_list_reports(text, text, integer, integer) from public, anon, authenticated;
grant execute on function public.admin_list_reports(text, text, integer, integer) to authenticated;

create or replace function public.admin_get_report(p_report_id uuid)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_report public.order_reports%rowtype;
  v_order  public.orders%rowtype;
  v_open_stall boolean;
begin
  perform public.assert_admin();

  select * into v_report from public.order_reports where id = p_report_id;
  if not found then
    raise exception 'REPORT_NOT_FOUND';
  end if;

  select * into v_order from public.orders where id = v_report.order_id;

  -- يبقى متاحاً بعد تأكيد الشكوى أيضاً: الإغلاق الإداري يستكمل نفس التحذير
  -- بدل تكراره (زر الإغلاق لا يختفي لمجرد ضغط «تأكيد الشكوى» أولاً).
  select exists (
    select 1 from public.order_reports r
    where r.order_id = v_report.order_id
      and r.context = 'closure_stall'
      and r.status in ('open', 'confirmed')
  ) into v_open_stall;

  return jsonb_build_object(
    'report', jsonb_build_object(
      'id',            v_report.id,
      'order_id',      v_report.order_id,
      'status',        v_report.status,
      'category',      v_report.category,
      'context',       v_report.context,
      'body',          v_report.body,
      'reporter_id',   v_report.reporter_id,
      'reporter_role', v_report.reporter_role,
      'accused_id',    v_report.accused_id,
      'accused_role',  v_report.accused_role,
      'admin_note',    v_report.admin_note,
      'decided_at',    v_report.decided_at,
      'warning_id',    v_report.warning_id,
      'created_at',    v_report.created_at
    ),
    'order', jsonb_build_object(
      'id',         v_order.id,
      'status',     v_order.status::text,
      'service',    (select name_ar from public.service_types where id = v_order.service_type_id),
      'price',      v_order.offered_price,
      'currency',   v_order.currency,
      'notes',      v_order.notes,
      'provider_notes', v_order.provider_notes,
      'attachments',v_order.attachments,
      'provider_attachments', v_order.provider_attachments,
      'eta_minutes',v_order.eta_minutes,
      'address',    v_order.address_text,
      'created_at', v_order.created_at,
      'updated_at', v_order.updated_at,
      'completion_requested_at', v_order.completion_requested_at
    ),
    'can_force_close', v_open_stall and v_order.status = 'awaiting_completion',
    'reporter', public.admin_user_risk_profile(v_report.reporter_id),
    'accused',  public.admin_user_risk_profile(v_report.accused_id),
    'events', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'event',      e.event,
        'actor_id',   e.actor_id,
        'created_at', e.created_at
      ) order by e.created_at), '[]'::jsonb)
      from (
        select * from public.order_events
        where order_id = v_report.order_id
        order by created_at desc
        limit 20
      ) e
    ),
    'warnings', (
      select coalesce(jsonb_agg(jsonb_build_object(
        'id',         w.id,
        'category',   w.category,
        'message',    w.message,
        'report_id',  w.report_id,
        'created_at', w.created_at
      ) order by w.created_at desc), '[]'::jsonb)
      from (
        select * from public.account_warnings
        where user_id = v_report.accused_id
        order by created_at desc
        limit 10
      ) w
    )
  );
end;
$$;

revoke all on function public.admin_get_report(uuid) from public, anon, authenticated;
grant execute on function public.admin_get_report(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 11) هاتف العميل: يُضاف awaiting_completion — المزوّد يحتاج متابعة العميل
--     لإتمام الإغلاق، وهو مرحلة لاحقة للتأكيد نفسه (لا توسيع للخصوصية:
--     الرقم لا يصل إلا بعد confirmed أصلاً).
-- ---------------------------------------------------------------------------
create or replace function public.get_order_contact(p_order_id uuid)
returns text
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_provider_id uuid;
  v_owner_id    uuid;
  v_status      text;
  v_unit_id     uuid;
  v_phone       text;
begin
  if auth.uid() is null then
    return null;
  end if;

  select o.provider_id, o.car_owner_id, o.status, o.unit_id
    into v_provider_id, v_owner_id, v_status, v_unit_id
  from public.orders o
  where o.id = p_order_id;

  if not found then
    return null;
  end if;
  if v_status not in ('confirmed', 'awaiting_completion') then
    return null;
  end if;
  if v_provider_id is null then
    return null;
  end if;

  if v_provider_id <> auth.uid() then
    if v_unit_id is null or not exists (
      select 1
      from public.provider_units u
      where u.id = v_unit_id
        and u.driver_id = auth.uid()
        and u.status = 'active'
    ) then
      return null;
    end if;
  end if;

  select p.phone_number
    into v_phone
  from public.profiles p
  where p.id = v_owner_id;

  return v_phone;
end;
$function$;

-- ---------------------------------------------------------------------------
-- 12) التسجيل اليدوي (تطبيق عبر SQL Editor): اسم الملف يطابق النسخة المسجلة.
-- ---------------------------------------------------------------------------
insert into supabase_migrations.schema_migrations (version, name)
values ('20261130152600', 'order_completion_two_party_close')
on conflict (version) do nothing;

-- ============================================================================
-- VERIFICATION (read-only; نفّذها بعد التطبيق)
-- ============================================================================
-- (a) القيمة الجديدة:
--     select enumlabel from pg_enum e
--      join pg_type t on t.oid = e.enumtypid
--     where t.typname = 'order_status'
--     order by e.enumsortorder;
--     -- expect: … completed, awaiting_completion
--
-- (b) الأعمدة والقيود:
--     select column_name from information_schema.columns
--      where table_schema='public' and table_name='orders'
--        and column_name like 'completion_%';
--     -- expect: 4 صفوف
--     select conname from pg_constraint
--      where conrelid='public.order_reports'::regclass and conname like '%context%';
--     -- expect: order_reports_context_check
--
-- (c) الدوال والصلاحيات:
--     select p.proname, p.prosecdef, pg_get_function_identity_arguments(p.oid)
--       from pg_proc p
--      where p.oid in (
--        'public.owner_confirm_order_completion(uuid,text,text)'::regprocedure,
--        'public.admin_force_close_order(uuid,uuid,text)'::regprocedure,
--        'public.submit_order_report(uuid,text,text,text)'::regprocedure,
--        'public.process_awaiting_completion_orders()'::regprocedure);
--     -- expect: prosecdef = true للجميع، والتوقيعات كما هي.
--     select grantee, privilege_type from information_schema.routine_privileges
--      where routine_name='process_awaiting_completion_orders';
--     -- expect: لا anon ولا authenticated (service_role فقط).
--
-- (d) الكرون والحارس:
--     select jobname, schedule, active from cron.job
--      where jobname='process-awaiting-completion-orders';
--     -- expect: '*/5 * * * *', active=true
--     select tgname from pg_trigger
--      where tgrelid='public.orders'::regclass
--        and tgname='trg_orders_enforce_closure_required';
--     -- expect: صف واحد
--
-- (e) بيانات قديمة سليمة:
--     select count(*) from public.orders where status='awaiting_completion';
--     -- expect: 0 مباشرة بعد التطبيق
-- ============================================================================
