-- =============================================================================
-- Applied to the live project as migration version 20261111193837 (verified:
-- table with RLS+FORCE and zero client grants, five new SECURITY DEFINER
-- functions, provider_complete_order replacement, extended terminal-cleanup
-- trigger, and the expire_price_revisions cron job active every minute).
--
-- تعديل السعر بعد الكشف (Price revision after on-site inspection)
--
-- Problem the threat model addresses:
--   بعد تأكيد العميل للسعر، المزود بيكتشف عطل إضافي عند الوصول. اليوم هذا الفرق
--   بيتفق عليه شفهيًا خارج التطبيق، فلا يوجد أي سجل: لا مبلغ، ولا سبب، ولا موافقة.
--   النتيجة أن أي شكوى تصبح "كلامه ضد كلامه"، وأن المزود الشريف لا يملك دليلًا
--   يحميه من اتهام بالزيادة.
--
-- Rules encoded here:
--   1) مراجعة واحدة فقط لكل طلب (unique على order_id) — لا تفاوض متكرر.
--   2) المزود فقط، وفي حالة confirmed فقط، يقدر يطلب المراجعة.
--   3) الموافقة تحدّث orders.offered_price؛ الرفض لا يغيّر حالة الطلب.
--   4) بعد الرفض يختار المزود: يكمل بالشغل الأصلي بالسعر القديم، أو ينسحب
--      (تفاوض مرفوض) والطلب يصبح rejected_by_provider (حالة موجودة، بلا enum جديد).
--   5) لا يجوز إكمال الطلب وفيه مراجعة معلّقة.
--
-- Access model (matches the hardened admin pattern):
--   RLS enabled + FORCE, zero policies, all table grants revoked. Reachable only
--   through SECURITY DEFINER functions with explicit ownership guards.
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1) order_price_revisions
-- ---------------------------------------------------------------------------
create table if not exists public.order_price_revisions (
  id              uuid primary key default gen_random_uuid(),
  order_id        uuid not null references public.orders(id) on delete cascade,
  provider_id     uuid not null,
  old_price       numeric not null,
  new_price       numeric not null,
  reason          text not null,
  attachments     text[],
  status          text not null default 'pending',
  provider_choice text,
  respond_deadline timestamptz not null default (now() + interval '10 minutes'),
  decided_at      timestamptz,
  created_at      timestamptz not null default now(),
  constraint order_price_revisions_status_chk
    check (status in ('pending', 'approved', 'rejected')),
  constraint order_price_revisions_choice_chk
    check (provider_choice is null
           or (provider_choice in ('continue', 'withdraw') and status = 'rejected')),
  constraint order_price_revisions_price_chk
    check (new_price > 0 and old_price > 0 and new_price <> old_price),
  constraint order_price_revisions_reason_chk
    check (char_length(btrim(reason)) between 3 and 600),
  constraint order_price_revisions_attachments_chk
    check (coalesce(array_length(attachments, 1), 0) <= 5)
);

-- مراجعة واحدة فقط لكل طلب — قرار منتج، وليس مجرد قيد تقني.
create unique index if not exists order_price_revisions_order_uidx
  on public.order_price_revisions (order_id);

alter table public.order_price_revisions enable row level security;
alter table public.order_price_revisions force row level security;

revoke all on table public.order_price_revisions from public, anon, authenticated;

comment on table public.order_price_revisions is
  'سجل تعديل السعر بعد الكشف — وصول فقط عبر دوال SECURITY DEFINER. الصور تُحذف عند تقفيل الطلب.';

-- ---------------------------------------------------------------------------
-- 2) provider_request_price_change
--    المزود المكلّف فقط، والطلب confirmed فقط، ومراجعة واحدة فقط.
-- ---------------------------------------------------------------------------
create or replace function public.provider_request_price_change(
  p_order_id uuid,
  p_new_price numeric,
  p_reason text,
  p_attachments text[] default null
)
returns public.order_price_revisions
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_provider uuid;
  v_owner    uuid;
  v_service  text;
  v_status   public.order_status;
  v_price    numeric;
  v_row      public.order_price_revisions;
  v_url      text;
begin
  select provider_id, car_owner_id, service_type_id, status, offered_price
    into v_provider, v_owner, v_service, v_status, v_price
  from public.orders
  where id = p_order_id;

  if v_provider is null then
    raise exception 'NOT_ASSIGNED';
  end if;
  if auth.uid() is null or v_provider is distinct from auth.uid() then
    raise exception 'NOT_PROVIDER';
  end if;
  if v_status <> 'confirmed' then
    raise exception 'PRICE_REVISION_NOT_ALLOWED';
  end if;
  if p_new_price is null or p_new_price <= 0 or p_new_price = v_price then
    raise exception 'INVALID_PRICE';
  end if;
  if p_reason is null or char_length(btrim(p_reason)) < 3 then
    raise exception 'INVALID_REVISION_REASON';
  end if;

  if coalesce(array_length(p_attachments, 1), 0) > 5 then
    raise exception 'TOO_MANY_ATTACHMENTS';
  end if;

  if p_attachments is not null then
    foreach v_url in array p_attachments loop
      if not public.is_valid_order_attachment(v_url, v_owner) then
        raise exception 'INVALID_ATTACHMENT_URL';
      end if;
    end loop;
  end if;

  begin
    insert into public.order_price_revisions (
      order_id, provider_id, old_price, new_price, reason, attachments, respond_deadline
    ) values (
      p_order_id, v_provider, v_price, p_new_price, btrim(p_reason), p_attachments,
      now() + interval '10 minutes'
    )
    returning * into v_row;
  exception when unique_violation then
    -- مراجعة واحدة لكل طلب: المحاولة الثانية تُرفض بوضوح.
    raise exception 'PRICE_REVISION_EXISTS';
  end;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_owner,
    p_order_id,
    'price_change_request',
    jsonb_build_object(
      'service_type_id', v_service,
      'service_name', (select name_ar from public.service_types st where st.id = v_service),
      'old_price', v_price,
      'new_price', p_new_price,
      'reason', btrim(p_reason),
      'attachments', coalesce(p_attachments, '{}')
    )
  );

  return v_row;
end;
$$;

revoke all on function public.provider_request_price_change(uuid, numeric, text, text[])
  from public, anon;
grant execute on function public.provider_request_price_change(uuid, numeric, text, text[])
  to authenticated;

-- ---------------------------------------------------------------------------
-- 3) owner_respond_price_change
--    الموافقة تحدّث السعر؛ الرفض يترك حالة الطلب كما هي (المزود يقرر بعدها).
-- ---------------------------------------------------------------------------
create or replace function public.owner_respond_price_change(
  p_revision_id uuid,
  p_approve boolean
)
returns public.order_price_revisions
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rev   public.order_price_revisions;
  v_order public.orders;
begin
  select * into v_rev
  from public.order_price_revisions
  where id = p_revision_id;

  if v_rev.id is null then
    raise exception 'REVISION_NOT_FOUND_OR_FORBIDDEN';
  end if;

  select * into v_order
  from public.orders
  where id = v_rev.order_id;

  if auth.uid() is null or v_order.car_owner_id is distinct from auth.uid() then
    raise exception 'REVISION_NOT_FOUND_OR_FORBIDDEN';
  end if;
  if v_rev.status <> 'pending' then
    raise exception 'REVISION_ALREADY_DECIDED';
  end if;
  if v_order.status <> 'confirmed' then
    raise exception 'PRICE_REVISION_NOT_ALLOWED';
  end if;

  if coalesce(p_approve, false) then
    update public.order_price_revisions
    set status = 'approved', decided_at = now()
    where id = v_rev.id
    returning * into v_rev;

    update public.orders
    set offered_price = v_rev.new_price, updated_at = now()
    where id = v_rev.order_id;

    insert into public.notifications (user_id, order_id, type, metadata)
    values (
      v_rev.provider_id,
      v_rev.order_id,
      'price_change_approved',
      jsonb_build_object(
        'service_type_id', v_order.service_type_id,
        'service_name', (select name_ar from public.service_types st
                         where st.id = v_order.service_type_id),
        'old_price', v_rev.old_price,
        'new_price', v_rev.new_price
      )
    );
  else
    update public.order_price_revisions
    set status = 'rejected', decided_at = now()
    where id = v_rev.id
    returning * into v_rev;

    insert into public.notifications (user_id, order_id, type, metadata)
    values (
      v_rev.provider_id,
      v_rev.order_id,
      'price_change_rejected',
      jsonb_build_object(
        'service_type_id', v_order.service_type_id,
        'service_name', (select name_ar from public.service_types st
                         where st.id = v_order.service_type_id),
        'new_price', v_rev.new_price
      )
    );
  end if;

  return v_rev;
end;
$$;

revoke all on function public.owner_respond_price_change(uuid, boolean)
  from public, anon;
grant execute on function public.owner_respond_price_change(uuid, boolean)
  to authenticated;

-- ---------------------------------------------------------------------------
-- 4) provider_decide_after_rejection
--    بعد رفض العميل: يكمل بالشغل الأصلي بالسعر القديم، أو ينسحب.
--    الانسحاب = rejected_by_provider (بلا enum جديد ولا سويتش جديد في العميل).
-- ---------------------------------------------------------------------------
create or replace function public.provider_decide_after_rejection(
  p_order_id uuid,
  p_choice text
)
returns public.orders
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner   uuid;
  v_provider uuid;
  v_service text;
  v_status  public.order_status;
  v_row     public.orders;
  v_rev     public.order_price_revisions;
begin
  select car_owner_id, provider_id, service_type_id, status
    into v_owner, v_provider, v_service, v_status
  from public.orders
  where id = p_order_id;

  if v_provider is null then
    raise exception 'NOT_ASSIGNED';
  end if;
  if auth.uid() is null or v_provider is distinct from auth.uid() then
    raise exception 'NOT_PROVIDER';
  end if;
  if v_status <> 'confirmed' then
    raise exception 'PRICE_REVISION_NOT_ALLOWED';
  end if;
  if p_choice is null or p_choice not in ('continue', 'withdraw') then
    raise exception 'INVALID_REVISION_CHOICE';
  end if;

  select * into v_rev
  from public.order_price_revisions
  where order_id = p_order_id and status = 'rejected';

  if v_rev.id is null then
    raise exception 'REVISION_NOT_FOUND_OR_FORBIDDEN';
  end if;
  if v_rev.provider_choice is not null then
    raise exception 'REVISION_ALREADY_DECIDED';
  end if;

  update public.order_price_revisions
  set provider_choice = p_choice
  where id = v_rev.id;

  if p_choice = 'withdraw' then
    update public.orders
    set status = 'rejected_by_provider', updated_at = now()
    where id = p_order_id
    returning * into v_row;

    insert into public.notifications (user_id, order_id, type, metadata)
    values (
      v_owner,
      p_order_id,
      'order_withdrawn_after_inspection',
      jsonb_build_object(
        'service_type_id', v_service,
        'service_name', (select name_ar from public.service_types st where st.id = v_service)
      )
    );
  else
    select * into v_row from public.orders where id = p_order_id;

    insert into public.notifications (user_id, order_id, type, metadata)
    values (
      v_owner,
      p_order_id,
      'price_change_continued',
      jsonb_build_object(
        'service_type_id', v_service,
        'service_name', (select name_ar from public.service_types st where st.id = v_service),
        'price', v_rev.old_price
      )
    );
  end if;

  return v_row;
end;
$$;

revoke all on function public.provider_decide_after_rejection(uuid, text)
  from public, anon;
grant execute on function public.provider_decide_after_rejection(uuid, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- 5) get_order_price_revision
--    الجدول مقفول (صفر policies) فلا يصلح للقراءة المباشرة أو Realtime؛
--    هذه الدالة هي المسار الوحيد للطرفين في الطلب.
-- ---------------------------------------------------------------------------
create or replace function public.get_order_price_revision(p_order_id uuid)
returns setof public.order_price_revisions
language sql
security definer
set search_path = ''
stable
as $$
  select r.*
  from public.order_price_revisions r
  join public.orders o on o.id = r.order_id
  where r.order_id = p_order_id
    and auth.uid() is not null
    and (o.car_owner_id = auth.uid() or o.provider_id = auth.uid());
$$;

revoke all on function public.get_order_price_revision(uuid) from public, anon;
grant execute on function public.get_order_price_revision(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 6) expire_price_revisions
--    مهلة الرد ١٠ دقايق — تُطبَّق في قاعدة البيانات لا في العميل، لأن المزود
--    واقف مستني والعميل ممكن يقفل التطبيق. تُستدعى من pg_cron كل دقيقة
--    (نفس نمط expire_overdue_orders). الرفض التلقائي لا يغيّر حالة الطلب؛
--    المزود يظل مخيّرًا بين الإكمال بالسعر القديم أو الانسحاب.
-- ---------------------------------------------------------------------------
create or replace function public.expire_price_revisions()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  r       record;
  v_count integer := 0;
begin
  for r in
    select rev.id, rev.order_id, rev.provider_id,
           o.car_owner_id, o.service_type_id
    from public.order_price_revisions rev
    join public.orders o on o.id = rev.order_id
    where rev.status = 'pending'
      and rev.respond_deadline <= now()
  loop
    update public.order_price_revisions
    set status = 'rejected', decided_at = now()
    where id = r.id and status = 'pending';

    if found then
      insert into public.notifications (user_id, order_id, type, metadata)
      values (
        r.provider_id,
        r.order_id,
        'price_change_expired',
        jsonb_build_object(
          'service_type_id', r.service_type_id,
          'service_name', (select name_ar from public.service_types st
                           where st.id = r.service_type_id)
        )
      );

      insert into public.notifications (user_id, order_id, type, metadata)
      values (
        r.car_owner_id,
        r.order_id,
        'price_change_expired',
        jsonb_build_object(
          'service_type_id', r.service_type_id,
          'service_name', (select name_ar from public.service_types st
                           where st.id = r.service_type_id)
        )
      );

      v_count := v_count + 1;
    end if;
  end loop;

  return v_count;
end;
$$;

revoke all on function public.expire_price_revisions() from public, anon, authenticated;

do $$
begin
  if exists (select 1 from cron.job where jobname = 'expire_price_revisions') then
    perform cron.unschedule('expire_price_revisions');
  end if;
end;
$$;

select cron.schedule(
  'expire_price_revisions',
  '* * * * *',
  'select public.expire_price_revisions();'
);

-- ---------------------------------------------------------------------------
-- 7) provider_complete_order — منع الإكمال وفيه مراجعة معلّقة
--    (بقية الجسم مطابقة للنسخة الحالية على اللايف).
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

  -- لا إكمال قبل حسم تعديل السعر: غير كده يُقفل الطلب بالسعر القديم
  -- بينما التفاوض معلّق، ويضيع السجل.
  if exists (
    select 1 from public.order_price_revisions
    where order_id = p_order_id and status = 'pending'
  ) then
    raise exception 'PRICE_REVISION_PENDING';
  end if;

  update public.orders
  set status = 'completed', updated_at = now()
  where id = p_order_id
  returning * into v_row;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_owner,
    p_order_id,
    'order_completed',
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
-- 8) تنظيف المرفقات عند الحالات النهائية
--    السلوك الحالي: trigger بيشتغل على completed/cancelled فقط، والدالة بتمسح
--    orders.attachments + orders.provider_attachments. الطلبات المرفوضة (وهي
--    الحالة النهائية لمسار التفاوض المرفوض) لا تُنظَّف، وكذلك صور المراجعات.
--    التعديل هنا: Trigger يشمل الحالتين المرفوضتين، والدالة (تعديل منفصل في
--    supabase/functions/delete-order-attachments) تحذف صور المراجعات لكل حالة
--    نهائية، وتبقي صور الطلب كما هي (completed/cancelled فقط) لتجنّب تغيير
--    سلوك قائم بلا داعٍ.
-- ---------------------------------------------------------------------------
drop trigger if exists order_terminal_cleanup on public.orders;
create trigger order_terminal_cleanup
  after update of status on public.orders
  for each row
  when (new.status is distinct from old.status
        and new.status = any (array['completed'::public.order_status,
                                    'cancelled'::public.order_status,
                                    'rejected_by_owner'::public.order_status,
                                    'rejected_by_provider'::public.order_status]))
  execute function public.notify_order_terminal_cleanup();

-- =============================================================================
-- Verification (run in a transaction and roll back):
--
--   begin;
--   -- pick a confirmed order owned by a test provider
--   select public.provider_request_price_change('<order>', 450, 'الجنط معوج', null);
--   select public.get_order_price_revision('<order>');
--   select public.owner_respond_price_change('<revision>', false);
--   select public.provider_decide_after_rejection('<order>', 'withdraw');
--   select status from public.orders where id = '<order>';   -- rejected_by_provider
--   rollback;
-- =============================================================================
