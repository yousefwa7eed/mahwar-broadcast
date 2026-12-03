export type BadgeTone = 'ok' | 'info' | 'warn' | 'danger' | 'purple' | 'teal' | 'gold' | 'plain' | '';

export const ORDER_STATUS: Record<string, { label: string; tone: BadgeTone }> = {
  pending: { label: 'بانتظار عروض', tone: 'info' },
  priced: { label: 'تم التسعير', tone: 'purple' },
  confirmed: { label: 'مؤكد', tone: 'warn' },
  awaiting_completion: { label: 'بانتظار تأكيد الإنجاز', tone: 'gold' },
  completed: { label: 'مكتمل', tone: 'ok' },
  cancelled: { label: 'ملغي', tone: 'danger' },
  rejected_by_provider: { label: 'رفض المقدم', tone: '' },
  rejected_by_owner: { label: 'رفض المالك', tone: '' },
};

export const ORDER_STATUS_FLOW = [
  'pending',
  'priced',
  'confirmed',
  'awaiting_completion',
  'completed',
  'cancelled',
  'rejected_by_provider',
  'rejected_by_owner',
];

/** Statuses that mean "something is happening right now". */
export const ORDER_ACTIVE = new Set(['pending', 'priced', 'confirmed', 'awaiting_completion']);

export const ROLE_LABEL: Record<string, string> = {
  car_owner: 'صاحب سيارة',
  provider: 'مقدم خدمة',
  driver: 'سائق',
};

export const CLIENT_EVENT_KIND: Record<string, string> = {
  page: 'شاشة',
  request: 'طلب شبكة',
  auth: 'جلسة',
  error: 'خطأ',
};

export const CLIENT_EVENT_SEVERITY: Record<string, { label: string; tone: BadgeTone }> = {
  info: { label: 'معلومة', tone: 'info' },
  warn: { label: 'تحذير', tone: 'warn' },
  error: { label: 'خطأ', tone: 'danger' },
};

export const SCREEN_LABEL: Record<string, string> = {
  '/splash': 'السبلاش',
  '/onboarding': 'التعريف',
  '/select-user-type': 'اختيار النوع',
  '/login': 'تسجيل الدخول',
  '/signup': 'إنشاء حساب',
  '/forgot-password': 'استعادة كلمة السر',
  '/set-new-password': 'كلمة سر جديدة',
  '/otp-verify': 'توثيق الهاتف',
  '/home/owner': 'الرئيسية (عميل)',
  '/home/provider': 'الرئيسية (مقدم)',
  '/request/create': 'إنشاء طلب',
  '/request/track': 'متابعة الطلب',
  '/request/providers': 'قائمة المقدمين',
  '/request/provider-details': 'تفاصيل مقدم',
  '/request/quote': 'عرض السعر',
  '/request/map': 'خريطة الموقع',
  '/orders/owner': 'طلباتي (عميل)',
  '/orders/provider': 'طلباتي (مقدم)',
  '/notifications': 'الإشعارات',
  '/notification/detail': 'تفصيل إشعار',
  '/profile': 'الملف الشخصي',
  '/profile/edit': 'تعديل البيانات',
  '/profile/cars': 'سياراتي',
  '/profile/change-password': 'تغيير كلمة السر',
  '/provider/workshop': 'بيانات الورشة',
  '/provider/specialties': 'التخصصات',
  '/provider/schedule': 'مواعيد العمل',
  '/profile/avatar': 'الصورة الشخصية',
  '/terms': 'الشروط',
  '/privacy': 'الخصوصية',
};

export const screenLabel = (s: string): string => SCREEN_LABEL[s] ?? s;

export type NavItem = {
  key: string;
  label: string;
  icon: string;
  group: 'عمليات' | 'تحليل' | 'مستخدمون' | 'حوكمة';
  hint?: string;
};

export const NAV: NavItem[] = [
  { key: 'overview', label: 'نظرة عامة', icon: 'gauge', group: 'عمليات' },
  { key: 'capacity', label: 'سعة النظام', icon: 'layers', group: 'عمليات', hint: 'نقطة الانكسار والتنبيه المبكر' },
  { key: 'orders', label: 'الطلبات', icon: 'clipboard', group: 'عمليات', hint: 'كل طلب وتفاصيله' },
  { key: 'support', label: 'الدعم', icon: 'headset', group: 'عمليات' },
  { key: 'messages', label: 'الرسائل', icon: 'bell', group: 'عمليات' },

  { key: 'users', label: 'المستخدمون', icon: 'users', group: 'تحليل', hint: 'فلاتر، نشاط، وإجراءات' },
  { key: 'analytics', label: 'التحليلات', icon: 'chart', group: 'تحليل' },
  { key: 'journeys', label: 'مسارات المستخدمين', icon: 'route', group: 'تحليل' },
  { key: 'telemetry', label: 'الأخطاء والتتبع', icon: 'activity', group: 'تحليل' },

  { key: 'reports', label: 'البلاغات', icon: 'flag', group: 'مستخدمون' },
  { key: 'moderation', label: 'الرقابة', icon: 'shield', group: 'مستخدمون' },

  { key: 'ai', label: 'مساعد محور', icon: 'spark', group: 'حوكمة' },
  { key: 'exports', label: 'التصدير', icon: 'download', group: 'حوكمة' },
  { key: 'settings', label: 'الإعدادات', icon: 'sliders', group: 'حوكمة' },
];

export const navByKey = (k: string) => NAV.find((n) => n.key === k);

/* ───────────────────────── capacity ───────────────────────── */
export type CapacityBand = 'green' | 'yellow' | 'orange' | 'red' | 'unknown';

export const CAPACITY_BAND: Record<CapacityBand, { label: string; color: string }> = {
  green: { label: 'آمنة', color: 'var(--ok)' },
  yellow: { label: 'انتباه', color: 'var(--warn)' },
  orange: { label: 'قريبة من الحد', color: 'var(--accent)' },
  red: { label: 'خطر', color: 'var(--danger)' },
  unknown: { label: 'غير مقيسة', color: 'var(--muted)' },
};

export const CAPACITY_METRICS: Record<string, { label: string; unit: 'bytes' | 'count'; hint?: string }> = {
  db_size_bytes: { label: 'حجم قاعدة البيانات', unit: 'bytes' },
  storage_bytes: { label: 'مساحة الملفات', unit: 'bytes', hint: 'تُقرأ من صفحة الاستخدام في Supabase' },
  realtime_connections: { label: 'اتصالات لحظية متزامنة', unit: 'count' },
  db_connections: { label: 'اتصالات قاعدة البيانات', unit: 'count' },
  edge_invocations_month: { label: 'استدعاءات الدوال شهريًا', unit: 'count', hint: 'غير مقيسة من القاعدة' },
  egress_bytes_month: { label: 'ترافيك الخروج شهريًا', unit: 'bytes', hint: 'غير مقيس من القاعدة' },
};
