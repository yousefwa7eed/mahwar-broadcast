-- ============================================================================
-- منبّه الطلب الجديد — تقديم أول إعادة دفع من 50 ثانية إلى 15 ثانية
-- (applied as 20261124191941)
--
-- لماذا: أول إشعار push قد يتأخر أو يُغطّى بإشعار آخر على الجهاز. كان أول
-- رنين احتياطي يبدأ عند عمر 50 ثانية، ومعه فارق توقيت pg_cron (دقة دقيقة)
-- يعني أن المزوّد قد لا يسمع الرنين الثاني قبل مرور ~110 ثانية. بـ15 ثانية
-- يصبح أسوأ حالة ~75 ثانية والمتوسط أقرب للنصف.
--
-- بقية الضوابط كما هي: نفس صف الإشعار (لا صفوف جديدة)، نافذة 5 دقائق فقط،
-- توقف فوري عند خروج الطلب من pending، واستثناء SOS.
--
-- التحقق بعد التطبيق:
--   select position('15 seconds' in pg_get_functiondef(p.oid)) > 0
--     from pg_proc p join pg_namespace n on n.oid = p.pronamespace
--    where n.nspname = 'public' and p.proname = 'repush_pending_order_alarms';
--     -> true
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
       and n.created_at <= now() - interval '15 seconds'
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

revoke execute on function public.repush_pending_order_alarms()
  from public, anon, authenticated;

commit;
