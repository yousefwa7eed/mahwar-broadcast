-- =============================================================================
-- مركز التحكم — إلغاء إجباري للطلب + حذف تعليق مع أرشفة
--
-- طُبِّق على المشروع الحي كترحيل 20261201040755 (عبر MCP، والنسخة هي لحظة
-- التطبيق نفسها). الثلاث دوال موجودة على الحي ومُقيَّدة بـ assert_admin.
--
-- داخله ٣ دوال:
--   1) admin_force_cancel_order (جديدة) — إلغاء إداري لأي طلب نشط
--      (pending / priced / confirmed / awaiting_completion). يضع الطلب
--      cancelled عبر نفس مسار الإلغاء (فالتريجرات تسجّل order_event وتنظّف
--      المواقع الحية)، يوقف أي إرسال SOS معلّق لو الطلب طوارئ، ويُرسل إشعار
--      «order_cancelled» للطرفين نصّه = سبب الإدارة نفسه (metadata.admin_note)،
--      ثم يسجّل العملية في admin_audit_log. الطلب المكتمل/الملغي/المرفوض
--      لا يُلمس.
--   2) admin_delete_rating (جديدة) — حذف نهائي لأي تقييم/تعليق أيا كانت
--      حالته (pending/approved/rejected)، مع أرشفة نسخته كاملة (النجوم،
--      نص التعليق، حالة المراجعة) في admin_audit_log قبل الحذف — فالسجل
--      يبقى فيه الدليل بعد اختفاء التعليق من التطبيق.
--      متوسط تقييم المزود محسوب لحظيًا من ratings، فالحذف يحدّثه تلقائيًا.
--   3) admin_list_rating_reviews — إعادة إنشاء بفلتر اختياري p_provider_id
--      لعرض كل تقييمات مزوّد واحد من ملفه في اللوحة. بدون الفلتر سلوكها
--      كما هو، فلا يتأثر تبويب «تقييمات مشكوك فيها» الحالي.
--
-- ملاحظة أمنية: الثلاثة SECURITY DEFINER + assert_admin (aal2) مثل بقية
-- admin_*، والتنفيذ ممنوع على anon — الحارس الحقيقي داخل الدالة نفسها.
-- حذف التقييم عميل cascade على review_reports المرتبطة به (FK موجودة).
-- =============================================================================

-- ---------------------------------------------------------------------------
-- 1) إلغاء إجباري لأي طلب نشط + رسالة للطرفين
-- ---------------------------------------------------------------------------
create or replace function public.admin_force_cancel_order(
  p_order_id uuid,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_admin      uuid := auth.uid();
  v_reason     text := nullif(btrim(coalesce(p_reason, '')), '');
  v_order      public.orders%rowtype;
  v_service    text;
  v_prev       text;
begin
  perform public.assert_admin();

  if v_reason is null or char_length(v_reason) < 3 then
    raise exception 'CANCEL_REASON_REQUIRED';
  end if;
  if char_length(v_reason) > 300 then
    raise exception 'CANCEL_REASON_TOO_LONG';
  end if;

  select * into v_order from public.orders where id = p_order_id for update;
  if not found then
    raise exception 'ORDER_NOT_FOUND';
  end if;

  v_prev := v_order.status::text;
  if v_prev not in ('pending', 'priced', 'confirmed', 'awaiting_completion') then
    raise exception 'ORDER_NOT_CANCELLABLE';
  end if;

  update public.orders
     set status = 'cancelled',
         respond_deadline = null,
         updated_at = now()
   where id = p_order_id;

  -- طلب طوارئ: أوقف أي إرسال معلّق حتى لا يستمر التسلسل على طلب ملغي.
  if coalesce(v_order.is_sos, false) then
    update public.sos_dispatches
       set outcome = 'superseded',
           responded_at = coalesce(responded_at, now())
     where order_id = p_order_id
       and outcome = 'pending';
  end if;

  select st.name_ar into v_service
  from public.service_types st
  where st.id = v_order.service_type_id;

  -- إشعار الطرفين بنفس نص رسالة الإدارة — العنوان من ARB والتطبيق والـ push
  -- يبدّلان نص الإشعار بـ metadata.admin_note عند by = 'admin'.
  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_order.car_owner_id,
    p_order_id,
    'order_cancelled',
    jsonb_build_object(
      'service_type_id', v_order.service_type_id,
      'service_name',    v_service,
      'by',              'admin',
      'admin_note',      v_reason
    )
  );

  if v_order.provider_id is not null
     and v_order.provider_id <> v_order.car_owner_id then
    insert into public.notifications (user_id, order_id, type, metadata)
    values (
      v_order.provider_id,
      p_order_id,
      'order_cancelled',
      jsonb_build_object(
        'service_type_id', v_order.service_type_id,
        'service_name',    v_service,
        'by',              'admin',
        'admin_note',      v_reason
      )
    );
  end if;

  insert into public.admin_audit_log (admin_id, action, target_user_id, details)
  values (
    v_admin,
    'force_cancel_order',
    v_order.car_owner_id,
    jsonb_build_object(
      'order_id',        p_order_id,
      'provider_id',     v_order.provider_id,
      'previous_status', v_prev,
      'reason',          v_reason
    )
  );

  return jsonb_build_object(
    'order_id',        p_order_id,
    'status',          'cancelled',
    'previous_status', v_prev
  );
end;
$function$;

revoke all on function public.admin_force_cancel_order(uuid, text) from public;
revoke all on function public.admin_force_cancel_order(uuid, text) from anon;
grant execute on function public.admin_force_cancel_order(uuid, text)
  to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 2) حذف أي تقييم/تعليق نهائيًا مع أرشفة نسخته في سجل الإدارة
-- ---------------------------------------------------------------------------
create or replace function public.admin_delete_rating(
  p_rating_id uuid,
  p_note text default null
)
returns void
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_admin   uuid := auth.uid();
  v_note    text := nullif(btrim(coalesce(p_note, '')), '');
  v_rating  public.ratings%rowtype;
begin
  perform public.assert_admin();

  if v_note is not null and char_length(v_note) > 500 then
    raise exception 'ADMIN_NOTE_TOO_LONG';
  end if;

  select * into v_rating
  from public.ratings r
  where r.id = p_rating_id
  for update;

  if not found then
    raise exception 'RATING_NOT_FOUND';
  end if;

  -- الأرشفة قبل الحذف: السجل يحتفظ بنص التعليق والنجوم كدليل حتى بعد
  -- اختفاء التقييم من صفحة المزود ومن المتوسط.
  insert into public.admin_audit_log (admin_id, action, target_user_id, details)
  values (
    v_admin,
    'rating_deleted',
    v_rating.user_id,
    jsonb_build_object(
      'rating_id',     v_rating.id,
      'order_id',      v_rating.order_id,
      'provider_id',   v_rating.provider_id,
      'rating',        v_rating.rating,
      'comment',       v_rating.comment,
      'review_status', v_rating.review_status::text,
      'note',          v_note
    )
  );

  delete from public.ratings where id = p_rating_id;
end;
$function$;

revoke all on function public.admin_delete_rating(uuid, text) from public;
revoke all on function public.admin_delete_rating(uuid, text) from anon;
grant execute on function public.admin_delete_rating(uuid, text)
  to authenticated, service_role;

-- ---------------------------------------------------------------------------
-- 3) قائمة التقييمات + فلتر مزود اختياري (لتبويب «التقييمات» في ملف المزوّد)
--    التوقيع القديم (text, integer, integer) يبقى صالحًا — كل المعاملات لها
--    قيم افتراضية، فالنداءات الحالية بدون p_provider_id تعمل كما هي.
-- ---------------------------------------------------------------------------
drop function if exists public.admin_list_rating_reviews(text, integer, integer);

create or replace function public.admin_list_rating_reviews(
  p_status text default 'pending',
  p_page integer default 1,
  p_page_size integer default 20,
  p_provider_id uuid default null
)
returns table(
  rating_id uuid,
  order_id uuid,
  provider_id uuid,
  provider_name text,
  owner_id uuid,
  owner_name text,
  rating integer,
  comment text,
  review_status text,
  review_reasons jsonb,
  order_duration_seconds double precision,
  tracking_points integer,
  moved_meters double precision,
  service_type_id text,
  service_name_ar text,
  rating_created_at timestamp with time zone,
  total_count bigint
)
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_status text := lower(btrim(coalesce(p_status, 'pending')));
  v_page int := greatest(coalesce(p_page, 1), 1);
  v_size int := least(greatest(coalesce(p_page_size, 20), 1), 50);
begin
  perform public.assert_admin();

  if v_status not in ('pending', 'approved', 'rejected', 'all') then
    raise exception 'INVALID_RATING_DECISION';
  end if;

  return query
  select
    r.id,
    r.order_id,
    r.provider_id,
    coalesce(nullif(btrim(pr.workshop_name), ''), pp.full_name) as provider_name,
    r.user_id,
    pf.full_name as owner_name,
    r.rating,
    r.comment,
    r.review_status::text,
    r.review_reasons,
    extract(epoch from (o.updated_at - o.created_at))::double precision as order_duration_seconds,
    coalesce((select count(*)::int
                from public.order_provider_location_points p
               where p.order_id = r.order_id and p.provider_id = r.provider_id), 0) as tracking_points,
    coalesce((
      select public.earth_distance(
               public.ll_to_earth(first_p.latitude, first_p.longitude),
               public.ll_to_earth(last_p.latitude, last_p.longitude))
      from (select p.latitude, p.longitude
              from public.order_provider_location_points p
             where p.order_id = r.order_id and p.provider_id = r.provider_id
             order by p.recorded_at asc, p.id asc limit 1) first_p
      cross join (select p.latitude, p.longitude
                    from public.order_provider_location_points p
                   where p.order_id = r.order_id and p.provider_id = r.provider_id
                   order by p.recorded_at desc, p.id desc limit 1) last_p
    ), 0) as moved_meters,
    o.service_type_id,
    st.name_ar,
    r.created_at,
    count(*) over () as total_count
  from public.ratings r
  join public.orders o on o.id = r.order_id
  join public.profiles pf on pf.id = r.user_id
  join public.profiles pp on pp.id = r.provider_id
  left join public.providers pr on pr.id = r.provider_id
  left join public.service_types st on st.id = o.service_type_id
  where (v_status = 'all' or r.review_status::text = v_status)
    and (p_provider_id is null or r.provider_id = p_provider_id)
  order by r.created_at desc, r.id desc
  limit v_size offset ((v_page - 1) * v_size);
end;
$function$;

revoke all on function public.admin_list_rating_reviews(text, integer, integer, uuid)
  from public, anon;
grant execute on function public.admin_list_rating_reviews(text, integer, integer, uuid)
  to authenticated, service_role;
