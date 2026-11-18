-- =============================================================================
-- Applied to the live project as migration version 20261117002800
-- (Supabase SQL Editor, Cairo 2026-11-17 02:28 = 00:28 UTC).
--
-- user_blocks — حظر صاحب السيارة لمزوّد (متطلب UGC في Apple 1.2 / Google)
--
-- * الحظر يُطبَّق على الخادم: المزوّد المحظور يخرج من get_nearest_providers
--   (عبر is_provider_eligible_for_order) ومن get_map_providers، فلا يصل إليه
--   طلب جديد أصلًا لأن create_order وSOS يعتمدان نفس دالة الأهلية.
-- * الجدول مخفي بالكامل: RLS مفعّل + FORCE، صفر سياسات، وكل الصلاحيات مسحوبة
--   عن anon/authenticated. الوصول فقط عبر دوال SECURITY DEFINER:
--   block_user / unblock_user / get_my_blocks (المستخدم)،
--   وadmin_list_user_blocks (لوحة الأدمن، assert_admin + aal2).
-- * الحظر أحادي الاتجاه (blocker → blocked) ولا يغيّر أي شيء في حساب المزوّد.
-- =============================================================================

begin;

-- 1) الجدول
----------------------------------------------------------------------
create table if not exists public.user_blocks (
  blocker_id uuid not null references public.profiles(id) on delete cascade,
  blocked_id uuid not null references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (blocker_id, blocked_id),
  constraint user_blocks_no_self check (blocker_id <> blocked_id)
);

comment on table public.user_blocks is
  'حظر مستخدم لمستخدم آخر (حاليًا: صاحب سيارة يحظر مزوّدًا). لا يُقرأ من العميل — RLS FORCE بلا سياسات، والوصول عبر block_user/unblock_user/get_my_blocks فقط.';

-- الحظر يُبحث دائمًا باتجاه blocker_id (فهرس الـ PK كافٍ)، وهذا الفهرس
-- لتنظيف الحظر عند حذف الحساب المحظور.
create index if not exists user_blocks_blocked_idx
  on public.user_blocks (blocked_id);

alter table public.user_blocks enable row level security;
alter table public.user_blocks force row level security;

revoke all on table public.user_blocks from public, anon, authenticated;

-- 2) حظر مزوّد
----------------------------------------------------------------------
create or replace function public.block_user(p_target uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;
  if p_target is null then
    raise exception 'USER_NOT_FOUND';
  end if;
  if p_target = v_uid then
    raise exception 'CANNOT_BLOCK_SELF';
  end if;
  if not exists (select 1 from public.profiles pr where pr.id = p_target) then
    raise exception 'USER_NOT_FOUND';
  end if;

  -- idempotent: إعادة الحظر لا تُخطئ ولا تُحدّث التاريخ.
  insert into public.user_blocks (blocker_id, blocked_id)
  values (v_uid, p_target)
  on conflict (blocker_id, blocked_id) do nothing;
end;
$$;

-- 3) إلغاء الحظر
----------------------------------------------------------------------
create or replace function public.unblock_user(p_target uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  -- idempotent: إلغاء حظر غير موجود ليس خطأ.
  delete from public.user_blocks
   where blocker_id = v_uid
     and blocked_id = p_target;
end;
$$;

-- 4) قائمة المحظورين (لشاشة الإعدادات)
----------------------------------------------------------------------
create or replace function public.get_my_blocks()
returns table (
  provider_id uuid,
  full_name text,
  workshop_name text,
  avatar_id text,
  avatar_url text,
  blocked_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  return query
  select ub.blocked_id,
         coalesce(nullif(btrim(pp.full_name), ''), pf.full_name, ''),
         pp.workshop_name,
         coalesce(pp.avatar_id, pf.avatar_id),
         coalesce(pp.avatar_url, pf.avatar_url),
         ub.created_at
    from public.user_blocks ub
    join public.profiles pf on pf.id = ub.blocked_id
    left join public.public_provider_profiles pp on pp.provider_id = ub.blocked_id
   where ub.blocker_id = v_uid
   order by ub.created_at desc;
end;
$$;

-- 5) الأهلية: المزوّد المحظور يخرج من الإسناد ومنع إنشاء الطلب معًا
----------------------------------------------------------------------
create or replace function public.is_provider_eligible_for_order(p_provider_id uuid, p_service_type_id text, p_owner_lat double precision, p_owner_lng double precision, p_max_distance_meters double precision DEFAULT 50000)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.public_provider_profiles v
    where v.provider_id = p_provider_id
      and v.is_online = true
      and (p_service_type_id is null or v.services @> array[p_service_type_id])
      and public.earth_distance(
            public.ll_to_earth(p_owner_lat, p_owner_lng),
            public.ll_to_earth(v.latitude, v.longitude)
          ) <= p_max_distance_meters
      and coalesce(
            (select case
                      when pr.logged_out_at is null then true
                      else now() - pr.logged_out_at < interval '2 hours'
                    end
               from public.providers pr
              where pr.id = p_provider_id),
            false)
      -- الحظر: auth.uid() هنا هو صاحب الطلب نفسه (create_order وSOS يُنادَيان
      -- بجلسة المالك). النداء بمفتاح خدمة (uid = null) لا يستبعد أحدًا.
      and not exists (
            select 1
              from public.user_blocks ub
             where ub.blocker_id = auth.uid()
               and ub.blocked_id = p_provider_id
          )
  );
$$;

-- 6) خريطة الخدمات: نفس الاستبعاد
----------------------------------------------------------------------
create or replace function public.get_map_providers(
  user_lat double precision,
  user_lng double precision,
  service_filter text default null,
  max_distance_meters double precision default 50000
)
returns table (
  provider_id uuid,
  full_name text,
  phone_number text,
  workshop_name text,
  address text,
  latitude double precision,
  longitude double precision,
  workplace_address text,
  distance_meters double precision,
  support_scope support_scope,
  has_vehicle boolean,
  is_online boolean,
  is_busy boolean,
  avg_rating double precision,
  rating_count bigint,
  services text[],
  location_updated_at timestamptz,
  avatar_id text,
  avatar_url text
)
language plpgsql
stable
security definer
set search_path = ''
as $function$
begin
  return query
  select *
  from (
    select
      p.provider_id,
      p.full_name,
      p.phone_number,
      p.workshop_name,
      coalesce(nullif(btrim(pr.workplace_address), ''), p.address) as address,
      pr.workplace_lat as latitude,
      pr.workplace_lng as longitude,
      pr.workplace_address,
      public.earth_distance(
        public.ll_to_earth(user_lat, user_lng),
        public.ll_to_earth(pr.workplace_lat, pr.workplace_lng)
      ) as distance_meters,
      p.support_scope,
      p.has_vehicle,
      p.is_online,
      exists (
        select 1 from public.orders o
         where o.provider_id = p.provider_id
           and o.status = 'confirmed'
      ) as is_busy,
      p.avg_rating,
      p.rating_count,
      p.services,
      pr.location_updated_at,
      p.avatar_id,
      p.avatar_url
    from public.public_provider_profiles p
    join public.providers pr on pr.id = p.provider_id
    where pr.workplace_lat is not null
      and pr.workplace_lng is not null
      and p.support_scope <> 'emergency'
      and (
        service_filter is null
        or service_filter = any (p.services)
      )
      and not exists (
        select 1 from public.user_blocks ub
         where ub.blocker_id = auth.uid()
           and ub.blocked_id = p.provider_id
      )
  ) q
  where q.distance_meters <= max_distance_meters
  order by q.is_busy asc, q.distance_meters asc;
end;
$function$;

-- 7) لوحة الأدمن: كل حالات الحظر (قراءة فقط)
----------------------------------------------------------------------
create or replace function public.admin_list_user_blocks(
  p_page      int default 1,
  p_page_size int default 25
)
returns table (
  blocker_id    uuid,
  blocker_name  text,
  blocker_phone text,
  blocked_id    uuid,
  blocked_name  text,
  blocked_phone text,
  workshop_name text,
  created_at    timestamptz,
  total_count   bigint
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_page int := greatest(coalesce(p_page, 1), 1);
  v_size int := least(greatest(coalesce(p_page_size, 25), 1), 100);
begin
  perform public.assert_admin();

  return query
  select ub.blocker_id,
         coalesce(nullif(btrim(bpf.full_name), ''), '')            as blocker_name,
         bpf.phone_number                                          as blocker_phone,
         ub.blocked_id,
         coalesce(nullif(btrim(dpf.full_name), ''), '')            as blocked_name,
         dpf.phone_number                                          as blocked_phone,
         pp.workshop_name,
         ub.created_at,
         count(*) over ()                                          as total_count
    from public.user_blocks ub
    join public.profiles bpf on bpf.id = ub.blocker_id
    join public.profiles dpf on dpf.id = ub.blocked_id
    left join public.public_provider_profiles pp on pp.provider_id = ub.blocked_id
   order by ub.created_at desc
   offset (v_page - 1) * v_size
   limit v_size;
end;
$$;

-- 8) الصلاحيات
----------------------------------------------------------------------
revoke all on function public.block_user(uuid) from public, anon;
revoke all on function public.unblock_user(uuid) from public, anon;
revoke all on function public.get_my_blocks() from public, anon;
revoke all on function public.admin_list_user_blocks(int, int) from public, anon;

grant execute on function public.block_user(uuid) to authenticated;
grant execute on function public.unblock_user(uuid) to authenticated;
grant execute on function public.get_my_blocks() to authenticated;
grant execute on function public.admin_list_user_blocks(int, int) to authenticated;

commit;
