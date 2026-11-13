-- Applied to the live project as 20261113185953.
--
-- إقرار العميل الصريح بما أرسله المزوّد (ملاحظات/صور) مع عرض السعر.
--
-- threat model:
--  · لا تُكتب الموافقة إلا من مالك الطلب نفسه وفي حالة priced وحدها؛ أي
--    مستخدم آخر أو حالة أخرى يُرفضان بالكود NOT_PRICED_OR_NOT_OWNER.
--  · الطابع الزمني يُكتب مرة واحدة (coalesce) فلا يمكن للعميل تحريكه لاحقاً
--    ولا محوه — يبقى سجلاً ثابتاً للوحة الإدارة.
--  · القراءة تبقى عبر RLS على orders لطرفي الطلب فقط؛ لا سياسة كتابة جديدة
--    على الجدول، والكتابة عبر SECURITY DEFINER حصراً.
--  · القبول يصبح مشروطاً بالإقرار حين أرسل المزوّد ملاحظات أو صوراً — الإقرار
--    في الواجهة وحده قابل للتجاوز، والقاعدة هي المرجع.
--
-- verified against the live project 2026-11-13: ACL = postgres/service_role/
-- authenticated only (no anon), ack RPC rejects unknown orders with
-- NOT_PRICED_OR_NOT_OWNER, owner_accept_price carries the new guard.

alter table public.orders
  add column if not exists owner_offer_consent_at timestamptz;

create or replace function public.owner_acknowledge_provider_offer(p_order_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_owner uuid;
  v_status public.order_status;
begin
  select o.car_owner_id, o.status
    into v_owner, v_status
  from public.orders o
  where o.id = p_order_id;

  if v_owner is null or v_owner <> auth.uid() or v_status <> 'priced' then
    raise exception 'NOT_PRICED_OR_NOT_OWNER: only the owner of a priced order can acknowledge the offer';
  end if;

  update public.orders
     set owner_offer_consent_at = coalesce(owner_offer_consent_at, now())
   where id = p_order_id;
end;
$$;

revoke all on function public.owner_acknowledge_provider_offer(uuid) from public;
revoke all on function public.owner_acknowledge_provider_offer(uuid) from anon;
revoke all on function public.owner_acknowledge_provider_offer(uuid) from authenticated;
grant execute on function public.owner_acknowledge_provider_offer(uuid) to authenticated;

-- نفس التعريف الحالي مع شرط الإقرار قبل القبول.
create or replace function public.owner_accept_price(p_order_id uuid)
returns public.orders
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_provider uuid;
  v_service text;
  v_row public.orders;
  v_needs_ack boolean;
  v_ack_at timestamptz;
begin
  select provider_id, service_type_id, owner_offer_consent_at,
         (coalesce(btrim(provider_notes), '') <> ''
          or coalesce(array_length(provider_attachments, 1), 0) > 0)
    into v_provider, v_service, v_ack_at, v_needs_ack
  from public.orders where id = p_order_id;

  if v_provider is null then
    raise exception 'NOT_ASSIGNED';
  end if;

  -- إقرار صريح بكلام المزوّد قبل الالتزام بالسعر.
  if v_needs_ack and v_ack_at is null then
    raise exception 'OFFER_NOT_ACKNOWLEDGED: acknowledge the provider notes before accepting';
  end if;

  -- One job at a time: refuse to confirm a second order on a busy provider.
  if exists (
    select 1 from public.orders o
     where o.provider_id = v_provider
       and o.status = 'confirmed'
       and o.id <> p_order_id
  ) then
    raise exception 'PROVIDER_BUSY';
  end if;

  begin
    update public.orders
    set status = 'confirmed', updated_at = now()
    where id = p_order_id and status = 'priced' and car_owner_id = auth.uid()
    returning * into v_row;
  exception when unique_violation then
    -- Lost the race: another owner confirmed the same provider first.
    raise exception 'PROVIDER_BUSY';
  end;

  if v_row.id is null then
    raise exception 'NOT_PRICED_OR_NOT_OWNER';
  end if;

  insert into public.notifications (user_id, order_id, type, metadata)
  values (
    v_provider,
    p_order_id,
    'order_confirmed',
    jsonb_build_object(
      'service_type_id', v_service,
      'service_name', (select name_ar from public.service_types st where st.id = v_service)
    )
  );

  return v_row;
end;
$function$;

revoke all on function public.owner_accept_price(uuid) from public;
revoke all on function public.owner_accept_price(uuid) from anon;
revoke all on function public.owner_accept_price(uuid) from authenticated;
grant execute on function public.owner_accept_price(uuid) to authenticated;
