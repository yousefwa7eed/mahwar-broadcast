-- =============================================================================
-- Applied to the live project as migration version 20261116043141 (verified:
-- order_offer_rejections exists with relrowsecurity + relforcerowsecurity).
--
-- بند 10: سبب رفض العرض أو تعديل السعر (اختياري)
--
-- المشكلة: العميل يرفض عرضًا أو تعديل سعر بضغطة زر، والمزوّد لا يعرف لماذا،
-- فيكرّر نفس العرض ويخسر الطرفان. الحل: سبب اختياري يُسجَّل عند الرفض فقط
-- ويُعرض للمزوّد المشارك وحده داخل التطبيق.
--
-- الخصوصية: جدول مقفول تمامًا (RLS مفعّل + FORCE + صفر سياسات، ومنزوع الصلاحيات
-- عن anon/authenticated). الكتابة والقراءة تمرّان حصرًا عبر دالتين SECURITY
-- DEFINER: المالك يكتب، والمالك والمزوّد المشارك يقرآن. لا يظهر السبب لأي
-- مستخدم آخر ولا عبر PostgREST مباشرة.
--
-- "رفض بدون سبب" لا يُسجَّل صفًا إطلاقًا (العميل لا يستدعي الدالة)، والدالة
-- ترفض أيضًا السبب الفارغ كليًا. الكتابة مرة واحدة: on conflict do nothing.
-- =============================================================================

begin;

create table if not exists public.order_offer_rejections (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null references public.orders(id) on delete cascade,
  owner_id uuid not null,
  kind text not null check (kind in ('offer', 'revision')),
  reason_code text check (
    reason_code in ('price_high', 'ratings_low', 'duration_long', 'distance_far', 'other')
  ),
  note text check (note is null or char_length(note) between 1 and 300),
  created_at timestamptz not null default now(),
  constraint order_offer_rejections_reason_present
    check (reason_code is not null or note is not null)
);

create unique index if not exists order_offer_rejections_order_kind_uniq
  on public.order_offer_rejections (order_id, kind);

create index if not exists order_offer_rejections_order_idx
  on public.order_offer_rejections (order_id);

alter table public.order_offer_rejections enable row level security;
alter table public.order_offer_rejections force row level security;
revoke all on public.order_offer_rejections from anon, authenticated;

create or replace function public.record_offer_rejection(
  p_order_id uuid,
  p_kind text,
  p_reason_code text,
  p_note text
)
returns void
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_uid    uuid := auth.uid();
  v_order  public.orders;
  v_kind   text := lower(btrim(coalesce(p_kind, '')));
  v_reason text := nullif(lower(btrim(coalesce(p_reason_code, ''))), '');
  v_note   text := nullif(btrim(coalesce(p_note, '')), '');
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  select * into v_order from public.orders where id = p_order_id;
  if v_order.id is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;
  if v_order.car_owner_id is distinct from v_uid then
    raise exception 'NOT_OWNER';
  end if;

  if v_kind not in ('offer', 'revision') then
    raise exception 'REJECT_REASON_INVALID';
  end if;
  if v_reason is not null and v_reason not in (
    'price_high', 'ratings_low', 'duration_long', 'distance_far', 'other'
  ) then
    raise exception 'REJECT_REASON_INVALID';
  end if;
  if v_reason is null and v_note is null then
    raise exception 'REJECT_REASON_INVALID';
  end if;
  if v_note is not null and char_length(v_note) > 300 then
    raise exception 'REJECT_REASON_INVALID';
  end if;

  -- تحقّق أن الرفض وقع فعلًا: لا يُختلق سبب لعرض ما زال قائمًا.
  if v_kind = 'offer' then
    if v_order.status <> 'rejected_by_owner' then
      raise exception 'REJECTION_NOT_FOUND';
    end if;
  else
    if not exists (
      select 1
      from public.order_price_revisions r
      where r.order_id = p_order_id
        and r.status = 'rejected'
    ) then
      raise exception 'REJECTION_NOT_FOUND';
    end if;
  end if;

  insert into public.order_offer_rejections (order_id, owner_id, kind, reason_code, note)
  values (p_order_id, v_uid, v_kind, v_reason, v_note)
  on conflict (order_id, kind) do nothing;
end;
$function$;

-- القراءة: المالك والمزوّد المشارك وحدهما. الوصول عند عدم الأهلية يعطي نفس
-- رمز "لا يوجد رفض" حتى لا يُستدل به على وجود طلب لشخص آخر.
create or replace function public.get_order_rejection_reason(p_order_id uuid)
returns table (kind text, reason_code text, note text, created_at timestamptz)
language plpgsql
security definer
set search_path = ''
stable
as $function$
declare
  v_uid   uuid := auth.uid();
  v_order public.orders;
begin
  if v_uid is null then
    raise exception 'NOT_AUTHENTICATED';
  end if;

  select * into v_order from public.orders where id = p_order_id;
  if v_order.id is null then
    raise exception 'ORDER_NOT_FOUND';
  end if;
  if v_uid is distinct from v_order.car_owner_id
     and v_uid is distinct from v_order.provider_id then
    raise exception 'REJECTION_NOT_FOUND';
  end if;

  return query
  select r.kind, r.reason_code, r.note, r.created_at
  from public.order_offer_rejections r
  where r.order_id = p_order_id
  order by r.created_at desc;
end;
$function$;

revoke all on function public.record_offer_rejection(uuid, text, text, text)
  from public, anon;
revoke all on function public.get_order_rejection_reason(uuid)
  from public, anon;
grant execute on function public.record_offer_rejection(uuid, text, text, text)
  to authenticated;
grant execute on function public.get_order_rejection_reason(uuid)
  to authenticated;

commit;
