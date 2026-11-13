-- =============================================================================
-- SOS (نجدة فورية / ونش) — مخطط البيانات
-- =============================================================================
-- الهدف:
--   طلب نجدة فورية يبدأ بزر واحد في رئيسية المالك. الخادم — لا العميل — يختار
--   المزوّد بذكاء (مسافة/تقييم/نشاط/حداثة الموقع/موثوقية)، ويعرضه للعميل،
--   وبعد موافقة العميل النهائية يُرسل الطلب لمزوّد واحد في كل نافذة مدتها
--   دقيقتان، بحد أقصى محاولتين. الموافقة = status 'confirmed'، في opens
--   get_order_contact رقم العميل للمزوّد بنفس القواعد القائمة دون أي تعديل.
--
-- لماذا is_sos عمود مستقل بدل نوع طلب جديد؟
--   * بقية التطبيق تتعامل مع الطلب عبر enum order_status نفسه، فمسار الإكمال
--     والتقييم وتعديل السعر بعد الكشف يعمل كما هو.
--   * لكن SOS له قواعد دورة حياة مختلفة تماماً: لا سعر تُرسله المنصة،
--     ولا يلغيه cron الانتهاء العادي، ولا ينشئه العميل مباشرة عبر الجدول.
--     لذلك تُضاف القواعد أدناه مقيَّدة بـ is_sos حتى لا تتأثر الطلبات القائمة.
--
-- نموذج التهديد:
--   * العميل لا يستطيع إدراج طلب is_sos عبر الجدول مباشرة: سياسة INSERT
--     تُشترط is_sos = false، والإنشاء فقط عبر request_sos() التي تتحقق من
--     الهوية والموقع وعدم وجود طلب نشط.
--   * سجل التوزيع sos_dispatches يحمل نقاط الاختيار وتفصيلها (score_breakdown)
--     ليكون اختيار المزوّد قابلاً للمراجعة، ويُقفل تماماً: RLS مفعّلة + FORCE،
--     صفر سياسات، وكل الصلاحيات مسحوبة — الوصول عبر دوال SECURITY DEFINER فقط.
--   * sos_consent_at يوثّق الموافقة الصريحة قبل الإرسال (نص التحذير معروض في
--     العميل). طلب SOS بلا موافقة مسجّلة غير قابل للإنشاء.
--
-- طُبِّق على المشروع الحي كـ 20261112070006 (انظر اسم الملف والالتزام).
-- =============================================================================

begin;

-- -----------------------------------------------------------------------------
-- 1) أعمدة الطلب
--    is_sos + sos_consent_at: قرار العميل (الموافقة) وطبيعة الطلب.
--    القيد يمنع أي مزيج متناقض: SOS بلا موافقة، أو طلب عادي بموافقة مسجّلة.
-- -----------------------------------------------------------------------------
alter table public.orders
  add column if not exists is_sos boolean not null default false,
  add column if not exists sos_consent_at timestamptz;

alter table public.orders
  drop constraint if exists orders_sos_consent_chk;
alter table public.orders
  add constraint orders_sos_consent_chk
  check (is_sos = (sos_consent_at is not null));

comment on column public.orders.is_sos is
  'طلب نجدة فورية (ونش). أُنشئ حصراً عبر request_sos() ولا يمر بمسار السعر العادي.';
comment on column public.orders.sos_consent_at is
  'لحظة موافقة العميل الصريحة على إرسال الموقع ورقم الهاتف لمزوّد النجدة.';

-- نجدة واحدة نشطة لكل مالك. الطلب SOS يمر بحالات pending/priced/confirmed في
-- مسار الطلب العادي (قد يقدّم المزوّد سعراً بعد الكشف)، فلا يجوز أن يتداخل
-- معه طلب نجدة آخر. ملاحظة: orders_single_pending_per_owner يحمي جانب pending
-- أصلاً؛ هذا الفهرس يغطي النافذة المؤكَّدة كذلك.
create unique index if not exists orders_single_active_sos_per_owner
  on public.orders (car_owner_id)
  where is_sos and status in ('pending'::public.order_status,
                              'priced'::public.order_status,
                              'confirmed'::public.order_status);

-- استعلامات "هل مزوّدي مشغول الآن؟" و"آخر طلباته" في اختيار SOS.
create index if not exists orders_provider_status_updated_idx
  on public.orders (provider_id, status, updated_at desc);

-- -----------------------------------------------------------------------------
-- 2) sos_dispatches — سجل كل عرض نجدة لمزوّد (محاولة واحدة لكل مزوّد/طلب)
--    * attempt: رقم النافذة (1 أو 2 حسب قرار المنتج).
--    * score / score_breakdown: تفصيل الاختيار وقت العرض للمراجعة والتحقيق.
--    * expires_at: نهاية نافذة الرد (دقيقتان).
--    * outcome: pending → accepted / declined / expired / superseded / failed.
--    * phone_released_at: لحظة تحوّل الطلب إلى confirmed (فتح رقم العميل عبر
--      get_order_contact القائمة، بلا أي توسيع لسياسة الهاتف).
-- -----------------------------------------------------------------------------
create table if not exists public.sos_dispatches (
  id                uuid primary key default gen_random_uuid(),
  order_id          uuid not null references public.orders(id) on delete cascade,
  attempt           smallint not null check (attempt between 1 and 3),
  provider_id       uuid not null references public.profiles(id) on delete cascade,
  score             double precision not null,
  score_breakdown   jsonb not null default '{}'::jsonb,
  offered_at        timestamptz not null default now(),
  expires_at        timestamptz not null,
  responded_at      timestamptz,
  outcome           text not null default 'pending',
  phone_released_at timestamptz,
  constraint sos_dispatches_outcome_chk
    check (outcome in ('pending', 'accepted', 'declined',
                       'expired', 'superseded', 'failed')),
  constraint sos_dispatches_unique_provider
    unique (order_id, provider_id)
);

comment on table public.sos_dispatches is
  'سجل عروض النجدة الفورية: مزوّد واحد لكل نافذة، مع نقاط الاختيار وتفصيلها. مقفول بالكامل — وصول فقط عبر دوال SECURITY DEFINER.';

alter table public.sos_dispatches enable row level security;
alter table public.sos_dispatches force row level security;

-- صفر سياسات: لا قراءة ولا كتابة مباشرة لأي دور عميل.
revoke all on table public.sos_dispatches from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- 3) expire_overdue_orders: استثناء طلبات النجدة
--    النسخة الحالية تلغي كل pending auto_cancel بعد المهلة، والفرع الاحتياطي
--    (respond_deadline is null ومرّ 5 دقائق) كان سيلغي SOS فور إنشائه لأن
--    trigger الإدراج يفرض respond_deadline = null. نبقي الدالة كما هي تماماً
--    ونضيف شرط استثناء SOS فقط؛ دورة حياة النجدة يديرها sos_cascade.
-- -----------------------------------------------------------------------------
create or replace function public.expire_overdue_orders()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_cancelled jsonb;
  v_count integer := 0;
begin
  with updated as (
    update public.orders
    set status = 'cancelled',
        respond_deadline = null,
        updated_at = now()
    where status = 'pending'
      and auto_cancel
      and not is_sos
      and (
        (respond_deadline is not null and respond_deadline < now())
        or (respond_deadline is null and created_at < now() - interval '5 minutes')
      )
    returning id, car_owner_id
  )
  select jsonb_agg(to_jsonb(updated)) into v_cancelled from updated;

  if v_cancelled is not null then
    insert into public.notifications (user_id, order_id, type, metadata)
    select (row->>'car_owner_id')::uuid,
           (row->>'id')::uuid,
           'order_cancelled',
           '{"by":"timeout"}'::jsonb
    from jsonb_array_elements(v_cancelled) as row
    where exists (
      select 1 from public.profiles p where p.id = (row->>'car_owner_id')::uuid
    );
    v_count := jsonb_array_length(v_cancelled);
  end if;

  return v_count;
end;
$$;

revoke execute on function public.expire_overdue_orders() from public, authenticated;

-- -----------------------------------------------------------------------------
-- 4) سياسة إدراج الطلبات: منع إنشاء SOS من العميل مباشرة
--    النسخة الحية (أحدث من ملف 20260918110000) تتضمن get_my_phone_verified()؛
--    نعيدها بنفس الشروط + is_sos = false. طلبات النجدة تُنشأ حصراً عبر
--    request_sos() (SECURITY DEFINER) التي تتحقق من الموقع والاختيار.
-- -----------------------------------------------------------------------------
drop policy if exists "Car owners create orders" on public.orders;

create policy "Car owners create orders"
on public.orders
for insert
to authenticated
with check (
  auth.uid() = car_owner_id
  and public.get_my_phone_verified()
  and status = 'pending'::public.order_status
  and provider_id is null
  and offered_price is null
  and provider_notes is null
  and eta_minutes is null
  and provider_attachments is null
  and not is_sos
);

commit;

-- =============================================================================
-- VERIFICATION (قراءة فقط، بعد التطبيق)
-- =============================================================================
-- select column_name, data_type, is_nullable
--   from information_schema.columns
--  where table_schema='public' and table_name='orders' and column_name in ('is_sos','sos_consent_at');
--
-- select conname, pg_get_constraintdef(oid) from pg_constraint
--  where conrelid='public.orders'::regclass and conname='orders_sos_consent_chk';
--
-- select indexname, indexdef from pg_indexes
--  where schemaname='public' and tablename='orders'
--    and indexname in ('orders_single_active_sos_per_owner','orders_provider_status_updated_idx');
--
-- select relrowsecurity, relforcerowsecurity from pg_class
--  where oid='public.sos_dispatches'::regclass;   -- expect true, true
-- select count(*) from pg_policy where polrelid='public.sos_dispatches'::regclass; -- expect 0
-- select grantee, privilege_type from information_schema.role_table_grants
--  where table_schema='public' and table_name='sos_dispatches';  -- expect no anon/authenticated
--
-- select pg_get_expr(polwithcheck, polrelid) from pg_policy
--  where polrelid='public.orders'::regclass and polname='Car owners create orders';
-- =============================================================================
