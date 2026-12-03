-- =============================================================================
-- بلاغات مستخدم واحد — فلتر p_user_id اختياري على admin_list_reports
--
-- المشكلة: تبويب «المشاكل» في ملف المستخدم كان يعرض التحذيرات فقط، ولينك
-- «فتح البلاغات» يفتح الصفحة على فلتر «مفتوحة» (غالبًا فارغ بعد قرار الإدارة)،
-- فيبدو أن البلاغات لا تعمل رغم أن الصفوف موجودة.
--
-- الحل: معامل خامس اختياري p_user_id يطابق reporter_id أو accused_id.
-- النداءات الحالية (بدون p_user_id) سلوكها كما هو تمامًا، والفلترة تتم
-- على السيرفر فلا تُجلب إلا بلاغات المستخدم.
--
-- أمنيًا: نفس الحارس داخل الدالة (assert_admin/aal2)، لا تغيير في الصلاحيات
-- عدا إعادة منح authenticated/service_role بعد إعادة الإنشاء.
-- =============================================================================

drop function if exists public.admin_list_reports(text, text, integer, integer);

create or replace function public.admin_list_reports(
  p_status text default null,
  p_search text default null,
  p_page integer default 1,
  p_page_size integer default 25,
  p_user_id uuid default null
)
returns table(
  id uuid,
  status text,
  category text,
  context text,
  body text,
  order_id uuid,
  order_status text,
  service_name text,
  reporter_id uuid,
  reporter_name text,
  reporter_role text,
  accused_id uuid,
  accused_name text,
  accused_role text,
  accused_banned boolean,
  accused_confirmed_count bigint,
  order_created_at timestamp with time zone,
  created_at timestamp with time zone,
  decided_at timestamp with time zone,
  total_count bigint
)
language plpgsql
stable
security definer
set search_path to ''
as $function$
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
    and (p_user_id is null
         or r.reporter_id = p_user_id
         or r.accused_id = p_user_id)
  order by
    case when r.context = 'closure_stall' and r.status = 'open' then 0 else 1 end,
    case when r.status = 'open' then 0 else 1 end,
    r.created_at desc,
    r.id desc
  limit v_size offset (v_page - 1) * v_size;
end;
$function$;

revoke all on function public.admin_list_reports(text, text, integer, integer, uuid) from public, anon;
grant execute on function public.admin_list_reports(text, text, integer, integer, uuid)
  to authenticated, service_role;
