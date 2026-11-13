-- Applied to the live project as 20261113193255.
--
-- إصلاح ضروري: order_reports.decided_by و account_warnings.issued_by كانا
-- يشيران إلى public.profiles، بينما الحساب الإداري موجود في auth.users فقط
-- (بلا صف profile) — فكان أي تأكيد شكوى أو تحذير سيفشل بـ FK violation.
-- النمط المتبع في admin_audit_log وadmins هو auth.users، ونتبعه هنا.

alter table public.order_reports
  drop constraint if exists order_reports_decided_by_fkey;
alter table public.order_reports
  add constraint order_reports_decided_by_fkey
  foreign key (decided_by) references auth.users(id) on delete set null;

alter table public.account_warnings
  drop constraint if exists account_warnings_issued_by_fkey;
alter table public.account_warnings
  add constraint account_warnings_issued_by_fkey
  foreign key (issued_by) references auth.users(id) on delete set null;
