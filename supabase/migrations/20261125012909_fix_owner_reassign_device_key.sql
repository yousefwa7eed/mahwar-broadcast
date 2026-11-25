-- ═══════════════════════════════════════════════════════════════════════════
-- fix_owner_reassign_device_key
-- (applied as 20261125012909)
--
-- إصلاح مكمّل لـ 20261125005312_device_bound_orders_and_new_device_login:
-- فرع المالك في guard_order_device كان يصفّر مفتاح المزوّد عند تغيير المزوّد
-- (في أعلى الدالة) ثم يعيد كتابة المفتاح القديم من الصف السابق — فيُربط
-- المزوّد الجديد بجهاز المزوّد القديم ويُرفض أول إجراء له بكود
-- ORDER_OTHER_DEVICE.
--
-- الآن يُحفظ مفتاح المزوّد من الصف السابق فقط إذا لم يتغيّر المزوّد؛ وعند
-- التغيير يبقى NULL ليُربط جهاز المزوّد الجديد على أول إجراء منه.
--
-- التحقق (معاملة ملغاة على البيانات الحية): المالك يغيّر المزوّد بعد أن ربط
-- المزوّد الأول جهازه → المفتاح يصبح NULL، المزوّد الجديد يربط جهازه، تحديث
-- المالك لنفس المزوّد يحفظ الربط، والمزوّد القديم يبقى محجوباً.
-- ═══════════════════════════════════════════════════════════════════════════

create or replace function public.guard_order_device() returns trigger language plpgsql security definer set search_path='' as $fn$
declare v_uid uuid := auth.uid(); v_key text := public.request_device_key();
begin
  if tg_op = 'INSERT' then
    if new.car_owner_id = v_uid and new.owner_device_key is null then
      new.owner_device_key := v_key;
    end if;
    return new;
  end if;

  if new.provider_id is distinct from old.provider_id then
    new.provider_device_key := null;
  end if;

  if v_uid is null then return new; end if;

  if v_uid is distinct from old.car_owner_id and v_uid is distinct from old.provider_id then
    new.owner_device_key := old.owner_device_key;
    return new;
  end if;

  if v_uid = old.car_owner_id then
    if old.owner_device_key is not null and v_key is distinct from old.owner_device_key then
      raise exception 'ORDER_OTHER_DEVICE: order is managed from its creating device';
    end if;
    new.owner_device_key := old.owner_device_key;
    if new.provider_id is not distinct from old.provider_id then
      new.provider_device_key := old.provider_device_key;
    end if;
    return new;
  end if;

  if new.provider_id is distinct from old.provider_id then
    new.owner_device_key := old.owner_device_key;
    return new;
  end if;

  if old.provider_device_key is null then
    new.provider_device_key := v_key;
  elsif v_key is distinct from old.provider_device_key then
    raise exception 'ORDER_OTHER_DEVICE: order is managed from another provider device';
  else
    new.provider_device_key := old.provider_device_key;
  end if;
  new.owner_device_key := old.owner_device_key;
  return new;
end; $fn$;
