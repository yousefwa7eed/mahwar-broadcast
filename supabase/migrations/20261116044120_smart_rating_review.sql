-- =============================================================================
-- Applied to the live project as migration version 20261116044120.
--
-- بند 29: تقييمات ذكية + طابور مراجعة الأدمن
--
-- القرار (2026-11-16): فحص آلي. التقييم الحقيقي يُنشر فورًا، والمشكوك يدخل
-- طابور الأدمن ولا يراه المزوّد ولا يدخل المتوسط ولا ينتج إشعارًا حتى تقرر
-- الإدارة. لا شيء يُحذف: القرار قرار بشري.
--
-- الإشارات كلها من بيانات حقيقية (لا ادّعاء):
--   short_order           مدة الطلب (إنشاء ← إكمال) أقل من 90 ثانية
--   implausible_movement  مسافة تحرك المزوّد تتجاوز 120 كم/س + 3 كم هامش
--   new_account           حساب العميل أُنشئ قبل أقل من ساعتين من التقييم
--   rating_burst          أكثر من تقييمين آخرين في آخر 24 ساعة
--   repeat_rating         تقييمان سابقان لنفس المزوّد خلال 7 أيام
--   comment_link          تعليق يحوي رابطًا أو رقمًا طويلًا (تواصل خارجي)
--
-- كل مسارات القراءة العامة تفلتر review_status='approved': view
-- public_provider_profiles وget_provider_reviews (وما يقرأ منهما).
-- إشعار rating_received يُرسل فقط للتقييم المعتمد (فوريًا أو بعد موافقة الإدارة).
-- =============================================================================

begin;

create type public.rating_review_status as enum ('approved', 'pending', 'rejected');

alter table public.ratings
  add column review_status public.rating_review_status not null default 'approved',
  add column review_reasons jsonb,
  add column reviewed_by uuid,
  add column reviewed_at timestamptz;

create index ratings_pending_idx
  on public.ratings (created_at desc)
  where review_status = 'pending';

-- ---------------------------------------------------------------------------
-- View العامة: نفس التعريف + التقييمات المعتمدة فقط في المتوسط والعدد.
-- ---------------------------------------------------------------------------
create or replace view public.public_provider_profiles as
 SELECT pr.id AS provider_id,
    pf.full_name,
    pf.phone_number,
    pr.workshop_name,
    pr.address,
    pr.latitude,
    pr.longitude,
    pr.support_scope,
    pr.has_vehicle,
    pr.vehicle_type,
    pr.vehicle_specs,
    pr.is_online,
    pr.created_at,
    COALESCE(rt.avg_rating, (0)::double precision) AS avg_rating,
    COALESCE(rt.rating_count, (0)::bigint) AS rating_count,
    COALESCE(ar.services, '{}'::text[]) AS services,
    pf.avatar_id,
    pf.avatar_url
   FROM (((public.providers pr
     JOIN public.profiles pf ON ((pf.id = pr.id)))
     LEFT JOIN ( SELECT ratings.provider_id,
            (avg(ratings.rating))::double precision AS avg_rating,
            count(*) AS rating_count
           FROM public.ratings
          WHERE ratings.counted_in_average
            AND ratings.review_status = 'approved'
          GROUP BY ratings.provider_id) rt ON ((rt.provider_id = pr.id)))
     LEFT JOIN ( SELECT provider_specializations.provider_id,
            array_agg(provider_specializations.service_type_id ORDER BY provider_specializations.service_type_id) AS services
           FROM public.provider_specializations
          GROUP BY provider_specializations.provider_id) ar ON ((ar.provider_id = pr.id)));

-- ---------------------------------------------------------------------------
-- المراجعات العامة: المعتمدة فقط.
-- ---------------------------------------------------------------------------
create or replace function public.get_provider_reviews(
  p_provider_id uuid,
  p_limit integer default 20,
  p_offset integer default 0
)
returns table (
  rating integer,
  comment text,
  created_at timestamptz,
  service_type_id text,
  service_name_ar text,
  service_name_en text,
  reviewer_name text,
  reviewer_avatar_id text,
  reviewer_avatar_url text,
  total_count bigint
)
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_limit integer;
  v_offset integer;
begin
  if auth.uid() is null then
    raise exception 'UNAUTHENTICATED';
  end if;

  v_limit := least(greatest(coalesce(p_limit, 20), 1), 50);
  v_offset := greatest(coalesce(p_offset, 0), 0);

  return query
  select
    r.rating,
    r.comment,
    r.created_at,
    o.service_type_id,
    st.name_ar,
    st.name_en,
    nullif(
      array_to_string(
        (string_to_array(trim(regexp_replace(pf.full_name, '\s+', ' ', 'g')), ' '))[1:2],
        ' '
      ),
      ''
    ) as reviewer_name,
    pf.avatar_id,
    pf.avatar_url,
    count(*) over () as total_count
  from public.ratings r
  join public.orders o on o.id = r.order_id
  join public.profiles pf on pf.id = r.user_id
  left join public.service_types st on st.id = o.service_type_id
  where r.provider_id = p_provider_id
    and r.review_status = 'approved'
  order by r.created_at desc, r.id desc
  limit v_limit offset v_offset;
end;
$function$;

-- ---------------------------------------------------------------------------
-- rate_provider: نفس التوقيع ونفس الحمايات، مع فحص الإشارات وتحديد الحالة.
-- ---------------------------------------------------------------------------
create or replace function public.rate_provider(
  p_order_id uuid,
  p_rating integer,
  p_comment text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_provider uuid;
  v_service text;
  v_car_owner uuid;
  v_order public.orders;
  v_is_completed boolean;
  v_already_rated boolean;
  v_counted boolean;
  v_last_counted timestamptz;

  v_points int := 0;
  v_first_lat double precision;
  v_first_lng double precision;
  v_last_lat double precision;
  v_last_lng double precision;
  v_moved double precision := 0;
  v_duration_seconds double precision := 0;
  v_owner_age_hours double precision := 100000;
  v_burst int := 0;
  v_repeat int := 0;
  v_reasons text[] := array[]::text[];
  v_review text := 'approved';
  v_comment text := nullif(btrim(coalesce(p_comment, '')), '');
begin
  select provider_id, service_type_id, car_owner_id into v_provider, v_service, v_car_owner
  from public.orders where id = p_order_id;

  if v_car_owner is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;
  if auth.uid() is null or v_car_owner is distinct from auth.uid() then
    raise exception 'NOT_OWNER';
  end if;
  if v_provider is null then
    raise exception 'NOT_ASSIGNED';
  end if;
  if p_rating is null or p_rating < 1 or p_rating > 5 then
    raise exception 'INVALID_RATING';
  end if;

  select * into v_order from public.orders where id = p_order_id;
  v_is_completed := (v_order.status = 'completed');
  if v_is_completed is not true then
    raise exception 'ORDER_NOT_COMPLETED';
  end if;

  select exists(select 1 from public.ratings where order_id = p_order_id) into v_already_rated;
  if v_already_rated then
    raise exception 'ALREADY_RATED';
  end if;

  -- قفل معاملات لكل زوج (مزود، عميل).
  perform pg_advisory_xact_lock(
    hashtextextended(v_provider::text || ':' || v_car_owner::text, 0)
  );

  -- ── إشارات الحقيقية (قراءة فقط) ──────────────────────────────────────────
  v_duration_seconds := extract(epoch from (v_order.updated_at - v_order.created_at));
  if v_duration_seconds < 90 then
    v_reasons := array_append(v_reasons, 'short_order');
  end if;

  select count(*) into v_points
  from public.order_provider_location_points p
  where p.order_id = p_order_id and p.provider_id = v_provider;

  if v_points > 0 then
    select p.latitude, p.longitude into v_first_lat, v_first_lng
    from public.order_provider_location_points p
    where p.order_id = p_order_id and p.provider_id = v_provider
    order by p.recorded_at asc, p.id asc
    limit 1;

    select p.latitude, p.longitude into v_last_lat, v_last_lng
    from public.order_provider_location_points p
    where p.order_id = p_order_id and p.provider_id = v_provider
    order by p.recorded_at desc, p.id desc
    limit 1;

    v_moved := public.earth_distance(
      public.ll_to_earth(v_first_lat, v_first_lng),
      public.ll_to_earth(v_last_lat, v_last_lng)
    );

    if v_moved > greatest(3000, v_duration_seconds * 33.34) then
      v_reasons := array_append(v_reasons, 'implausible_movement');
    end if;
  end if;

  select extract(epoch from (now() - coalesce(pf.created_at, now()))) / 3600.0
    into v_owner_age_hours
  from public.profiles pf
  where pf.id = v_car_owner;
  if coalesce(v_owner_age_hours, 0) < 2 then
    v_reasons := array_append(v_reasons, 'new_account');
  end if;

  select count(*) into v_burst
  from public.ratings r
  where r.user_id = v_car_owner
    and r.created_at > now() - interval '24 hours';
  if v_burst >= 3 then
    v_reasons := array_append(v_reasons, 'rating_burst');
  end if;

  select count(*) into v_repeat
  from public.ratings r
  where r.user_id = v_car_owner
    and r.provider_id = v_provider
    and r.created_at > now() - interval '7 days';
  if v_repeat >= 2 then
    v_reasons := array_append(v_reasons, 'repeat_rating');
  end if;

  if v_comment is not null
     and (v_comment ~* 'https?://|www\.' or v_comment ~ '[0-9]{9,}') then
    v_reasons := array_append(v_reasons, 'comment_link');
  end if;

  if cardinality(v_reasons) > 0 then
    v_review := 'pending';
    v_counted := false;
  elsif p_rating <= 2 then
    v_counted := true;
  else
    select max(created_at) into v_last_counted
    from public.ratings
    where provider_id = v_provider
      and user_id = v_car_owner
      and counted_in_average
      and rating >= 3;

    v_counted := v_last_counted is null
                 or now() >= v_last_counted + interval '30 days';
  end if;

  insert into public.ratings (
    order_id, provider_id, user_id, rating, comment, counted_in_average,
    review_status, review_reasons
  )
  values (
    p_order_id, v_provider, v_car_owner, p_rating, v_comment, v_counted,
    v_review::public.rating_review_status,
    case when cardinality(v_reasons) > 0 then to_jsonb(v_reasons) else null end
  );

  -- لا إشعار للمزوّد بالتقييم المعلّق: قد لا يكون حقيقيًا، والقرار للأدمن.
  if v_review = 'approved' then
    insert into public.notifications (user_id, order_id, type, metadata)
    values (
      v_provider,
      p_order_id,
      'rating_received',
      jsonb_build_object(
        'service_type_id', v_service,
        'service_name', (select name_ar from public.service_types st where st.id = v_service),
        'rating', p_rating
      )
    );
  end if;
end;
$function$;

-- ---------------------------------------------------------------------------
-- طابور الأدمن: قراءة وعرض كل الإشارات والسياق (كل القراءات عبر assert_admin).
-- ---------------------------------------------------------------------------
create or replace function public.admin_list_rating_reviews(
  p_status text default 'pending',
  p_page integer default 1,
  p_page_size integer default 20
)
returns table (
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
  rating_created_at timestamptz,
  total_count bigint
)
language plpgsql
security definer
set search_path = ''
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
    extract(epoch from (o.updated_at - o.created_at)) as order_duration_seconds,
    coalesce((select count(*)::int
                from public.order_provider_location_points p
               where p.order_id = r.order_id and p.provider_id = r.provider_id), 0) as tracking_points,
    coalesce((
      select public.earth_distance(
               public.ll_to_earth(first_p.latitude, first_p.longitude),
               public.ll_to_earth(last_p.latitude, last_p.longitude))
      from lateral (select p.latitude, p.longitude
                      from public.order_provider_location_points p
                     where p.order_id = r.order_id and p.provider_id = r.provider_id
                     order by p.recorded_at asc, p.id asc limit 1) first_p
      cross join lateral (select p.latitude, p.longitude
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
  order by r.created_at desc, r.id desc
  limit v_size offset ((v_page - 1) * v_size);
end;
$function$;

revoke all on function public.admin_list_rating_reviews(text, integer, integer)
  from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- قرار الأدمن: اعتماد أو رفض تقييم معلّق، مع أثر تدقيق.
-- ---------------------------------------------------------------------------
create or replace function public.admin_decide_rating(
  p_rating_id uuid,
  p_decision text,
  p_note text default null
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_admin uuid := auth.uid();
  v_decision text := lower(btrim(coalesce(p_decision, '')));
  v_note text := nullif(btrim(coalesce(p_note, '')), '');
  v_rating public.ratings;
  v_service text;
begin
  perform public.assert_admin();

  if v_decision not in ('approve', 'reject') then
    raise exception 'INVALID_RATING_DECISION';
  end if;

  select * into v_rating from public.ratings r where r.id = p_rating_id;
  if v_rating.id is null then
    raise exception 'RATING_NOT_FOUND';
  end if;
  if v_rating.review_status <> 'pending' then
    raise exception 'RATING_NOT_PENDING';
  end if;

  if v_decision = 'approve' then
    update public.ratings
    set review_status = 'approved',
        counted_in_average = true,
        reviewed_by = v_admin,
        reviewed_at = now()
    where id = p_rating_id;

    select o.service_type_id into v_service
    from public.orders o
    where o.id = v_rating.order_id;

    insert into public.notifications (user_id, order_id, type, metadata)
    values (
      v_rating.provider_id,
      v_rating.order_id,
      'rating_received',
      jsonb_build_object(
        'service_type_id', v_service,
        'service_name', (select name_ar from public.service_types st where st.id = v_service),
        'rating', v_rating.rating
      )
    );
  else
    update public.ratings
    set review_status = 'rejected',
        counted_in_average = false,
        reviewed_by = v_admin,
        reviewed_at = now()
    where id = p_rating_id;
  end if;

  insert into public.admin_audit_log (admin_id, action, target_user_id, details)
  values (
    v_admin,
    case when v_decision = 'approve' then 'rating_approved' else 'rating_rejected' end,
    v_rating.user_id,
    jsonb_build_object(
      'rating_id', v_rating.id,
      'order_id', v_rating.order_id,
      'provider_id', v_rating.provider_id,
      'rating', v_rating.rating,
      'reasons', v_rating.review_reasons,
      'note', v_note
    )
  );
end;
$function$;

revoke all on function public.admin_decide_rating(uuid, text, text)
  from public, anon, authenticated;

commit;
