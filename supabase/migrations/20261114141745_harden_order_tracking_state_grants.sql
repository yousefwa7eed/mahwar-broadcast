-- تصحيح: إنشاء الجدول في Postgres/Supabase يمنح anon/authenticated كل الصلاحيات
-- افتراضيًا (default privileges)، وREVOKE في الترحيل السابق لم يُنفَّذ قبل GRANT SELECT
-- فبقيت الكتابة ممنوحة (RLS يمنعها عمليًا لغياب سياسات كتابة، لكن هذا دفاع وحيد).
-- هنا نُعيدها إلى القراءة فقط للمشاركين.
REVOKE ALL ON TABLE public.order_tracking_state FROM public, anon, authenticated;
GRANT SELECT ON TABLE public.order_tracking_state TO authenticated;
