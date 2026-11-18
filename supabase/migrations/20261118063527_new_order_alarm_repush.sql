-- ============================================================================
-- بند 9: منبّه الطلب الجديد للمزوّد — إعادة دفع متكررة حتى يستجيب
--
-- المشكلة: push «طلب جديد» يصل مرة واحدة. لو المزوّد نايم أو بعيد عن الجهاز
-- أو الإشعار اتغطّى بإشعار تاني، الطلب يعدّي عليه ويفوت على العميل.
--
-- الحل: كل دقيقة، أي طلب ما زال `pending` ومعاه مزوّد مسنَد تُعاد إرسال
-- **نفس** صف إشعار `new_order` (نفس notification_id، من غير صفوف جديدة في
-- الجدول) عبر send-push-notification. فيرنّ الجهاز من جديد — على قناة
-- `mahwar_new_order` بصوت منبّه وأقصى أهمية (القناة على الجهاز في
-- MahwarApplication.kt)، وعلى iOS بصوت افتراضي وأولوية 10.
--
-- الضوابط:
--   * أول إعادة بعد 50 ثانية (أصل الإشعار نفسه مسؤول عن الصف الأول).
--   * آخر إعادة عند عمر 5 دقائق — نفس نافذة ردّ المزوّد (respond_deadline).
--     فالمزوّد يستقبل أول إشعار + 4 رنّات كحد أقصى، لا لانهائي.
--   * الطلبات اللي مشي معاها الرد (status ≠ pending) تتوقف فورًا.
--   * النجدة (SOS) مستثناة: عندها cascade خاص وسلوك رنين مختلف.
--   * لا حاجة لاستثناء حساب مجمّد: freeze_account يرفض التجميد أصلًا لو فيه
--     طلب pending (ACTIVE_ORDER_EXISTS)، فمزوّد مجمّد بطلب بانتظار ردّه مستحيل.
--
-- لا أعمدة جديدة ولا جداول: كل الحالة مشتقّة من time + status.
-- ============================================================================

begin;

create or replace function public.repush_pending_order_alarms()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_edge_url    text;
  v_project_ref text;
  v_secret      text;
  v_rec         record;
  v_count       integer := 0;
begin
  -- نفس مصدر URL/السر المستخدم في notify_push (جدول singleton ثم إعدادات الجلسة).
  select edge_url, project_ref, secret
    into v_edge_url, v_project_ref, v_secret
  from public.order_event_secret
  where id = 1;

  v_secret := coalesce(
    nullif(v_secret, ''),
    nullif(current_setting('app.settings.order_event_secret', true), '')
  );
  v_edge_url := coalesce(
    nullif(v_edge_url, ''),
    nullif(current_setting('app.settings.edge_url', true), '')
  );
  if v_edge_url is null or v_edge_url = '' then
    v_project_ref := coalesce(
      nullif(v_project_ref, ''),
      nullif(current_setting('app.settings.project_ref', true), '')
    );
    if v_project_ref is not null and v_project_ref <> '' then
      v_edge_url := 'https://' || v_project_ref ||
        '.supabase.co/functions/v1/send-push-notification';
    end if;
  end if;

  if v_edge_url is null or v_edge_url = ''
     or v_secret is null or v_secret = '' then
    return 0;
  end if;

  for v_rec in
    select distinct on (o.id) o.id as order_id, n.id as notification_id
      from public.orders o
      join public.notifications n
        on n.order_id = o.id
       and n.user_id = o.provider_id
       and n.type = 'new_order'
     where o.status = 'pending'
       and not o.is_sos
       and o.provider_id is not null
       and n.created_at <= now() - interval '50 seconds'
       and n.created_at >  now() - interval '5 minutes'
     order by o.id, n.created_at desc
  loop
    perform net.http_post(
      url     := v_edge_url,
      headers := jsonb_build_object(
        'Content-Type',         'application/json',
        'x-order-event-secret', v_secret
      ),
      body    := jsonb_build_object('notification_id', v_rec.notification_id)
    );
    v_count := v_count + 1;
  end loop;

  return v_count;
end;
$$;

-- مهمة كل دقيقة. نفس الاسم idempotent: cron.schedule يستبدل المهمة إن وجدت.
select cron.schedule(
  'repush-pending-order-alarms',
  '* * * * *',
  $$select public.repush_pending_order_alarms();$$
);

revoke execute on function public.repush_pending_order_alarms()
  from public, anon, authenticated;

commit;

-- ============================================================================
-- التحقق بعد التطبيق:
--   select jobid, jobname, schedule, active from cron.job
--    where jobname = 'repush-pending-order-alarms';
--     -> صف واحد، schedule '* * * * *', active true
--
--   select public.repush_pending_order_alarms();
--     -> عدد الطلبات المستحقة الآن (0 لو مفيش طلبات pending قديمة كفاية)
-- ============================================================================
