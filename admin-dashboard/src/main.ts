import { createClient } from '@supabase/supabase-js';
import './style.css';

const SB_URL = import.meta.env.VITE_SUPABASE_URL as string;
const SB_KEY = import.meta.env.VITE_SUPABASE_ANON_KEY as string;

if (!SB_URL || !SB_KEY) {
  document.getElementById('app')!.innerHTML =
    '<div class="auth-wrap"><div class="auth-card">إعدادات البيئة ناقصة (VITE_SUPABASE_URL / VITE_SUPABASE_ANON_KEY)</div></div>';
  throw new Error('missing env');
}

const sb = createClient(SB_URL, SB_KEY, {
  auth: { persistSession: true, autoRefreshToken: true },
});

// MFA is never skipped in production: the flag is read only in dev and must be
// opted into explicitly (VITE_SKIP_MFA=true). `import.meta.env.DEV` is
// statically false in `vite build`, so this condition folds to false.
const SKIP_MFA = import.meta.env.DEV && import.meta.env.VITE_SKIP_MFA === 'true';

const app = document.getElementById('app')!;

const appEl = () => document.createElement('div');
const fmt = (v: any) =>
  v == null ? '—' : new Date(v).toLocaleString('ar-EG', { dateStyle: 'medium', timeStyle: 'short' });
// textContent → innerHTML escapes & < > only. Most call sites interpolate
// into attribute values (`data-name="${esc(x)}"`), where a quote in user data
// would close the attribute and inject a new one — so quotes are escaped too.
// `&quot;`/`&#39;` render identically inside text nodes.
const esc = (v: any) => {
  const d = appEl();
  d.textContent = v == null ? '' : String(v);
  return d.innerHTML.replace(/"/g, '&quot;').replace(/'/g, '&#39;');
};

type SessionState = {
  user_id: string;
  is_admin_row: boolean;
  aal: string;
  mfa_enrolled: boolean;
};

async function rpcSilent<T = any>(name: string, args: Record<string, any> = {}): Promise<T> {
  const { data, error } = await (sb.rpc as any)(name, args);
  if (error) throw error;
  return data as T;
}

// ---------------------------------------------------------------------------
// Inline SVG icon set (stroke = currentColor).
// ---------------------------------------------------------------------------
const I = (d: string) =>
  `<svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${d}</svg>`;
const ICONS = {
  gauge: I('<path d="M3.5 17a9 9 0 1 1 17 0"/><path d="M12 13l3.5-2.5"/><circle cx="12" cy="13" r="1.2"/>'),
  users: I('<path d="M16 21v-2a4 4 0 0 0-4-4H6a4 4 0 0 0-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M22 21v-2a4 4 0 0 0-3-3.87"/><path d="M16 3.13a4 4 0 0 1 0 7.75"/>'),
  download: I('<path d="M21 15v4a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2v-4"/><polyline points="7 10 12 15 17 10"/><line x1="12" y1="3" x2="12" y2="15"/>'),
  logout: I('<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/><polyline points="16 17 21 12 16 7"/><line x1="21" y1="12" x2="9" y2="12"/>'),
  search: I('<circle cx="11" cy="11" r="7"/><line x1="21" y1="21" x2="16.5" y2="16.5"/>'),
  x: I('<line x1="18" y1="6" x2="6" y2="18"/><line x1="6" y1="6" x2="18" y2="18"/>'),
  chevronL: I('<polyline points="15 18 9 12 15 6"/>'),
  chevronR: I('<polyline points="9 18 15 12 9 6"/>'),
  car: I('<path d="M5 17h14M6.5 17a1.5 1.5 0 1 1-3 0 1.5 1.5 0 0 1 3 0Zm13 0a1.5 1.5 0 1 1-3 0 1.5 1.5 0 0 1 3 0Z"/><path d="M5 17l-1.3-4.3A2 2 0 0 1 5.6 10h12.8a2 2 0 0 1 1.9 2.7L19 17"/><path d="M7 10l1.2-3.4A2 2 0 0 1 10.1 5h3.8a2 2 0 0 1 1.9 1.6L17 10"/>'),
  bell: I('<path d="M18 8a6 6 0 1 0-12 0c0 7-3 9-3 9h18s-3-2-3-9"/><path d="M13.7 21a2 2 0 0 1-3.4 0"/>'),
  shield: I('<path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10Z"/>'),
  star: I('<path d="M12 2l3.1 6.3 6.9 1-5 4.9 1.2 6.9L12 17.8 5.8 21l1.2-6.9-5-4.9 6.9-1L12 2Z"/>'),
  wrench: I('<path d="M14.7 6.3a4 4 0 0 0-5.4 5.4L3 18l3 3 6.3-6.3a4 4 0 0 0 5.4-5.4L15 12l-3-3 2.7-2.7Z"/>'),
  pin: I('<path d="M21 10c0 7-9 13-9 13S3 17 3 10a9 9 0 0 1 18 0Z"/><circle cx="12" cy="10" r="3"/>'),
  clipboard: I('<path d="M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2"/><rect x="8" y="2" width="8" height="4" rx="1"/>'),
  refresh: I('<polyline points="23 4 23 10 17 10"/><path d="M20.49 15a9 9 0 1 1-2.12-9.36L23 10"/>'),
  verified: `<svg viewBox="0 0 24 24" width="15" height="15" aria-hidden="true"><path fill="#1D9BF0" d="M12 1.6l2.4 1.9 3-.3 1 2.9 2.6 1.6-1 2.9 1 2.9-2.6 1.6-1 2.9-3-.3L12 22.4l-2.4-1.9-3 .3-1-2.9L3 16.3l1-2.9-1-2.9 2.6-1.6 1-2.9 3 .3z"/><path d="M8.2 12.3l2.6 2.6 4.9-5" fill="none" stroke="#fff" stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/></svg>`,
  chart: I('<path d="M3 3v18h18"/><path d="m19 9-5 5-4-4-3 3"/>'),
  activity: I('<polyline points="22 12 18 12 15 21 9 3 6 12 2 12"/>'),
  headset: I('<path d="M3 18v-6a9 9 0 0 1 18 0v6"/><path d="M21 19a2 2 0 0 1-2 2h-1a2 2 0 0 1-2-2v-3a2 2 0 0 1 2-2h3zM3 19a2 2 0 0 0 2 2h1a2 2 0 0 0 2-2v-3a2 2 0 0 0-2-2H3z"/>'),
  flag: I('<path d="M4 15s1-1 4-1 5 2 8 2 4-1 4-1V3s-1 1-4 1-5-2-8-2-4 1-4 1z"/><line x1="4" y1="22" x2="4" y2="15"/>'),
  block: I('<circle cx="12" cy="12" r="9"/><line x1="5.64" y1="5.64" x2="18.36" y2="18.36"/>'),
  trash: I('<polyline points="3 6 5 6 21 6"/><path d="M19 6l-1 14a2 2 0 0 1-2 2H8a2 2 0 0 1-2-2L5 6"/><path d="M10 11v6M14 11v6"/><path d="M9 6V4a1 1 0 0 1 1-1h4a1 1 0 0 1 1 1v2"/>'),
  pause: I('<circle cx="12" cy="12" r="9"/><line x1="10" y1="9" x2="10" y2="15"/><line x1="14" y1="9" x2="14" y2="15"/>'),
};

// ---------------------------------------------------------------------------
// Boot: decide what screen to show based on session + admin state.
// ---------------------------------------------------------------------------
async function boot() {
  app.innerHTML = '<div class="auth-wrap"><div class="auth-card">جارٍ التحميل…</div></div>';

  try {
    const { data: sessData } = await sb.auth.getSession();
    const session = sessData?.session;

    if (!session) {
      showAuth();
      return;
    }

    let st: SessionState;
    try {
      st = await rpcSilent<SessionState>('admin_session_state');
    } catch (e: any) {
      await sb.auth.signOut();
      showAuth('انتهت صلاحية الجلسة، سجل الدخول من جديد');
      return;
    }

    if (!st.is_admin_row) {
      showUnauthorized();
      return;
    }

    if (SKIP_MFA) {
      showDashboard();
      return;
    }

    if (!st.mfa_enrolled) {
      await showEnroll();
      return;
    }

    const aal = st.aal;
    if (aal !== 'aal2') {
      await showAalVerify();
      return;
    }

    showDashboard();
  } catch (e: any) {
    showLoadError(e?.message ?? String(e), boot);
  }
}

// ---------------------------------------------------------------------------
// Auth screen: sign-in with existing account, or create the admin account
// (email-based; server trigger picks it up via signup_source=admin_dashboard).
// ---------------------------------------------------------------------------
function showAuth(message?: string) {
  app.innerHTML = '';
  const wrap = appEl();
  wrap.className = 'auth-wrap';
  wrap.innerHTML = `
    <div class="auth-card">
      <h1>برج مراقبة محور</h1>
      <div class="sub">لوحة الأدمن — دخول بالإيميل والتحقق بخطوة إضافية</div>
      <div class="msg info" id="msg"></div>
      <div class="auth-tabs">
        <button id="tab-login" class="active">تسجيل الدخول</button>
        <button id="tab-signup">إنشاء حساب أدمن</button>
      </div>

      <form id="login-form">
        <div class="field"><label>البريد الإلكتروني</label><input id="li-email" type="email" required dir="ltr" /></div>
        <div class="field"><label>كلمة السر</label><input id="li-pass" type="password" required dir="ltr" /></div>
        <button style="width:100%; margin-top:8px" type="submit">دخول</button>
      </form>

      <form id="signup-form" class="hidden">
        <div class="field"><label>البريد الإلكتروني</label><input id="su-email" type="email" required dir="ltr" /></div>
        <div class="field"><label>كلمة السر (12+ حرف)</label><input id="su-pass" type="password" required minlength="12" dir="ltr" /></div>
        <button style="width:100%; margin-top:8px" type="submit">إنشاء الحساب</button>
        <div class="sub" style="margin-top:10px">
          الحساب يُنشأ خارج التطبيق تمامًا. بعد إنشائه: فعّل البريد، سجل دخول،
          ثم سيُطلب منك ضبط التحقق بخطوة إضافية على جهازين قبل فتح اللوحة.
        </div>
      </form>
    </div>`;

  app.appendChild(wrap);

  const msg = wrap.querySelector('#msg') as HTMLDivElement;
  const setMsg = (text: string, kind: 'err' | 'info' | 'warn' = 'err') => {
    msg.textContent = text;
    msg.className = `msg ${kind} show`;
  };
  if (message) setMsg(message, 'warn');

  const tabLogin = wrap.querySelector('#tab-login') as HTMLButtonElement;
  const tabSignup = wrap.querySelector('#tab-signup') as HTMLButtonElement;
  const loginForm = wrap.querySelector('#login-form') as HTMLFormElement;
  const signupForm = wrap.querySelector('#signup-form') as HTMLFormElement;

  tabLogin.onclick = () => {
    tabLogin.classList.add('active');
    tabSignup.classList.remove('active');
    loginForm.classList.remove('hidden');
    signupForm.classList.add('hidden');
  };
  tabSignup.onclick = () => {
    tabSignup.classList.add('active');
    tabLogin.classList.remove('active');
    signupForm.classList.remove('hidden');
    loginForm.classList.add('hidden');
  };

  loginForm.onsubmit = async (ev) => {
    ev.preventDefault();
    const email = (wrap.querySelector('#li-email') as HTMLInputElement).value.trim();
    const password = (wrap.querySelector('#li-pass') as HTMLInputElement).value;
    const btn = loginForm.querySelector('button[type=submit]') as HTMLButtonElement;
    btn.disabled = true;
    const { error } = await sb.auth.signInWithPassword({ email, password });
    btn.disabled = false;
    if (error) return setMsg(error.message);
    boot();
  };

  signupForm.onsubmit = async (ev) => {
    ev.preventDefault();
    const email = (wrap.querySelector('#su-email') as HTMLInputElement).value.trim();
    const password = (wrap.querySelector('#su-pass') as HTMLInputElement).value;
    const btn = signupForm.querySelector('button[type=submit]') as HTMLButtonElement;
    btn.disabled = true;
    const { data, error } = await sb.auth.signUp({
      email,
      password,
      // Server trigger keys on this exact field: auth-only account, no app profile.
      options: { data: { signup_source: 'admin_dashboard' } },
    });
    btn.disabled = false;
    if (error) return setMsg(error.message);
    if (!data.session) {
      return setMsg('تم إنشاء الحساب. افتح بريدك وفعّل الحساب ثم سجل الدخول هنا.', 'info');
    }
    boot();
  };
}

// ---------------------------------------------------------------------------
// Unauthorized: signed in but NOT on the admins list.
// ---------------------------------------------------------------------------
function showUnauthorized() {
  app.innerHTML = '';
  const wrap = appEl();
  wrap.className = 'auth-wrap';
  wrap.innerHTML = `
    <div class="auth-card">
      <h1>غير مصرح</h1>
      <div class="sub">
        الحساب ده مش في قائمة الأدمن. الملّ أي أدمن لو أضيف معرّفه في جدول
        public.admins (خطوة SQL يدوية للمالك) ورجّع الدخول من هنا.
      </div>
      <button id="out">رجوع لتسجيل الدخول</button>
    </div>`;
  app.appendChild(wrap);
  (wrap.querySelector('#out') as HTMLButtonElement).onclick = async () => {
    await sb.auth.signOut();
    showAuth();
  };
}

// شاشة خطأ موحّدة لمسارات التحقق: تعرض السبب مع إعادة محاولة أو خروج،
// بدل التعليق على رسالة تحميل أو توجيه المستخدم للتفعيل عند خطأ قراءة.
function showLoadError(message: string, retry: () => void) {
  app.innerHTML = '';
  const wrap = appEl();
  wrap.className = 'auth-wrap';
  wrap.innerHTML = `
    <div class="auth-card">
      <h1>تعذّر إكمال التحقق</h1>
      <div class="msg err show">${esc(message)}</div>
      <button id="retry" style="width:100%">إعادة المحاولة</button>
      <button class="linklike" id="out">تسجيل الخروج</button>
    </div>`;
  app.appendChild(wrap);
  (wrap.querySelector('#retry') as HTMLButtonElement).onclick = () => retry();
  (wrap.querySelector('#out') as HTMLButtonElement).onclick = async () => {
    await sb.auth.signOut();
    showAuth();
  };
}

// ---------------------------------------------------------------------------
// TOTP enrollment (first time). Only reachable when SKIP_MFA = false.
// ---------------------------------------------------------------------------
async function showEnroll(shellMsg?: string) {
  app.innerHTML =
    '<div class="auth-wrap"><div class="auth-card">جارٍ تجهيز التحقق بخطوة إضافية…</div></div>';

  // التفعيل المهجور يُنشئ عاملًا غير موثّق في كل محاولة؛ ننظّفها قبل الإنشاء
  // حتى لا تتراكم عوامل يتيمة على الحساب.
  const { data: factorsData, error: listError } = await sb.auth.mfa.listFactors();
  if (listError || !factorsData) {
    showLoadError(listError?.message ?? 'تعذّر جلب عوامل التحقق', showEnroll);
    return;
  }
  const pendingFactors = factorsData.all.filter((f) => f.status !== 'verified');
  for (const pending of pendingFactors) {
    const { error: unenrollError } = await sb.auth.mfa.unenroll({
      factorId: pending.id,
    });
    if (unenrollError) {
      showLoadError(unenrollError.message ?? String(unenrollError), showEnroll);
      return;
    }
  }

  const { data, error } = await sb.auth.mfa.enroll({
    factorType: 'totp',
    friendlyName: 'mahwar-admin',
  });
  if (error || !data) {
    app.innerHTML = '';
    const wrap = appEl();
    wrap.className = 'auth-wrap';
    wrap.innerHTML = `<div class="auth-card"><h1>خطأ</h1><div class="sub">${esc(error?.message ?? 'تعذّر إنشاء عامل التحقق')}</div><button id="out">تسجيل خروج</button></div>`;
    app.appendChild(wrap);
    (wrap.querySelector('#out') as HTMLButtonElement).onclick = async () => {
      await sb.auth.signOut();
      showAuth();
    };
    return;
  }

  const { totp } = data;
  const qrSvg = totp.qr_code;
  const secret = totp.secret;

  app.innerHTML = '';
  const wrap = appEl();
  wrap.className = 'auth-wrap';
  wrap.innerHTML = `
    <div class="auth-card">
      <h1>ضبط التحقق بخطوة إضافية</h1>
      ${shellMsg ? `<div class="msg warn show">${esc(shellMsg)}</div>` : ''}
      <div class="sub">
        1) افتح تطبيق المصادقة (Google Authenticator أو مشابه) وامسح الرمز.
        2) <b>كرّر الخطوة على جهاز تاني</b> بإدخال الكود اليدوي تحت — Supabase ما عنده أكواد استرجاع.
        3) أدخل الكود الحالي هنا لتتمييع.
      </div>
      <div class="qr center hidden" id="qr">${qrSvg}</div>
      <div class="field">
        <label>الكود اليدوي (أدخله كزر إضافة في التطبيق على جهازين)</label>
        <input id="secret" value="${esc(secret)}" readonly dir="ltr" style="font-family: monospace" />
      </div>
      <div class="field">
        <label>الكود المكوّن من 6 أرقام</label>
        <input id="code" inputmode="numeric" maxlength="6" placeholder="123456" dir="ltr" />
      </div>
      <button id="confirm" style="width:100%">تحقق وفعّل</button>
      <div class="msg err" id="err"></div>
    </div>`;
  app.appendChild(wrap);

  const qrBox = wrap.querySelector('#qr') as HTMLDivElement;
  if (qrSvg.startsWith('<svg')) qrBox.classList.remove('hidden');

  (wrap.querySelector('#confirm') as HTMLButtonElement).onclick = async () => {
    const code = (wrap.querySelector('#code') as HTMLInputElement).value.trim();
    const err = wrap.querySelector('#err') as HTMLDivElement;
    if (!/^\d{6}$/.test(code)) {
      err.textContent = 'دخّل 6 أرقام';
      err.className = 'msg err show';
      return;
    }
    try {
      const challenge = await sb.auth.mfa.challenge({ factorId: data.id });
      if (challenge.error) throw challenge.error;
      const { error: vErr } = await sb.auth.mfa.verify({
        factorId: data.id,
        challengeId: challenge.data.id,
        code,
      });
      if (vErr) throw vErr;
      boot();
    } catch (e: any) {
      err.textContent = e.message ?? String(e);
      err.className = 'msg err show';
    }
  };
}

// ---------------------------------------------------------------------------
// AAL verify (factor already enrolled, session still aal1).
// ---------------------------------------------------------------------------
async function showAalVerify() {
  app.innerHTML = '<div class="auth-wrap"><div class="auth-card">جارٍ الفحص…</div></div>';
  const { data: factorsData, error } = await sb.auth.mfa.listFactors();
  if (error || !factorsData) {
    // خطأ في القراءة لا يعني عدم وجود عامل: لا نوجّه إلى شاشة التفعيل.
    showLoadError(error?.message ?? 'تعذّر جلب عوامل التحقق', showAalVerify);
    return;
  }
  const factors = factorsData.all.filter(
    (f) => f.factor_type === 'totp' && f.status === 'verified',
  );
  const factor = factors[0] ?? null;
  if (!factor) {
    await showEnroll();
    return;
  }

  app.innerHTML = '';
  const wrap = appEl();
  wrap.className = 'auth-wrap';
  wrap.innerHTML = `
    <div class="auth-card">
      <h1>تحقق بخطوة إضافية</h1>
      <div class="sub">دخّل الكود المؤقت (6 أرقام) من تطبيق المصادقة.</div>
      <div class="field"><input id="code" inputmode="numeric" maxlength="6" placeholder="123456" dir="ltr" /></div>
      <button id="confirm" style="width:100%">تحقق</button>
      <div class="msg err" id="err"></div>
      <button class="linklike" id="out">تسجيل الخروج</button>
    </div>`;
  app.appendChild(wrap);

  (wrap.querySelector('#confirm') as HTMLButtonElement).onclick = async () => {
    const code = (wrap.querySelector('#code') as HTMLInputElement).value.trim();
    const err = wrap.querySelector('#err') as HTMLDivElement;
    try {
      const challenge = await sb.auth.mfa.challenge({ factorId: factor.id });
      if (challenge.error) throw challenge.error;
      const { error } = await sb.auth.mfa.verify({
        factorId: factor.id,
        challengeId: challenge.data.id,
        code,
      });
      if (error) throw error;
      boot();
    } catch (e: any) {
      err.textContent = e.message ?? String(e);
      err.className = 'msg err show';
    }
  };
  (wrap.querySelector('#out') as HTMLButtonElement).onclick = async () => {
    await sb.auth.signOut();
    showAuth();
  };
}

// ---------------------------------------------------------------------------
// Dashboard shell: sidebar + views (overview / users / exports) + drawer.
// ---------------------------------------------------------------------------
const listState = {
  page: 1,
  pageSize: 25,
  search: '' as string,
  role: '' as string,
  totalPages: 1,
  total: 0,
};

const ORDER_STATUS: Record<string, { label: string; cls: string }> = {
  pending: { label: 'بانتظار موافقة', cls: 'st-pending' },
  priced: { label: 'تم التسعير', cls: 'st-priced' },
  confirmed: { label: 'مؤكد', cls: 'st-confirmed' },
  awaiting_completion: { label: 'بانتظار تأكيد الإغلاق', cls: 'st-pending' },
  rejected_by_provider: { label: 'مرفوض من مقدم الخدمة', cls: 'st-rejected' },
  rejected_by_owner: { label: 'مرفوض من المالك', cls: 'st-rejected' },
  cancelled: { label: 'مُلغى', cls: 'st-cancelled' },
  completed: { label: 'مكتمل', cls: 'st-completed' },
};

const ROLE_LABEL: Record<string, string> = {
  car_owner: 'مالك سيارة',
  provider: 'مقدم خدمة',
  verified: 'حسابات موثقة',
};

// «موثّق» = مقدم خدمة مرّ على انضمامه يومان — نفس قاعدة العلامة في التطبيق.
const VERIFIED_AFTER_MS = 2 * 24 * 60 * 60 * 1000;
const isVerifiedUser = (u: any): boolean =>
  u?.role === 'provider' &&
  !!u?.created_at &&
  Date.now() - new Date(u.created_at).getTime() >= VERIFIED_AFTER_MS;
const verifiedMark = `<span class="verified-mark" title="حساب موثّق">${ICONS.verified}</span>`;

// تقييمات ذكية: التقييم الحقيقي يُنشر فورًا، والمشكوك ينتظر قرارًا هنا.
const RATING_STATUS: Record<string, { label: string; cls: string }> = {
  pending: { label: 'بانتظار المراجعة', cls: 'st-pending' },
  approved: { label: 'معتمد', cls: 'st-completed' },
  rejected: { label: 'مرفوض', cls: 'st-rejected' },
};

const RATING_REASON_LABEL: Record<string, string> = {
  short_order: 'مدة الطلب قصيرة جدًا',
  implausible_movement: 'حركة غير منطقية للمزوّد',
  new_account: 'حساب عميل جديد',
  rating_burst: 'تقييمات متعددة في يوم',
  repeat_rating: 'تقييم متكرر لنفس المزوّد',
  comment_link: 'التعليق فيه رابط/أرقام',
};

const ratingsState = {
  page: 1,
  pageSize: 20,
  status: 'pending' as string,
  totalPages: 1,
  total: 0,
};

// ---------------------------------------------------------------------------
// Navigation helper: تبديل الصفحة مع تمرير فلاتر (يُعاد تحميل الصفحة الهدف
// داخل nav-click handler — لذلك ضبط state هنا يكفي، القيم تظهر في الأدوات).
// ---------------------------------------------------------------------------
type GoPrefs = { role?: string; search?: string; status?: string };

function goTo(view: string, prefs: GoPrefs = {}) {
  if (view === 'users') {
    listState.page = 1;
    listState.role = prefs.role ?? '';
    listState.search = prefs.search ?? '';
  } else if (view === 'orders') {
    ordersState.page = 1;
    ordersState.status = prefs.status ?? '';
    ordersState.search = prefs.search ?? '';
  }
  document
    .querySelector<HTMLElement>(`.nav-item[data-view="${view}"]`)
    ?.click();
}

function showDashboard() {
  app.innerHTML = '';
  const root = appEl();
  root.className = 'shell';
  root.innerHTML = `
    <aside class="side">
      <div class="brand">
        <span class="brand-mark">${ICONS.gauge}</span>
        <div>
          <div class="brand-name">برج مراقبة محور</div>
          <div class="brand-sub">لوحة الأدمن</div>
        </div>
      </div>

      <nav class="nav">
        <div class="nav-group">عام</div>
        <button class="nav-item active" data-view="overview">${ICONS.gauge}<span>لوحة القياس</span></button>
        <button class="nav-item" data-view="analytics">${ICONS.chart}<span>التحليلات</span></button>
        <button class="nav-item" data-view="users">${ICONS.users}<span>المستخدمون</span></button>
        <button class="nav-item" data-view="activity">${ICONS.chart}<span>نشاط المستخدمين</span></button>
        <button class="nav-item" data-view="client-events">${ICONS.activity}<span>أحداث التطبيق</span></button>
        <button class="nav-item" data-view="orders">${ICONS.clipboard}<span>الطلبات</span></button>
        <button class="nav-item" data-view="reports">${ICONS.flag}<span>الشكاوى المرتبطة بالطلبات</span></button>
        <button class="nav-item" data-view="review-reports">${ICONS.flag}<span>بلاغات التقييمات</span></button>
        <button class="nav-item" data-view="ratings">${ICONS.star}<span>التقييمات</span></button>
        <button class="nav-item" data-view="bans">${ICONS.shield}<span>سجل الحظر</span></button>
        <button class="nav-item" data-view="blocks">${ICONS.block}<span>حظر بين المستخدمين</span></button>
        <button class="nav-item" data-view="frozen">${ICONS.pause}<span>الحسابات المجمّدة</span></button>
        <button class="nav-item" data-view="messages">${ICONS.bell}<span>الرسائل والإشعارات</span></button>
        <button class="nav-item" data-view="support">${ICONS.headset}<span>الدعم والشكاوى</span></button>
        <button class="nav-item" data-view="ai-reports">${ICONS.star}<span>تقارير الأسبوع</span></button>
        <button class="nav-item" data-view="exports">${ICONS.download}<span>التصدير</span></button>
      </nav>

      <div class="side-foot">
        <div class="who" id="who"></div>
        <button class="nav-item logout" id="logout">${ICONS.logout}<span>تسجيل الخروج</span></button>
      </div>
    </aside>

    <main class="main">
      <section class="view" id="view-overview"></section>
      <section class="view hidden" id="view-analytics"></section>
      <section class="view hidden" id="view-users"></section>
      <section class="view hidden" id="view-activity"></section>
      <section class="view hidden" id="view-client-events"></section>
      <section class="view hidden" id="view-orders"></section>
      <section class="view hidden" id="view-reports"></section>
      <section class="view hidden" id="view-review-reports"></section>
      <section class="view hidden" id="view-ratings"></section>
      <section class="view hidden" id="view-bans"></section>
      <section class="view hidden" id="view-blocks"></section>
      <section class="view hidden" id="view-frozen"></section>
      <section class="view hidden" id="view-messages"></section>
      <section class="view hidden" id="view-support"></section>
      <section class="view hidden" id="view-ai-reports"></section>
      <section class="view hidden" id="view-exports"></section>
    </main>

    <div class="drawer-overlay hidden" id="drawer-overlay"><div class="drawer" id="drawer"></div></div>
  `;
  app.appendChild(root);

  sb.auth.getUser().then(({ data }) => {
    (root.querySelector('#who') as HTMLElement).textContent = data?.user?.email ?? '';
  });

  (root.querySelector('#logout') as HTMLButtonElement).onclick = async () => {
    await sb.auth.signOut();
    showAuth();
  };

  const navButtons = Array.from(root.querySelectorAll('.nav-item[data-view]')) as HTMLButtonElement[];
  const viewRenderers: Record<string, (el: HTMLElement) => void> = {
    overview: (el) => void renderOverview(el),
    analytics: (el) => void renderAnalytics(el),
    users: renderUsers,
    activity: renderActivity,
    'client-events': (el) => renderClientEvents(el),
    orders: renderOrders,
    reports: (el) => void renderReports(el),
    'review-reports': (el) => renderReviewReports(el),
    ratings: (el) => void renderRatings(el),
    bans: renderBans,
    blocks: (el) => void renderUserBlocks(el),
    frozen: (el) => void renderFrozenAccounts(el),
    messages: renderMessages,
    support: (el) => void renderSupport(el),
    'ai-reports': (el) => renderAiReports(el),
    exports: renderExports,
  };
  navButtons.forEach((b) => {
    b.onclick = () => {
      navButtons.forEach((x) => x.classList.remove('active'));
      b.classList.add('active');
      const v = b.dataset.view!;
      root.querySelectorAll('.view').forEach((el) => el.classList.add('hidden'));
      const section = root.querySelector(`#view-${v}`) as HTMLElement;
      section.classList.remove('hidden');
      // تدفق الحيّة دائما: كل زيارةللصفحة تعيد ال rendering لازمة لأقدح الأدمن
      // (خصوصًا من الاختصارات المauche لصفحة بتقييد الن).
      viewRenderers[v]?.(section);
    };
  });

  renderOverview(root.querySelector('#view-overview') as HTMLElement);
  renderUsers(root.querySelector('#view-users') as HTMLElement);
  renderOrders(root.querySelector('#view-orders') as HTMLElement);
  renderReports(root.querySelector('#view-reports') as HTMLElement);
  renderBans(root.querySelector('#view-bans') as HTMLElement);
  renderMessages(root.querySelector('#view-messages') as HTMLElement);
  renderExports(root.querySelector('#view-exports') as HTMLElement);
}

// ---------------------------------------------------------------------------
// View: overview (stat cards + orders-by-status chips + latest activity).
// ---------------------------------------------------------------------------
async function renderOverview(v: HTMLElement) {
  v.innerHTML = `
    <h1 class="view-title">${ICONS.gauge} لوحة القياس</h1>
    <div class="cards" id="ov-cards"></div>
    <div class="ov-grid">
      <div>
        <div class="panel">
          <h2>${ICONS.clipboard} الطلبات بالحالة</h2>
          <div id="ov-status" class="status-grid"><span class="muted">جارٍ التحميل…</span></div>
        </div>

        <div class="panel">
          <h2>${ICONS.bell} أحدث الطلبات (آخر 5)</h2>
          <div id="ov-orders"><span class="muted">جارٍ التحميل…</span></div>
        </div>
      </div>
      <div>
        <div class="panel">
          <h2>${ICONS.users} أحدث المستخدمين المنضمين (آخر 5)</h2>
          <div id="ov-users"><span class="muted">جارٍ التحميل…</span></div>
        </div>

        <div class="panel">
          <h2>${ICONS.shield} حالة النظام</h2>
          <div id="ov-system"><span class="muted">جارٍ التحميل…</span></div>
          <div class="btn-row">
            <button class="secondary" data-goto="analytics">${ICONS.chart} التحليلات</button>
            <button class="secondary" data-goto="users">${ICONS.users} المستخدمون</button>
            <button class="secondary" data-goto="exports">${ICONS.download} التصدير</button>
          </div>
        </div>
      </div>
    </div>`;

  v.querySelectorAll('[data-goto]').forEach((b) => {
    (b as HTMLButtonElement).onclick = () => {
      (
        document.querySelector(`.nav-item[data-view="${(b as HTMLElement).dataset.goto}"]`) as
          | HTMLButtonElement
          | null
      )?.click();
    };
  });

  try {
    const [c, act] = await Promise.all([
      rpcSilent('admin_dashboard_counts'),
      rpcSilent('admin_recent_activity').catch(() => null),
    ]);

    // ---- stat cards (كل بطاقة اختصار لصفحتها التفصيلية) ---------------------
    const cards: { v: any; k: string; i: string; cls: string; go: string; p?: GoPrefs }[] = [
      { v: c.users_total, k: 'إجمالي المستخدمين', i: ICONS.users, cls: 'ac-blue', go: 'users' },
      { v: c.users_owners, k: 'أصحاب سيارات', i: ICONS.car, cls: 'ac-teal', go: 'users', p: { role: 'car_owner' } },
      { v: c.users_providers, k: 'مقدمو خدمة', i: ICONS.wrench, cls: 'ac-orange', go: 'users', p: { role: 'provider' } },
      { v: c.providers_online, k: 'متصلون الآن (مقدمي الخدمة)', i: ICONS.pin, cls: 'ac-green', go: 'users', p: { role: 'provider' } },
      { v: c.users_created_24h, k: 'مستخدمون جدد (24 ساعة)', i: ICONS.bell, cls: 'ac-purple', go: 'users' },
      { v: c.users_created_7d, k: 'مستخدمون جدد (7 أيام)', i: ICONS.bell, cls: 'ac-purple', go: 'users' },
      { v: c.orders_total, k: 'إجمالي الطلبات', i: ICONS.clipboard, cls: 'ac-blue', go: 'orders' },
      { v: c.orders_created_24h, k: 'طلبات (24 ساعة)', i: ICONS.clipboard, cls: 'ac-teal', go: 'orders' },
      { v: c.orders_created_7d, k: 'طلبات (7 أيام)', i: ICONS.clipboard, cls: 'ac-teal', go: 'orders' },
      { v: c.notifications_total, k: 'الإشعارات', i: ICONS.bell, cls: 'ac-orange', go: 'messages' },
    ];
    (v.querySelector('#ov-cards') as HTMLElement).innerHTML = cards
      .map(
        (x) =>
          `<div class="card clickable ${x.cls}" data-go="${x.go}" data-role="${esc(x.p?.role ?? '')}" title="اضغط لفتح التفاصيل"><div class="card-icon">${x.i}</div><div><div class="v">${esc(x.v ?? 0)}</div><div class="k">${esc(x.k)}</div></div></div>`
      )
      .join('');
    (v.querySelector('#ov-cards') as HTMLElement)
      .querySelectorAll<HTMLElement>('.card[data-go]')
      .forEach((card) => {
        card.onclick = () =>
          goTo(card.dataset.go!, {
            role: card.dataset.role || undefined,
          });
      });

    // ---- orders by status (كل chip اختصار لصفحة الطلبات بالفلتر) ------------
    const st = v.querySelector('#ov-status') as HTMLElement;
    st.innerHTML =
      Object.entries(c.orders_by_status ?? {})
        .map(([k, val]) => {
          const meta = ORDER_STATUS[k] ?? { label: k, cls: '' };
          return `<div class="status-chip clickable ${meta.cls}" data-status="${esc(k)}" title="اضغط لعرض هذه الطلبات في صفحة الطلبات"><span>${esc(meta.label)}</span><b>${esc(val ?? 0)}</b></div>`;
        })
        .join('') || '<span class="muted">لا طلبات</span>';
    st.querySelectorAll<HTMLElement>('.status-chip.clickable').forEach((chip) => {
      chip.onclick = () => goTo('orders', { status: chip.dataset.status ?? '' });
    });

    // ---- latest orders ------------------------------------------------------
    const ordersBox = v.querySelector('#ov-orders') as HTMLElement;
    ordersBox.innerHTML =
      (act?.latest_orders ?? [])
        .map(
          (o: any) =>
            `<div class="list-item"><span class="badge ${ORDER_STATUS[o.status]?.cls ?? ''}">${esc(ORDER_STATUS[o.status]?.label ?? o.status)}</span>
              <span>${esc(o.service ?? '—')}</span>
              <span class="muted">· ${esc(o.owner_name ?? '—')} ← ${esc(o.provider_name ?? '—')}</span>
              ${o.offered_price != null ? `<b>${esc(o.offered_price)} جنيه</b>` : ''}
              <span class="muted small">· ${fmt(o.created_at)}</span></div>`
        )
        .join('') || '<div class="muted">لا طلبات بعد</div>';

    // ---- latest users -------------------------------------------------------
    const usersBox = v.querySelector('#ov-users') as HTMLElement;
    usersBox.innerHTML =
      (act?.latest_users ?? [])
        .map(
          (u: any) =>
            `<div class="list-item clickable" data-uid="${esc(u.id)}">
              ${u.role === 'provider' ? '<span class="badge provider">مقدم خدمة</span>' : '<span class="badge owner">مالك سيارة</span>'}
              <span>${esc(u.full_name ?? '—')}</span>
              <span dir="ltr" class="muted small">${esc(u.phone ?? '')}</span>
              <span class="muted small">· ${fmt(u.created_at)}</span>
            </div>`
        )
        .join('') || '<div class="muted">لا مستخدمين</div>';
    usersBox.querySelectorAll('[data-uid]').forEach((el) => {
      (el as HTMLElement).onclick = () => openDrawer((el as HTMLElement).dataset.uid!);
    });

    // ---- system state -------------------------------------------------------
    (v.querySelector('#ov-system') as HTMLElement).innerHTML = `
      <div class="list-item">${ICONS.shield} <span>قائمة الأدمن: <b>1 حساب</b> (حسابك)</span></div>
      ${SKIP_MFA
        ? '<div class="list-item warn-item">التحقق بخطوة إضافية معطّل في وضع التطوير المحلي فقط (VITE_SKIP_MFA=true).</div>'
        : '<div class="list-item">الحماية بخطوة إضافية مفعّلة</div>'}
      <div class="list-item">الاتصال: مشروع <code dir="ltr" class="tiny">trgesfzoj</code> · البيانات حية من قاعدة البيانات</div>`;
  } catch (e: any) {
    (v.querySelector('#ov-cards') as HTMLElement).innerHTML =
      `<div class="card"><div class="k">${esc(e?.message ?? 'خطأ')}</div></div>`;
  }
}

// ---------------------------------------------------------------------------
// View: analytics (timeline charts + UX funnel + retention + page paths).
// ---------------------------------------------------------------------------
const analyticsState = { days: 14, role: 'car_owner' };

const PATH_LABELS: Record<string, string> = {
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

function pathLabel(s: string): string {
  return PATH_LABELS[s] ?? s;
}

function fmtDur(sec: number): string {
  if (!sec || sec <= 0) return '—';
  const m = Math.floor(sec / 60);
  const s = Math.round(sec % 60);
  return m > 0 ? `${m} د ${s} ث` : `${s} ث`;
}

function svgBars(values: number[], labels: string[], color: string): string {
  const max = Math.max(1, ...values);
  const n = values.length;
  const w = 100 / n;
  const bars = values
    .map((val, i) => {
      const h = Math.max((val / max) * 30, val > 0 ? 1.4 : 0);
      const x = i * w + w * 0.15;
      const bw = w * 0.7;
      const y = 33 - h;
      return `<rect x="${x.toFixed(2)}" y="${y.toFixed(2)}" width="${bw.toFixed(2)}" height="${h.toFixed(2)}" fill="${color}" rx="0.5"><title>${labels[i]}: ${val}</title></rect>` +
        (val > 0 ? `<text x="${(x + bw / 2).toFixed(2)}" y="${(y - 1.2).toFixed(2)}" font-size="2.5" text-anchor="middle" fill="currentColor" opacity=".75">${val}</text>` : '');
    })
    .join('');
  const axis = labels
    .map((l, i) => `${i % 2 === 0 ? `<text x="${(i * w + w / 2).toFixed(2)}" y="40" font-size="2.5" text-anchor="middle" fill="currentColor" opacity=".5">${l}</text>` : ''}`)
    .join('');
  return `<svg viewBox="0 0 100 42" preserveAspectRatio="none" style="width:100%;height:170px">${bars}${axis}</svg>`;
}

function funnelRow(label: string, count: number, base: number, color = 'var(--accent)'): string {
  const pct = base > 0 ? Math.round((count / base) * 100) : 0;
  return `<div class="funnel-row">
    <span class="f-label">${esc(label)}</span>
    <div class="f-bar"><span style="width:${Math.min(pct, 100)}%;background:${color}"></span></div>
    <b>${esc(count)}</b><span class="muted small">${pct}%</span>
  </div>`;
}

function renderAnalytics(v: HTMLElement) {
  const d = analyticsState.days;
  v.innerHTML = `
    <h1 class="view-title">${ICONS.chart} التحليلات وتجربة المستخدم</h1>

    <div class="panel">
      <div class="panel-head">
        <h2>${ICONS.chart} المخطط الزمني</h2>
        <div class="btn-row">
          <button class="chip-btn ${d === 7 ? 'active' : ''}" data-days="7">7 أيام</button>
          <button class="chip-btn ${d === 14 ? 'active' : ''}" data-days="14">14 يوم</button>
          <button class="chip-btn ${d === 30 ? 'active' : ''}" data-days="30">30 يوم</button>
        </div>
      </div>
      <div class="charts-grid">
        <div><h3>مستخدمون جدد لكل يوم</h3><div id="a-chart-users"><span class="muted">جارٍ التحميل…</span></div></div>
        <div><h3>طلبات جديدة لكل يوم</h3><div id="a-chart-orders"><span class="muted">جارٍ التحميل…</span></div></div>
        <div><h3>طلبات مكتملة لكل يوم</h3><div id="a-chart-completed"><span class="muted">جارٍ التحميل…</span></div></div>
        <div><h3>إشعارات مرسلة لكل يوم</h3><div id="a-chart-notifs"><span class="muted">جارٍ التحميل…</span></div></div>
      </div>
    </div>

    <div class="cards" id="a-ret"></div>

    <div class="panel">
      <h2>${ICONS.users} قمع تجربة المستخدم (من الأنضمام إلى إتمام الطلب)</h2>
      <div class="sub">كل صف نسبته من إجمالي المستخدمين — لو الرقم صغير فمكان مانع في التجربة قبل منحس.</div>
      <div id="a-funnel"><span class="muted">جارٍ التحميل…</span></div>
    </div>

    <div class="panel">
      <div class="panel-head">
        <h2>${ICONS.clipboard} مسارات المستخدمين داخل التطبيق</h2>
        <div class="btn-row">
          <button class="chip-btn ${analyticsState.role === 'car_owner' ? 'active' : ''}" data-path-role="car_owner">العملاء</button>
          <button class="chip-btn ${analyticsState.role === 'provider' ? 'active' : ''}" data-path-role="provider">مقدمو الخدمة</button>
        </div>
      </div>
      <div class="sub">أي شاشة يتجه إليها المستخدم وكم يقضي تحت كل شاشة — والانتقالات الأكثر شائعًا (شاشة ← شاشة).</div>
      <div id="a-paths"><span class="muted">جارٍ التحميل…</span></div>
    </div>`;

  v.querySelectorAll<HTMLButtonElement>('.chip-btn[data-days]').forEach((b) => {
    b.onclick = () => {
      analyticsState.days = Number(b.dataset.days);
      renderAnalytics(v);
    };
  });

  v.querySelectorAll<HTMLButtonElement>('.chip-btn[data-path-role]').forEach((b) => {
    b.onclick = () => {
      analyticsState.role = b.dataset.pathRole!;
      renderAnalytics(v);
    };
  });

  loadAnalytics(v);
}

async function loadPagePaths(v: HTMLElement) {
  const el = v.querySelector('#a-paths') as HTMLElement | null;
  if (!el) return;
  el.innerHTML = '<span class="muted">جارٍ التحميل…</span>';
  try {
    const data: any = await rpcSilent('admin_page_paths');
    const role = data?.roles?.[analyticsState.role];
    const screens: any[] = role?.screens ?? [];
    const paths: any[] = role?.paths ?? [];

    // عدادات الأحداث لكل دور → تظهر على أزرار التبويب نفسها، فمش هتضيع
    // البيانات تحت تبويب مش مفتوح.
    const counts: Record<string, number> = {
      car_owner: Number(data?.roles?.car_owner?.events ?? 0),
      provider: Number(data?.roles?.provider?.events ?? 0),
    };
    v.querySelectorAll<HTMLButtonElement>('.chip-btn[data-path-role]').forEach((b) => {
      const r = b.dataset.pathRole!;
      b.textContent = `${r === 'car_owner' ? 'العملاء' : 'مقدمو الخدمة'} (${counts[r] ?? 0})`;
      b.classList.toggle('active', analyticsState.role === r);
    });

    if (!role || (screens.length === 0 && paths.length === 0)) {
      el.innerHTML = `<div class="muted">لا زيارات مسجَّلة لتبويب «${analyticsState.role === 'car_owner' ? 'العملاء' : 'مقدمو الخدمة'}» لسه.<br/>بيانات تاني دور موجودة فوق في الأزرار (الرقم بين القوسين) — اضغط عليه لعرضها.</div>`;
      return;
    }
    el.innerHTML = `
      <div class="path-summary">
        <span>${ICONS.users} ${esc(role.users ?? 0)} مستخدم متتبَّع</span>
        <span>${ICONS.clipboard} ${esc(role.events ?? 0)} زيارة شاشة</span>
      </div>
      <h3 class="muted">الشاشات (زيارات + متوسط الوقت)</h3>
      ${screens.length ? `<div class="table-wrap"><table>
        <thead><tr><th>الشاشة</th><th>زيارات</th><th>متوسط</th><th>إجمالي</th></tr></thead>
        <tbody>${screens
          .map(
            (s) => `<tr>
              <td>${esc(pathLabel(String(s.screen)))}</td>
              <td>${esc(s.visits ?? 0)}</td>
              <td>${esc(fmtDur(Number(s.avg_sec ?? 0)))}</td>
              <td>${esc(fmtDur(Number(s.total_sec ?? 0)))}</td>
            </tr>`
          )
          .join('')}</tbody></table></div>`
        : '<div class="muted">لا زيارات</div>'}
      <h3 class="muted">أشهر الانتقالات</h3>
      ${paths.length
        ? `<div class="path-pills">${paths
            .slice(0, 15)
            .map(
              (p) =>
                `<div class="path-pill"><span>${esc(pathLabel(String(p.from)))} ← ${esc(pathLabel(String(p.to)))}</span><b>${esc(p.count ?? 0)}×</b><span class="muted small">متوسط ${esc(fmtDur(Number(p.avg_sec ?? 0)))}</span></div>`
            )
            .join('')}</div>`
        : '<div class="muted">لا انتقالات</div>'}`;
  } catch (e: any) {
    el.innerHTML = `<div class="muted">${esc(e?.message ?? 'خطأ')}</div>`;
  }
}

async function loadAnalytics(v: HTMLElement) {
  const PH = '<span class="muted">جارٍ التحميل…</span>';
  const charts: Record<string, HTMLElement | null> = {
    users: v.querySelector('#a-chart-users'),
    orders: v.querySelector('#a-chart-orders'),
    completed: v.querySelector('#a-chart-completed'),
    notifs: v.querySelector('#a-chart-notifs'),
    ret: v.querySelector('#a-ret'),
    funnel: v.querySelector('#a-funnel'),
  };
  void loadPagePaths(v); // مسارات المستخدمين — مستقلة عن المخططات الزمنية
  Object.values(charts).forEach((c) => c && (c.innerHTML = PH));
  try {
    const a: any = await rpcSilent('admin_dashboard_analytics');
    const series: any[] = a.series ?? [];
    const labels = series.map((s) => {
      const dt = new Date(s.day + 'T00:00:00Z');
      return `${dt.getUTCDate()}/${dt.getUTCMonth() + 1}`;
    });
    const n = Math.min(series.length, analyticsState.days);
    const sl = series.slice(-n);
    const ll = labels.slice(-n);

    if (charts.users)
      charts.users.innerHTML = svgBars(
        sl.map((s) => Number(s.users_created ?? 0)), ll, '#4f8cff');
    if (charts.orders)
      charts.orders.innerHTML = svgBars(
        sl.map((s) => Number(s.orders_created ?? 0)), ll, '#ff8a4f');
    if (charts.completed)
      charts.completed.innerHTML = svgBars(
        sl.map((s) => Number(s.orders_completed ?? 0)), ll, '#2fbf8f');
    if (charts.notifs)
      charts.notifs.innerHTML = svgBars(
        sl.map((s) => Number(s.notifications_sent ?? 0)), ll, '#a06bff');

    const ret = a.retention ?? {};
    if (charts.ret) {
      const cards = [
        { v: ret.last_1d ?? 0, k: 'دخلت آخر 24 ساعة', i: ICONS.pin, cls: 'ac-green' },
        { v: ret.last_7d ?? 0, k: 'دخلت آخر 7 أيام', i: ICONS.users, cls: 'ac-teal' },
        { v: ret.last_30d ?? 0, k: 'دخلت آخر 30 يوم', i: ICONS.users, cls: 'ac-blue' },
        { v: ret.online_providers ?? 0, k: 'متصلون الآن (مقدمو)', i: ICONS.wrench, cls: 'ac-orange' },
        { v: ret.banned ?? 0, k: 'محظورون حاليًا', i: ICONS.shield, cls: 'ac-red' },
      ];
      charts.ret.innerHTML = cards
        .map(
          (x) =>
            `<div class="card ${x.cls}"><div class="card-icon">${x.i}</div><div><div class="v">${esc(x.v ?? 0)}</div><div class="k">${esc(x.k)}</div></div></div>`
        )
        .join('');
    }

    const f = a.funnel ?? {};
    const total = Number(f.registered ?? 0);
    if (charts.funnel) {
      charts.funnel.innerHTML = total === 0
        ? '<div class="muted">لا مستخدمين</div>'
        : [
            funnelRow('سجّلوا حسابًا', f.registered ?? 0, total, '#4f8cff'),
            funnelRow('عندهم رقم هاتف مؤكد', f.phone_verified ?? 0, total, '#2fbf8f'),
            funnelRow('دخلوا آخر 7 أيام', f.active_last7d ?? 0, total, '#a06bff'),
            funnelRow('طلبوا خدمة قبلًا', f.made_order ?? 0, total, '#ff8a4f'),
            funnelRow('طلب واحد اكتمل لهم', f.completed_order ?? 0, total, '#2fbf8f'),
            funnelRow('قيموا خدمةً سابقة', f.rated ?? 0, total, '#ffd166'),
          ].join('');
    }
  } catch (e: any) {
    Object.values(charts).forEach(
      (c) => c && (c.innerHTML = `<div class="muted">${esc(e?.message ?? 'خطأ')}</div>`)
    );
  }
}

// ---------------------------------------------------------------------------
// View: users (filters + table + pager). Row click opens the drawer.
// ---------------------------------------------------------------------------
function renderUsers(v: HTMLElement) {
  v.innerHTML = `
    <h1 class="view-title">${ICONS.users} المستخدمون</h1>
    <div class="panel">
      <div class="toolbar">
        <div class="searchbox">${ICONS.search}<input type="text" id="search" value="${esc(listState.search)}" placeholder="بحث بالإسم / الموبايل / الإيميل / الرقم القومي…" /></div>
        <select id="role">
          <option value="" ${listState.role === '' ? 'selected' : ''}>كل الأنواع</option>
          <option value="car_owner" ${listState.role === 'car_owner' ? 'selected' : ''}>مالك سيارة</option>
          <option value="provider" ${listState.role === 'provider' ? 'selected' : ''}>مقدم خدمة</option>
          <option value="verified" ${listState.role === 'verified' ? 'selected' : ''}>الحسابات الموثقة</option>
        </select>
        <button id="apply">بحث</button>
      </div>
      <div class="table-wrap"><table>
        <thead><tr>
          <th>الإسم</th><th>الموبايل</th><th>النوع</th><th>الورشة / الحالة</th>
          <th>هاتف مؤكد</th><th>رقم قومي</th><th>طلبات</th><th>الانضمام</th>
        </tr></thead>
        <tbody id="rows"><tr><td class="muted">جارٍ التحميل…</td></tr></tbody>
      </table></div>
      <div class="pager">
        <button class="secondary" id="prev">${ICONS.chevronL}</button>
        <span class="info" id="pageinfo"></span>
        <button class="secondary" id="next">${ICONS.chevronR}</button>
      </div>
    </div>`;

  (v.querySelector('#apply') as HTMLButtonElement).onclick = () => {
    listState.search = (v.querySelector('#search') as HTMLInputElement).value.trim();
    listState.role = (v.querySelector('#role') as HTMLSelectElement).value;
    listState.page = 1;
    loadUsers(v);
  };
  (v.querySelector('#search') as HTMLInputElement).onkeydown = (ev) => {
    if ((ev as KeyboardEvent).key === 'Enter')
      (v.querySelector('#apply') as HTMLButtonElement).click();
  };
  (v.querySelector('#prev') as HTMLButtonElement).onclick = () => {
    if (listState.page > 1) {
      listState.page--;
      loadUsers(v);
    }
  };
  (v.querySelector('#next') as HTMLButtonElement).onclick = () => {
    if (listState.page < listState.totalPages) {
      listState.page++;
      loadUsers(v);
    }
  };

  loadUsers(v);
}

function userRowHtml(u: any): string {
  const total = (u.orders_as_owner ?? 0) + (u.orders_as_provider ?? 0);
  const roleBadge = u.role === 'provider'
    ? '<span class="badge provider">مقدم خدمة</span>'
    : '<span class="badge owner">مالك سيارة</span>';
  const stateBadge = u.is_online
    ? '<span class="badge online">متصل</span>'
    : '<span class="badge offline">غير متصل</span>';
  const verified = u.phone_verified
    ? '<span class="badge online">مؤكد</span>'
    : '<span class="badge offline">غير مؤكد</span>';
  const nid = u.national_id
    ? `<span dir="ltr">${esc(u.national_id)}</span>`
    : '<span class="muted">—</span>';
  return `<tr data-uid="${esc(u.user_id)}">
    <td>${esc(u.full_name ?? '—')}${isVerifiedUser(u) ? verifiedMark : ''}${u.banned ? ' <span class="badge st-rejected">محظور</span>' : ''}</td>
    <td dir="ltr">${esc(u.phone_number ?? '—')}</td>
    <td>${roleBadge}</td>
    <td>${u.role === 'provider' ? esc(u.workshop_name ?? '—') + ' ' + stateBadge : ''}</td>
    <td>${verified}</td>
    <td>${nid}</td>
    <td class="small">${total} <span class="muted">(${esc(u.orders_as_owner ?? 0)} م / ${esc(u.orders_as_provider ?? 0)} خ)</span></td>
    <td class="small muted">${fmt(u.created_at)}</td>
  </tr>`;
}

async function loadUsers(v: HTMLElement) {
  const rows = v.querySelector('#rows') as HTMLElement;
  rows.innerHTML = '<tr><td class="muted">جارٍ التحميل…</td></tr>';
  try {
    let data: any[];
    if (listState.role === 'verified') {
      // الفلترة على العميل: نجمع كل مزوّدي الخدمة ثم نُبقي من مرّ على حسابه يومان.
      // مزوّدو ما قبل الإطلاق بالعشرات، فصفحات بحجم 200 تكفي بنداء أو اثنين.
      const all: any[] = [];
      for (let page = 1; page <= 25; page++) {
        const chunk: any[] = await rpcSilent('admin_list_users', {
          p_page: page,
          p_page_size: 200,
          p_search: listState.search || null,
          p_role: 'provider',
        });
        all.push(...chunk);
        if (chunk.length < 200) break;
      }
      const verified = all.filter(isVerifiedUser);
      listState.total = verified.length;
      listState.totalPages = Math.max(1, Math.ceil(verified.length / listState.pageSize));
      if (listState.page > listState.totalPages) listState.page = listState.totalPages;
      const start = (listState.page - 1) * listState.pageSize;
      data = verified.slice(start, start + listState.pageSize);
    } else {
      data = await rpcSilent('admin_list_users', {
        p_page: listState.page,
        p_page_size: listState.pageSize,
        p_search: listState.search || null,
        p_role: listState.role || null,
      });
      listState.total = Number(data[0]?.total_count ?? 0);
      listState.totalPages = Math.max(1, Math.ceil(listState.total / listState.pageSize));
    }

    if (!data.length) {
      rows.innerHTML = '<tr><td class="muted">لا نتائج</td></tr>';
    } else {
      rows.innerHTML = data.map(userRowHtml).join('');
      rows.querySelectorAll('tr[data-uid]').forEach((tr) => {
        (tr as HTMLElement).onclick = () => openDrawer((tr as HTMLElement).dataset.uid!);
      });
    }
    (v.querySelector('#pageinfo') as HTMLElement).textContent =
      `صفحة ${listState.page} من ${listState.totalPages} — إجمالي ${listState.total}`;
  } catch (e: any) {
    rows.innerHTML = `<tr><td class="muted">${esc(e?.message ?? 'خطأ')}</td></tr>`;
  }
}

// ---------------------------------------------------------------------------
// View: activity — per-user behaviour in a time window (7 / 30 / 90 days).
// The score is a sorting signal, not a verdict: the "يحتاج مراجعة" badge only
// asks the admin to look; banning stays a deliberate, logged action.
// ---------------------------------------------------------------------------
const activityState = {
  page: 1,
  pageSize: 25,
  total: 0,
  totalPages: 1,
  days: 7,
  role: '',
  search: '',
  sort: 'activity',
};

const num = (v: any) => Number(v ?? 0);
const mins = (v: any) => `${Math.round(num(v))} د`;

function activityWindow(days: number) {
  const to = new Date();
  const from = new Date(to.getTime() - days * 86_400_000);
  return { from: from.toISOString(), to: to.toISOString() };
}

const activityNeedsLook = (u: any) => {
  const orders = num(u.orders_owner) + num(u.orders_provider);
  const cancelled = num(u.cancelled);
  return (
    num(u.reports_against) > 0 ||
    num(u.warnings_count) > 0 ||
    (orders >= 3 && cancelled / orders >= 0.5) ||
    num(u.sms_count) >= 10
  );
};

function activityDetailHtml(a: any): string {
  const e = a.engagement ?? {};
  const oo = a.orders_as_owner ?? {};
  const op = a.orders_as_provider ?? {};
  const rev = a.price_revisions ?? {};
  const sos = a.sos ?? {};
  const rat = a.ratings ?? {};
  const rep = a.reports ?? {};
  const warn = a.warnings ?? {};
  const tix = a.tickets ?? {};
  const sms = a.sms ?? {};
  const ev = a.events ?? {};

  const screens =
    (e.top_screens ?? [])
      .map(
        (s: any) =>
          `<span class="status-chip"><span>${esc(s.screen)}</span><b>${num(s.views)}</b></span>`
      )
      .join('') || '<span class="muted">لا استخدام مسجل</span>';

  const recent = (items: any[], render: (x: any) => string) =>
    items.length ? items.map(render).join('') : '<div class="muted">لا يوجد</div>';

  return `
    <div class="muted small">النافذة: ${fmt(a.from)} — ${fmt(a.to)}</div>
    <h3>${ICONS.chart} استخدام التطبيق</h3>
    <dl class="kv">
      <dt>وقت التطبيق</dt><dd>${mins(e.minutes)}</dd>
      <dt>أيام النشاط</dt><dd>${num(e.active_days)}</dd>
      <dt>مشاهدات الشاشات</dt><dd>${num(e.views)}</dd>
      <dt>آخر ظهور</dt><dd>${fmt(e.last_seen)}</dd>
    </dl>
    <div class="summary-row">${screens}</div>

    <h3>${ICONS.clipboard} الطلبات</h3>
    <dl class="kv">
      <dt>كمالك</dt><dd>${num(oo.total)} — مكتملة ${num(oo.completed)} · ملغاة ${num(oo.cancelled)} · SOS ${num(oo.sos)}</dd>
      <dt>كمقدم</dt><dd>${num(op.total)} — مكتملة ${num(op.completed)} · ملغاة ${num(op.cancelled)} · رفض ${num(op.rejected_by_provider)}</dd>
      <dt>تغييرات السعر</dt><dd>كمقدم: ${num(rev.as_provider?.total)} (موافق ${num(rev.as_provider?.approved)} · مرفوض ${num(rev.as_provider?.rejected)}) · على طلباته: ${num(rev.on_own_orders)}</dd>
      <dt>SOS</dt><dd>كمالك: ${num(sos.as_owner)} · عروض وصلته: ${num(sos.offered_as_provider)} · قبل: ${num(sos.accepted_as_provider)}</dd>
      <dt>التقييمات</dt><dd>أرسلها ${num(rat.given?.count)} (متوسط ${esc(rat.given?.avg ?? '—')}) · استلمها ${num(rat.received?.count)} (متوسط ${esc(rat.received?.avg ?? '—')})</dd>
    </dl>

    <h3>${ICONS.flag} البلاغات والتحذيرات</h3>
    <dl class="kv">
      <dt>بلاغات قدّمها</dt><dd>${num(rep.filed?.total)} (مفتوحة ${num(rep.filed?.open)})</dd>
      <dt>بلاغات ضده</dt><dd>${num(rep.against?.total)} — مؤكدة ${num(rep.against?.confirmed)}</dd>
      <dt>تحذيرات</dt><dd>${num(warn.total)}</dd>
    </dl>
    ${recent(
      rep.recent_against ?? [],
      (r: any) =>
        `<div class="list-item"><span class="badge st-rejected">${esc(REPORT_CATEGORY[r.category] ?? r.category ?? '—')}</span>
          <span class="small">ضده · ${esc(r.status)}</span>
          <span class="muted small">· ${fmt(r.created_at)}${r.reporter_name ? ' · من ' + esc(r.reporter_name) : ''}</span></div>`
    )}
    ${recent(
      warn.recent ?? [],
      (w: any) =>
        `<div class="list-item warn-item"><span class="small">${esc(w.message ?? 'تحذير')}</span>
          <span class="muted small">· ${fmt(w.created_at)}</span></div>`
    )}

    <h3>${ICONS.headset} الدعم وSMS</h3>
    <dl class="kv">
      <dt>تذاكر</dt><dd>${num(tix.total)} (مفتوحة ${num(tix.open)})</dd>
      <dt>SMS</dt><dd>إجمالي ${num(sms.total)} — مرسل ${num(sms.sent)} · فشل ${num(sms.failed)} · مرفوض ${num(sms.rejected)}</dd>
      <dt>آخر SMS</dt><dd>${fmt(sms.last_at)}</dd>
    </dl>
    ${recent(
      tix.recent ?? [],
      (t: any) =>
        `<div class="list-item"><span class="badge">${esc(t.kind ?? '')}</span>
          <span class="small">${esc(t.subject ?? t.category ?? '—')}</span>
          <span class="muted small">· ${esc(t.status)} · ${fmt(t.created_at)}</span></div>`
    )}

    <h3>${ICONS.bell} أحداث الطلبات</h3>
    ${recent(
      ev.recent ?? [],
      (x: any) =>
        `<div class="list-item"><span class="badge">${esc(x.event ?? '—')}</span>${
          x.order_id
            ? ` <code dir="ltr" class="tiny">${esc(String(x.order_id).slice(0, 8))}…</code>`
            : ''
        } <span class="muted small">· ${fmt(x.created_at)}</span></div>`
    )}
  `;
}

function renderActivity(v: HTMLElement) {
  v.innerHTML = `
    <h1 class="view-title">${ICONS.chart} نشاط المستخدمين</h1>
    <div class="panel">
      <div class="toolbar">
        <div class="searchbox">${ICONS.search}<input type="text" id="a-search" value="${esc(activityState.search)}" placeholder="بحث بالإسم / الموبايل / الإيميل…" /></div>
        <select id="a-days">
          ${[7, 30, 90].map((d) => `<option value="${d}" ${activityState.days === d ? 'selected' : ''}>آخر ${d} يوم</option>`).join('')}
        </select>
        <select id="a-role">
          <option value="" ${activityState.role === '' ? 'selected' : ''}>كل الأنواع</option>
          <option value="car_owner" ${activityState.role === 'car_owner' ? 'selected' : ''}>مالك سيارة</option>
          <option value="provider" ${activityState.role === 'provider' ? 'selected' : ''}>مقدم خدمة</option>
        </select>
        <select id="a-sort">
          <option value="activity" ${activityState.sort === 'activity' ? 'selected' : ''}>الأكثر نشاطًا</option>
          <option value="recent" ${activityState.sort === 'recent' ? 'selected' : ''}>آخر نشاط</option>
          <option value="risk" ${activityState.sort === 'risk' ? 'selected' : ''}>الأعلى للمراجعة</option>
        </select>
        <button id="a-apply">تحديث</button>
      </div>
      <div class="table-wrap"><table>
        <thead><tr>
          <th>المستخدم</th><th>آخر نشاط</th><th>وقت التطبيق</th><th>طلبات (م / خ)</th>
          <th>مكتملة</th><th>ملغاة</th><th>بلاغات ضده</th><th>تحذيرات</th><th>تذاكر</th><th>SMS</th>
        </tr></thead>
        <tbody id="a-rows"><tr><td class="muted">جارٍ التحميل…</td></tr></tbody>
      </table></div>
      <div class="pager">
        <button class="secondary" id="a-prev">${ICONS.chevronL}</button>
        <span class="info" id="a-pageinfo"></span>
        <button class="secondary" id="a-next">${ICONS.chevronR}</button>
      </div>
    </div>`;

  const apply = () => {
    activityState.search = (v.querySelector('#a-search') as HTMLInputElement).value.trim();
    activityState.days = Number((v.querySelector('#a-days') as HTMLSelectElement).value);
    activityState.role = (v.querySelector('#a-role') as HTMLSelectElement).value;
    activityState.sort = (v.querySelector('#a-sort') as HTMLSelectElement).value;
    activityState.page = 1;
    loadActivity(v);
  };
  (v.querySelector('#a-apply') as HTMLButtonElement).onclick = apply;
  (v.querySelector('#a-search') as HTMLInputElement).onkeydown = (ev) => {
    if ((ev as KeyboardEvent).key === 'Enter') apply();
  };
  (v.querySelector('#a-prev') as HTMLButtonElement).onclick = () => {
    if (activityState.page > 1) {
      activityState.page--;
      loadActivity(v);
    }
  };
  (v.querySelector('#a-next') as HTMLButtonElement).onclick = () => {
    if (activityState.page < activityState.totalPages) {
      activityState.page++;
      loadActivity(v);
    }
  };

  loadActivity(v);
}

async function loadActivity(v: HTMLElement) {
  const rows = v.querySelector('#a-rows') as HTMLElement;
  rows.innerHTML = '<tr><td class="muted">جارٍ التحميل…</td></tr>';
  const win = activityWindow(activityState.days);
  try {
    const data: any[] = await rpcSilent('admin_activity_overview', {
      p_from: win.from,
      p_to: win.to,
      p_page: activityState.page,
      p_page_size: activityState.pageSize,
      p_role: activityState.role || null,
      p_search: activityState.search || null,
      p_sort: activityState.sort,
    });
    activityState.total = num(data[0]?.total_count);
    activityState.totalPages = Math.max(1, Math.ceil(activityState.total / activityState.pageSize));

    if (!data.length) {
      rows.innerHTML = '<tr><td class="muted">لا نتائج</td></tr>';
    } else {
      rows.innerHTML = data
        .map((u) => {
          const roleBadge =
            u.role === 'provider'
              ? '<span class="badge provider">مقدم خدمة</span>'
              : '<span class="badge owner">مالك سيارة</span>';
          const look = activityNeedsLook(u)
            ? ' <span class="badge st-rejected">يحتاج مراجعة</span>'
            : '';
          return `<tr data-uid="${esc(u.user_id)}" style="cursor:pointer">
            <td>${esc(u.full_name ?? '—')}${u.banned ? ' <span class="badge st-rejected">محظور</span>' : ''}${look}
              <div class="small muted">${roleBadge} ${esc(u.workshop_name ?? '')}</div></td>
            <td class="small muted">${fmt(u.last_activity_at)}</td>
            <td class="small">${mins(u.minutes)} <span class="muted">/ ${num(u.active_days)} يوم</span></td>
            <td class="small">${num(u.orders_owner)} / ${num(u.orders_provider)}</td>
            <td class="small">${num(u.completed)}</td>
            <td class="small">${num(u.cancelled)}</td>
            <td class="small">${num(u.reports_against)}</td>
            <td class="small">${num(u.warnings_count)}</td>
            <td class="small">${num(u.tickets_count)}</td>
            <td class="small">${num(u.sms_count)}</td>
          </tr>`;
        })
        .join('');
      rows.querySelectorAll('tr[data-uid]').forEach((tr) => {
        (tr as HTMLElement).onclick = () => openDrawer((tr as HTMLElement).dataset.uid!);
      });
    }
    (v.querySelector('#a-pageinfo') as HTMLElement).textContent =
      `صفحة ${activityState.page} من ${activityState.totalPages} — إجمالي ${activityState.total}`;
  } catch (e: any) {
    rows.innerHTML = `<tr><td class="muted">${esc(e?.message ?? 'خطأ')}</td></tr>`;
  }
}

// ---------------------------------------------------------------------------
// Drawer: user detail overlay with tabs.
// ---------------------------------------------------------------------------
const NOTIF_LABELS: Record<string, string> = {
  new_order: 'طلب جديد وصل',
  order_confirmed: 'تأكيد طلب',
  broadcast: 'طلب عام (broadcast)',
  shift_started: 'بداية شيفت',
  shift_ended: 'نهاية شيفت',
};

const notifRow = (n: any) => `
  <div class="list-item">
    <span class="badge ${n.is_read ? '' : 'unread'}">${esc(NOTIF_LABELS[n.type] ?? n.type)}</span>
    ${n.order_id ? `<code dir="ltr" class="tiny">${esc(n.order_id.slice(0, 8))}…</code>` : ''}
    · ${fmt(n.created_at)}
  </div>`;

const orderRow = (o: any) => {
  const st = ORDER_STATUS[o.status] ?? { label: o.status, cls: '' };
  return `<div class="list-item">
    <span class="badge ${st.cls}">${esc(st.label)}</span>
    ${esc(o.service_type ?? '—')}
    · ${o.offered_price != null ? esc(o.offered_price) + ' جنيه' : '<span class="muted">بدون سعر</span>'}
    <span class="muted small">· ${fmt(o.created_at)}</span>
  </div>`;
};

async function openDrawer(uid: string) {
  const overlay = document.getElementById('drawer-overlay') as HTMLElement;
  const drawer = document.getElementById('drawer') as HTMLElement;
  overlay.classList.remove('hidden');
  document.body.style.overflow = 'hidden';
  drawer.innerHTML = '<div class="drawer-loading">جارٍ التحميل…</div>';
  overlay.onclick = (ev) => {
    if (ev.target === overlay) closeDrawer();
  };

  try {
    const [d, notif, risk, warnings, activity] = await Promise.all([
      rpcSilent('admin_get_user', { p_user_id: uid }),
      rpcSilent('admin_notification_activity', { p_user_id: uid }).catch(() => null),
      rpcSilent('admin_user_risk_profile', { p_user_id: uid }).catch(() => null),
      rpcSilent('admin_list_user_warnings', { p_user_id: uid }).catch(() => null),
      rpcSilent('admin_user_activity', { p_user_id: uid }).catch(() => null),
    ]);
    renderDrawer(drawer, d, notif, uid, risk, warnings, activity);
  } catch (e: any) {
    drawer.innerHTML = `<div class="drawer-loading"><div class="msg err show">${esc(e?.message ?? 'خطأ')}</div></div>`;
  }
}

function closeDrawer() {
  const overlay = document.getElementById('drawer-overlay') as HTMLElement;
  if (!overlay) return;
  overlay.classList.add('hidden');
  (document.getElementById('drawer') as HTMLElement).innerHTML = '';
  document.body.style.overflow = '';
}

function renderDrawer(
  drawer: HTMLElement,
  d: any,
  notif: any,
  uid: string,
  risk: any = null,
  warnings: any = null,
  activity: any = null,
) {
  const p = d.profile ?? {};
  const a = d.auth ?? {};
  const prov = d.provider ?? null;
  const isBannedNow = a.banned_until && new Date(a.banned_until) > new Date();

  const tabs: { id: string; label: string; icon: string; html: string }[] = [];

  tabs.push({
    id: 'basics',
    label: 'بيانات',
    icon: ICONS.users,
    html: `
      <dl class="kv">
        <dt>الإسم</dt><dd>${esc(p.full_name ?? '—')}</dd>
        <dt>الموبايل</dt><dd dir="ltr">${esc(p.phone_number ?? '—')}</dd>
        <dt>الإيميل</dt><dd dir="ltr">${esc(p.email ?? a.email ?? '—')}</dd>
        <dt>النوع</dt><dd>${esc(ROLE_LABEL[p.role] ?? p.role ?? '—')}</dd>
        <dt>الرقم القومي</dt><dd dir="ltr">${esc(p.national_id ?? '—')}</dd>
        <dt>هاتف مؤكد</dt><dd>${p.phone_verified_at ? 'نعم (' + fmt(p.phone_verified_at) + ')' : 'لا'}</dd>
        <dt>تاريخ الانضمام</dt><dd>${fmt(p.created_at)}</dd>
        <dt>آخر دخول</dt><dd>${fmt(a.last_sign_in_at)}</dd>
        <dt>اللغة</dt><dd>${esc(p.language ?? '—')}</dd>
        <dt>الحساب أُنشئ</dt><dd>${fmt(a.created_at)}</dd>
      </dl>
      <h3>${ICONS.shield} إجراءات الأدمن</h3>
      <div class="actions-row">
        ${
          isBannedNow
            ? `<span class="badge st-rejected">الحساب محظور (${fmt(a.banned_until)})</span>
               <button class="secondary" data-action="unban">رفع الحظر</button>`
            : `<select id="ban-duration">
                 <option value="">دائم</option>
                 <option value="1">يوم واحد</option>
                 <option value="3">3 أيام</option>
                 <option value="7">أسبوع</option>
                 <option value="14">أسبوعين</option>
                 <option value="30">شهر (30 يوم)</option>
               </select>
               <button class="danger" data-action="ban">حظر الحساب</button>
               <span class="muted small">يمنع الدخول وكل الصلاحيات حتى رفع الحظر أو انتهاء المدة، والسبب يُسجل بالاسم.</span>`
        }
      </div>`,
  });

  tabs.push({
    id: 'activity',
    label: 'النشاط',
    icon: ICONS.chart,
    html: activity ? activityDetailHtml(activity) : '<div class="muted">غير متاح</div>',
  });

  tabs.push({
    id: 'provider',
    label: 'سيارات ومقدم',
    icon: ICONS.car,
    html: `
      <h3>${ICONS.car} سيارات</h3>
      ${(d.cars ?? [])
        .map(
          (c: any) =>
            `<div class="list-item">${esc(c.make)} ${esc(c.model)} ${c.year ?? ''} · لوحة: ${esc(c.plate_number ?? '—')} · لون: ${esc(c.color ?? '—')}</div>`
        )
        .join('') || '<div class="muted">لا سيارات</div>'}
      <h3>${ICONS.wrench} بيانات مقدم الخدمة</h3>
      ${
        prov
          ? `<div class="list-item">الورشة: ${esc(prov.workshop_name)} · ${esc(prov.address ?? '')}</div>
             <div class="list-item">${ICONS.pin} الموقع: ${esc(prov.latitude)}, ${esc(prov.longitude)} · تحديث: ${fmt(prov.location_updated_at)}</div>
             <div class="list-item">${prov.is_online ? '<span class="badge online">متصل</span>' : '<span class="badge offline">غير متصل</span>'} · نطاق الخدمة: ${esc(prov.support_scope)} · مركبة: ${prov.has_vehicle ? 'يوجد' : 'لا يوجد'}</div>`
          : '<div class="muted">—</div>'
      }
      <h3>${ICONS.clipboard} تخصصات</h3>
      <div>${(d.specializations ?? []).map((s: any) => esc(s.name_ar ?? s.id)).join('، ') || '<span class="muted">—</span>'}</div>`,
  });

  tabs.push({
    id: 'risk',
    label: 'نشاط وتحذيرات',
    icon: ICONS.flag,
    html: `
      <h3>${ICONS.users} ملخص النشاط</h3>
      ${risk ? activityHtml(risk) : '<div class="muted">غير متاح</div>'}

      <h3>${ICONS.shield} سجل التحذيرات</h3>
      ${
        (Array.isArray(warnings) ? warnings : [])
          .map(
            (w: any) =>
              `<div class="list-item"><span class="badge st-rejected">${esc(REPORT_CATEGORY[w.category] ?? w.category ?? '—')}</span>
                <span class="small">${esc(w.message ?? '—')}</span>
                <span class="muted small">· ${fmt(w.created_at)}${
                  w.order_id ? ' · طلب <code dir="ltr" class="tiny">' + esc(String(w.order_id).slice(0, 8)) + '…</code>' : ''
                }</span></div>`
          )
          .join('') || '<div class="muted">لا تحذيرات مسجلة</div>'
      }

      <h3>${ICONS.shield} إرسال تحذير مباشر</h3>
      <div class="actions-row">
        <select id="warn-category">
          ${Object.entries(REPORT_CATEGORY)
            .map(([k, l]) => `<option value="${k}">${esc(l)}</option>`)
            .join('')}
        </select>
        <input type="text" id="warn-note" placeholder="نص التحذير (اختياري — الافتراضي جاهز)" />
        <button class="danger" data-action="warn">إرسال التحذير</button>
      </div>
      <span class="muted small">التحذير يوصل للحساب فورًا (push + داخل التطبيق) ويسجّل على حسابه. لا يمنع الدخول — استخدم الحظر لو المطلوب إيقاف الحساب.</span>`,
  });

  tabs.push({
    id: 'orders',
    label: 'طلبات',
    icon: ICONS.clipboard,
    html: `
      <h3>طلبات كمالك (آخر 20)</h3>
      ${(d.orders_as_owner ?? []).map(orderRow).join('') || '<div class="muted">لا طلبات</div>'}
      <h3>طلبات كمقدم خدمة (آخر 20)</h3>
      ${(d.orders_as_provider ?? []).map(orderRow).join('') || '<div class="muted">لا طلبات</div>'}`,
  });

  tabs.push({
    id: 'notifs',
    label: 'إشعارات',
    icon: ICONS.bell,
    html: notif
      ? `
      <div class="summary-row">
        ${Object.entries(notif.summary ?? {})
          .map(([k, v]) => `<div class="status-chip"><span>${esc(NOTIF_LABELS[k] ?? k)}</span><b>${esc(v ?? 0)}</b></div>`)
          .join('') || '<span class="muted">لا إشعارات إطلاقًا</span>'}
      </div>
      <h3>آخر 30 إشعار</h3>
      ${(notif.recent ?? []).map(notifRow).join('') || '<div class="muted">لا إشعارات</div>'}`
      : '<div class="muted">غير متاح</div>',
  });

  tabs.push({
    id: 'audit',
    label: 'تقييمات وسجل',
    icon: ICONS.shield,
    html: `
      <h3>${ICONS.star} تقييمات</h3>
      <div class="list-item">
        استلمها: <b>${esc(d.ratings_received?.avg ?? '—')}</b> من 5 —
        تُحسب في المتوسط: ${esc(d.ratings_received?.count ?? 0)} من ${esc(d.ratings_received?.total ?? 0)} ·
        مقيّمون مستقلون: ${esc(d.ratings_received?.distinct_raters ?? 0)}
        <br/>
        أرسلتها: <b>${esc(d.ratings_given?.avg ?? '—')}</b> من 5 (${esc(d.ratings_given?.count ?? 0)})
      </div>
      <h3>${ICONS.shield} عمليات الأدمن على المستخدم ده</h3>
      ${(d.audit_entries ?? [])
        .map(
          (a: any) =>
            `<div class="list-item"><span class="badge">${esc(a.action)}</span> ${fmt(a.created_at)} · ${esc(a.details ? JSON.stringify(a.details) : '')}</div>`
        )
        .join('') || '<div class="muted">لا عمليات مسجلة على المستخدم ده</div>'}`,
  });

  drawer.innerHTML = `
    <div class="drawer-head">
      <div>
        <h2>${esc(p.full_name ?? '—')}${isVerifiedUser(p) ? verifiedMark : ''}</h2>
        <div class="drawer-sub">
          ${p.role === 'provider' ? '<span class="badge provider">مقدم خدمة</span>' : '<span class="badge owner">مالك سيارة</span>'}
          <span dir="ltr" class="muted">${esc(p.phone_number ?? '')}</span>
        </div>
      </div>
      <button class="secondary icon-btn" id="drawer-close">${ICONS.x}</button>
    </div>
    <div class="drawer-tabs">
      ${tabs.map((t, i) => `<button class="drawer-tab ${i === 0 ? 'active' : ''}" data-tab="${t.id}">${t.icon}<span>${esc(t.label)}</span></button>`).join('')}
    </div>
    <div class="drawer-body" id="drawer-body"></div>`;

  const tabButtons = Array.from(drawer.querySelectorAll('.drawer-tab')) as HTMLButtonElement[];
  const body = drawer.querySelector('#drawer-body') as HTMLElement;
  const showTab = (id: string) => {
    tabButtons.forEach((b) => b.classList.toggle('active', b.dataset.tab === id));
    body.innerHTML = tabs.find((t) => t.id === id)!.html;
  };
  tabButtons.forEach((b) => (b.onclick = () => showTab(b.dataset.tab!)));
  showTab('basics');

  // ban / unban via delegated click (tab content is rebuilt on each switch)
  body.onclick = async (ev) => {
    const el = (ev.target as HTMLElement).closest('[data-action]') as HTMLElement | null;
    if (!el) return;
    const action = el.dataset.action;
    if (action === 'ban') {
      const reason = window.prompt('سبب حظر الحساب (5 حروف على الأقل، يُسجل بالاسم):');
      if (reason == null) return;
      if (reason.trim().length < 5) {
        return window.alert('السبب لازم 5 حروف على الأقل');
      }
      const durSel = drawer.querySelector('#ban-duration') as HTMLSelectElement | null;
      const daysNum = durSel && durSel.value ? Number(durSel.value) : null;
      const endsAt = daysNum
        ? new Date(Date.now() + daysNum * 24 * 60 * 60 * 1000).toISOString().slice(0, 10)
        : null;
      const msg =
        'تأكيد حظر الحساب؟\n\n' +
        (daysNum
          ? `• حظر مؤقت: ${daysNum} يوم (ينتهي تلقائيًا بتاريخ ${endsAt})\n`
          : '• حظر دائم (مش هيتفك لوحده)\n') +
        '• مش هيعرف يسجل دخول طالما الحظر شغال\n' +
        '• كل جلساته الحالية هتتقفل فورًا (تسجيل خروج إجباري)\n' +
        '• هيوصله إشعار (push + داخل التطبيق):\n'
        + '   „تم حظرك — سبب: ' + reason.trim() + '“';
      if (!window.confirm(msg)) return;
      try {
        await rpcSilent('admin_ban_user', {
          p_user_id: uid,
          p_reason: reason.trim(),
          p_ban_days: daysNum,
        });
        window.alert(
          daysNum
            ? `تم الحظر المؤقت (${daysNum} يوم — ينتهي ${endsAt}). الجلسات اتقفلت + الإشعار اتبعت + اتسجل.`
            : 'تم الحظر الدائم. الجلسات اتقفلت + الإشعار اتبعت + اتسجل في سجل الأدمن مع السبب.'
        );
        openDrawer(uid);
      } catch (e: any) {
        window.alert(e?.message ?? 'خطأ');
      }
    } else if (action === 'unban') {
      if (!window.confirm(
        'رفع الحظر عن الحساب؟\n\n' +
        '• هيعرف يسجل دخول عادي\n' +
        '• هيوصله إشعار „تم رفع الحظر — سجل دخول من جديد“'
      )) return;
      try {
        await rpcSilent('admin_unban_user', { p_user_id: uid });
        window.alert('تم رفع الحظر + الإشعار اتبعت + اتسجل في سجل الأدمن.');
        openDrawer(uid);
      } catch (e: any) {
        window.alert(e?.message ?? 'خطأ');
      }
    } else if (action === 'warn') {
      const catEl = drawer.querySelector('#warn-category') as HTMLSelectElement | null;
      const noteEl = drawer.querySelector('#warn-note') as HTMLInputElement | null;
      const category = catEl?.value || 'other';
      const note = noteEl?.value.trim() || null;
      const msg =
        'إرسال تحذير للحساب؟\n\n' +
        `• النوع: ${REPORT_CATEGORY[category] ?? category}\n` +
        (note ? `• النص: ${note}\n` : '• النص: افتراضي (ضرورة الالتزام بمعايير الاستخدام)\n') +
        '• يوصل إشعار (push + داخل التطبيق) ويسجّل على الحساب\n' +
        '• لا يمنع الدخول';
      if (!window.confirm(msg)) return;
      el.setAttribute('disabled', 'true');
      try {
        await rpcSilent('admin_warn_user', {
          p_user_id: uid,
          p_category: category,
          p_note: note,
        });
        window.alert('تم إرسال التحذير وتسجيله على الحساب.');
        openDrawer(uid);
      } catch (e: any) {
        window.alert(e?.message ?? 'خطأ');
        el.removeAttribute('disabled');
      }
    }
  };

  (drawer.querySelector('#drawer-close') as HTMLButtonElement).onclick = closeDrawer;
}

addEventListener('keydown', (ev) => {
  if (ev.key === 'Escape') closeDrawer();
});

// ---------------------------------------------------------------------------
// View: orders (5B board — filter by status / search / paginate, click → drawer).
// ---------------------------------------------------------------------------
const ordersState = { page: 1, pageSize: 25, status: '', search: '', total: 0, totalPages: 1 };
let currentOrdersRows: any[] = [];

function renderOrders(v: HTMLElement) {
  v.innerHTML = `
    <h1 class="view-title">${ICONS.clipboard} الطلبات</h1>
    <div class="panel">
      <div class="toolbar">
        <div class="searchbox">${ICONS.search}<input type="text" id="o-search" value="${esc(ordersState.search)}" placeholder="بحث بالإسم / الموبايل / الخدمة / العنوان…" /></div>
        <select id="o-status">
          <option value="" ${ordersState.status === '' ? 'selected' : ''}>كل الحالات</option>
          ${Object.entries(ORDER_STATUS)
            .map(([k, m]) => `<option value="${k}" ${ordersState.status === k ? 'selected' : ''}>${esc(m.label)}</option>`)
            .join('')}
        </select>
        <button id="o-apply">بحث</button>
      </div>
      <div class="table-wrap"><table>
        <thead><tr>
          <th>الخدمة</th><th>الحالة</th><th>المالك</th><th>مقدم الخدمة</th>
          <th>السعر</th><th>السيارة</th><th>العنوان</th><th>الأُنشئ</th>
        </tr></thead>
        <tbody id="o-rows"><tr><td class="muted">جارٍ التحميل…</td></tr></tbody>
      </table></div>
      <div class="pager">
        <button class="secondary" id="o-prev">${ICONS.chevronL}</button>
        <span class="info" id="o-pageinfo"></span>
        <button class="secondary" id="o-next">${ICONS.chevronR}</button>
      </div>
    </div>`;

  (v.querySelector('#o-apply') as HTMLButtonElement).onclick = () => {
    ordersState.search = (v.querySelector('#o-search') as HTMLInputElement).value.trim();
    ordersState.status = (v.querySelector('#o-status') as HTMLSelectElement).value;
    ordersState.page = 1;
    loadOrders(v);
  };
  (v.querySelector('#o-search') as HTMLInputElement).onkeydown = (ev) => {
    if ((ev as KeyboardEvent).key === 'Enter')
      (v.querySelector('#o-apply') as HTMLButtonElement).click();
  };
  (v.querySelector('#o-prev') as HTMLButtonElement).onclick = () => {
    if (ordersState.page > 1) {
      ordersState.page--;
      loadOrders(v);
    }
  };
  (v.querySelector('#o-next') as HTMLButtonElement).onclick = () => {
    if (ordersState.page < ordersState.totalPages) {
      ordersState.page++;
      loadOrders(v);
    }
  };

  loadOrders(v);
}

async function loadOrders(v: HTMLElement) {
  const rows = v.querySelector('#o-rows') as HTMLElement;
  rows.innerHTML = '<tr><td class="muted">جارٍ التحميل…</td></tr>';
  try {
    const data: any[] = await rpcSilent('admin_list_orders', {
      p_page: ordersState.page,
      p_page_size: ordersState.pageSize,
      p_status: ordersState.status || null,
      p_search: ordersState.search || null,
    });
    ordersState.total = Number(data[0]?.total_count ?? 0);
    ordersState.totalPages = Math.max(1, Math.ceil(ordersState.total / ordersState.pageSize));
    currentOrdersRows = data;

    if (!data.length) {
      rows.innerHTML = '<tr><td class="muted">لا نتائج</td></tr>';
    } else {
      rows.innerHTML = data
        .map((o, idx) => {
          const st = ORDER_STATUS[o.status] ?? { label: o.status, cls: '' };
          return `<tr data-oidx="${idx}">
            <td>${esc(o.service ?? '—')}</td>
            <td><span class="badge ${st.cls}">${esc(st.label)}</span></td>
            <td>${esc(o.owner_name ?? '—')}</td>
            <td>${esc(o.provider_name ?? '<span class="muted">لم يُعيَّن</span>')}</td>
            <td>${o.offered_price != null ? `<b>${esc(o.offered_price)}</b> ${esc(o.currency ?? '')}` : '<span class="muted">—</span>'}</td>
            <td class="small">${esc(o.car_title ?? '—')}</td>
            <td class="small muted">${esc(o.address_text ?? '—')}</td>
            <td class="small muted">${fmt(o.created_at)}</td>
          </tr>`;
        })
        .join('');
      rows.querySelectorAll('tr[data-oidx]').forEach((tr) => {
        (tr as HTMLElement).onclick = () =>
          openOrderDrawer(currentOrdersRows[Number((tr as HTMLElement).dataset.oidx)]);
      });
    }
    (v.querySelector('#o-pageinfo') as HTMLElement).textContent =
      `صفحة ${ordersState.page} من ${ordersState.totalPages} — إجمالي ${ordersState.total}`;
  } catch (e: any) {
    rows.innerHTML = `<tr><td class="muted">${esc(e?.message ?? 'خطأ')}</td></tr>`;
  }
}

function openOrderDrawer(o: any) {
  const overlay = document.getElementById('drawer-overlay') as HTMLElement;
  const drawer = document.getElementById('drawer') as HTMLElement;
  overlay.classList.remove('hidden');
  document.body.style.overflow = 'hidden';
  overlay.onclick = (ev) => {
    if (ev.target === overlay) closeDrawer();
  };

  const st = ORDER_STATUS[o.status] ?? { label: o.status, cls: '' };
  drawer.innerHTML = `
    <div class="drawer-head">
      <div>
        <h2>${esc(o.service ?? 'طلب')}</h2>
        <div class="drawer-sub">
          <span class="badge ${st.cls}">${esc(st.label)}</span>
          <code dir="ltr" class="tiny muted">${esc(String(o.id).slice(0, 8))}…</code>
        </div>
      </div>
      <button class="secondary icon-btn" id="drawer-close">${ICONS.x}</button>
    </div>
    <div class="drawer-tabs">
      <button class="drawer-tab active">${ICONS.clipboard}<span>تفاصيل الطلب</span></button>
    </div>
    <div class="drawer-body">
      <dl class="kv">
        <dt>السعر</dt><dd>${o.offered_price != null ? esc(o.offered_price) + ' ' + esc(o.currency ?? '') : '—'}</dd>
        <dt>المالك</dt><dd>${esc(o.owner_name ?? '—')}${o.owner_phone ? ' · <span dir="ltr">' + esc(o.owner_phone) + '</span>' : ''}</dd>
        <dt>مقدم الخدمة</dt><dd>${esc(o.provider_name ?? 'لم يُعيَّن')}</dd>
        <dt>السيارة</dt><dd>${esc(o.car_title ?? '—')}</dd>
        <dt>العنوان</dt><dd>${esc(o.address_text ?? '—')}</dd>
        <dt>مكانك معالجة متوقع (ETA)</dt><dd>${o.eta_minutes != null ? esc(o.eta_minutes) + ' دقيقة' : '—'}</dd>
        <dt>مشاركة رقم المستخدم</dt><dd>${o.share_phone ? 'مسموحة' : 'غير مسموحة'}</dd>
        <dt>مرفقات العميل / المقدم</dt><dd>${esc(o.attachments_count ?? 0)} / ${esc(o.provider_attachments_count ?? 0)}</dd>
        <dt>ملاحظات العميل</dt><dd>${esc(o.notes ?? '—')}</dd>
        <dt>ملاحظات المقدم</dt><dd>${esc(o.provider_notes ?? '—')}</dd>
        <dt>أُنشئ</dt><dd>${fmt(o.created_at)}</dd>
        <dt>آخر تحديث</dt><dd>${fmt(o.updated_at)}</dd>
      </dl>
    </div>`;

  (drawer.querySelector('#drawer-close') as HTMLButtonElement).onclick = closeDrawer;
}

// ---------------------------------------------------------------------------
// View: bans (history of ban/unban actions from admin audit log).
// ---------------------------------------------------------------------------
const bansState = { page: 1, pageSize: 25, total: 0, totalPages: 1 };
let currentBanRows: any[] = [];

// ---------------------------------------------------------------------------
// View: order reports — الشكاوى المرتبطة بطلب، بمراجعة أدمن إلزامية.
// البلاغ لا يوصل للطرف الآخر نهائيًا؛ الأدمن هو اللي بيأكده فيتحول لتحذير
// (مع حظر اختياري)، أو يتجاهله فيفضل سرّي.
// ---------------------------------------------------------------------------
const REPORT_CATEGORY: Record<string, string> = {
  no_show: 'عدم الحضور في الميعاد',
  price_mismatch: 'السعر مختلف عن المتفق عليه',
  wrong_service: 'خدمة مختلفة عن المطلوب',
  rude: 'تعامل غير لائق',
  safety: 'خطر على السلامة',
  fraud: 'نصب أو احتيال',
  other: 'مشكلة أخرى',
};

const REPORT_STATUS: Record<string, { label: string; cls: string }> = {
  open: { label: 'قيد المراجعة', cls: 'st-pending' },
  confirmed: { label: 'مؤكدة — تحذير', cls: 'st-rejected' },
  dismissed: { label: 'متجاهلة', cls: 'st-cancelled' },
};

// سياق البلاغ: شكوى عند الإغلاق (العميل اعترض لحظة التأكيد) أو شكوى تعليق
// إغلاق (المزوّد أتمّ والعميل ساكت أكثر من ساعة — منها زرار الإغلاق الإداري).
const REPORT_CONTEXT: Record<string, { label: string; cls: string }> = {
  at_closure: { label: 'شكوى عند الإغلاق', cls: 'st-pending' },
  closure_stall: { label: 'شكوى تعليق إغلاق', cls: 'st-rejected' },
};

const reportsState = { page: 1, pageSize: 25, status: 'open', search: '', total: 0, totalPages: 1 };
let currentReportRows: any[] = [];

/** نشاط مختصر لحساب — بيتعرض قبل أي قرار، للطرفين. */
function activityHtml(r: any): string {
  if (!r) return '<div class="muted">غير متاح</div>';
  return `
    <dl class="kv">
      <dt>النوع</dt><dd>${esc(ROLE_LABEL[r.role] ?? r.role ?? '—')} ${
        r.is_banned ? '<span class="badge st-rejected">محظور الآن</span>' : '<span class="muted small">غير محظور</span>'
      }</dd>
      <dt>الانضمام</dt><dd>${fmt(r.joined_at)}</dd>
      <dt>آخر دخول</dt><dd>${fmt(r.last_sign_in_at)}</dd>
      <dt>طلبات كمالك</dt><dd>${esc(r.orders_as_owner ?? 0)}</dd>
      <dt>طلبات كمقدم</dt><dd>${esc(r.orders_as_provider ?? 0)}</dd>
      <dt>مكتملة</dt><dd>${esc(r.orders_completed ?? 0)}</dd>
      <dt>ملغاة</dt><dd>${esc(r.orders_cancelled ?? 0)}</dd>
      <dt>إلغاء كمالك</dt><dd>${esc(r.owner_cancellations ?? 0)}</dd>
      <dt>رفض المالك له</dt><dd>${esc(r.rejected_by_owner ?? 0)}</dd>
      <dt>بلاغات قدّمها</dt><dd>${esc(r.reports_filed ?? 0)}</dd>
      <dt>بلاغات ضده</dt><dd>${esc(r.reports_against ?? 0)} — مؤكدة: <b>${esc(r.reports_confirmed ?? 0)}</b></dd>
      <dt>تحذيرات</dt><dd>${esc(r.warnings_count ?? 0)}${
        r.last_warning_at ? ' — آخرها ' + fmt(r.last_warning_at) : ''
      }</dd>
      <dt>التقييم</dt><dd>${
        r.ratings_count ? esc(r.ratings_avg) + ' / 5 (' + esc(r.ratings_count) + ')' : '—'
      }</dd>
    </dl>`;
}

function renderReports(v: HTMLElement) {
  v.innerHTML = `
    <h1 class="view-title">${ICONS.flag} الشكاوى المرتبطة بالطلبات</h1>
    <div class="panel">
      <div class="sub">البلاغ يوصل للإدارة فقط — الطرف الآخر لا يعرف بيه إلا إذا الإدارة أكدت الشكوى، وساعتها يوصل تحذير (مع حظر اختياري). قبل القرار بيظهر نشاط الطرفين كامل.</div>
      <div class="toolbar">
        <div class="searchbox">${ICONS.search}<input type="text" id="r-search" value="${esc(reportsState.search)}" placeholder="بحث باسم الطرف / نص الشكوى…" /></div>
        <select id="r-status">
          ${[{ k: 'open', l: 'قيد المراجعة' }, { k: 'confirmed', l: 'مؤكدة' }, { k: 'dismissed', l: 'متجاهلة' }, { k: '', l: 'الكل' }]
            .map((o) => `<option value="${o.k}" ${reportsState.status === o.k ? 'selected' : ''}>${o.l}</option>`)
            .join('')}
        </select>
        <button id="r-apply">بحث</button>
        <button class="secondary" id="r-refresh">${ICONS.refresh} تحديث</button>
      </div>
      <div class="table-wrap"><table>
        <thead><tr>
          <th>الحالة</th><th>النوع</th><th>المُبلِّغ</th><th>المُبلَّغ عنه</th>
          <th>الطلب</th><th>الوقت</th>
        </tr></thead>
        <tbody id="r-rows"><tr><td class="muted">جارٍ التحميل…</td></tr></tbody>
      </table></div>
      <div class="pager">
        <button class="secondary" id="r-prev">${ICONS.chevronL}</button>
        <span class="info" id="r-pageinfo"></span>
        <button class="secondary" id="r-next">${ICONS.chevronR}</button>
      </div>
    </div>`;

  (v.querySelector('#r-apply') as HTMLButtonElement).onclick = () => {
    reportsState.search = (v.querySelector('#r-search') as HTMLInputElement).value.trim();
    reportsState.status = (v.querySelector('#r-status') as HTMLSelectElement).value;
    reportsState.page = 1;
    loadReports(v);
  };
  (v.querySelector('#r-search') as HTMLInputElement).onkeydown = (ev) => {
    if ((ev as KeyboardEvent).key === 'Enter')
      (v.querySelector('#r-apply') as HTMLButtonElement).click();
  };
  (v.querySelector('#r-prev') as HTMLButtonElement).onclick = () => {
    if (reportsState.page > 1) {
      reportsState.page--;
      loadReports(v);
    }
  };
  (v.querySelector('#r-next') as HTMLButtonElement).onclick = () => {
    if (reportsState.page < reportsState.totalPages) {
      reportsState.page++;
      loadReports(v);
    }
  };
  (v.querySelector('#r-refresh') as HTMLButtonElement).onclick = () => loadReports(v);

  loadReports(v);
}

async function loadReports(v: HTMLElement) {
  const rows = v.querySelector('#r-rows') as HTMLElement;
  rows.innerHTML = '<tr><td class="muted">جارٍ التحميل…</td></tr>';
  try {
    const data: any[] = await rpcSilent('admin_list_reports', {
      p_page: reportsState.page,
      p_page_size: reportsState.pageSize,
      p_status: reportsState.status || null,
      p_search: reportsState.search || null,
    });
    reportsState.total = Number(data[0]?.total_count ?? 0);
    reportsState.totalPages = Math.max(1, Math.ceil(reportsState.total / reportsState.pageSize));
    currentReportRows = data;

    if (!data.length) {
      rows.innerHTML = '<tr><td class="muted">لا شكاوى في هذه الحالة</td></tr>';
    } else {
      rows.innerHTML = data
        .map((r, idx) => {
          const st = REPORT_STATUS[r.status] ?? { label: r.status, cls: '' };
          const ctx = REPORT_CONTEXT[r.context];
          return `<tr data-ridx="${idx}">
            <td><span class="badge ${st.cls}">${esc(st.label)}</span></td>
            <td class="small">${esc(REPORT_CATEGORY[r.category] ?? r.category ?? '—')}${
              ctx ? `<div class="tiny muted">${esc(ctx.label)}</div>` : ''
            }</td>
            <td>${esc(r.reporter_name ?? '—')}<div class="tiny muted">${esc(ROLE_LABEL[r.reporter_role] ?? r.reporter_role ?? '')}</div></td>
            <td>${esc(r.accused_name ?? '—')}${
              r.accused_banned ? ' <span class="badge st-rejected">محظور</span>' : ''
            }<div class="tiny muted">${esc(ROLE_LABEL[r.accused_role] ?? r.accused_role ?? '')} · بلاغات مؤكدة: ${esc(r.accused_confirmed_count ?? 0)}</div></td>
            <td class="small">${esc(r.service_name ?? '—')} <span class="muted">${esc(ORDER_STATUS[r.order_status]?.label ?? r.order_status ?? '')}</span><div class="tiny muted" dir="ltr">${esc(String(r.order_id).slice(0, 8))}…</div></td>
            <td class="small muted">${fmt(r.created_at)}</td>
          </tr>`;
        })
        .join('');
      rows.querySelectorAll('tr[data-ridx]').forEach((tr) => {
        (tr as HTMLElement).onclick = () =>
          void openReportDrawer(currentReportRows[Number((tr as HTMLElement).dataset.ridx)], v);
      });
    }
    (v.querySelector('#r-pageinfo') as HTMLElement).textContent =
      `صفحة ${reportsState.page} من ${reportsState.totalPages} — إجمالي ${reportsState.total}`;
  } catch (e: any) {
    rows.innerHTML = `<tr><td class="muted">${esc(e?.message ?? 'خطأ')}</td></tr>`;
  }
}

async function openReportDrawer(r: any, v: HTMLElement) {
  const overlay = document.getElementById('drawer-overlay') as HTMLElement;
  const drawer = document.getElementById('drawer') as HTMLElement;
  overlay.classList.remove('hidden');
  document.body.style.overflow = 'hidden';
  overlay.onclick = (ev) => {
    if (ev.target === overlay) closeDrawer();
  };
  drawer.innerHTML = '<div class="drawer-loading">جارٍ التحميل…</div>';

  let d: any;
  try {
    d = await rpcSilent('admin_get_report', { p_report_id: r.id });
  } catch (e: any) {
    drawer.innerHTML = `<div class="drawer-body"><div class="msg err show">${esc(e?.message ?? 'خطأ')}</div></div>`;
    return;
  }

  const rep = d.report ?? {};
  const order = d.order ?? {};
  const st = REPORT_STATUS[rep.status] ?? { label: rep.status, cls: '' };
  const ctx = REPORT_CONTEXT[rep.context];
  const isOpen = rep.status === 'open';
  const canForceClose = !!d.can_force_close;

  const eventLabels: Record<string, string> = {
    notified: 'وصل إشعار للمزوّد',
    viewed: 'المزوّد فتح الطلب',
    priced: 'عرض سعر',
    confirmed: 'تأكيد العميل',
    completion_requested: 'أتمّ المزوّد — بانتظار إغلاق العميل',
    completed: 'اكتمال',
    rejected_provider: 'رفض المزوّد',
    rejected_owner: 'رفض العميل',
    cancelled: 'إلغاء',
  };

  drawer.innerHTML = `
    <div class="drawer-head">
      <div>
        <h2>${ICONS.flag} ${esc(REPORT_CATEGORY[rep.category] ?? rep.category ?? 'شكوى')}</h2>
        <div class="drawer-sub">
          <span class="badge ${st.cls}">${esc(st.label)}</span>
          ${ctx ? `<span class="badge ${ctx.cls}">${esc(ctx.label)}</span>` : ''}
          <span class="badge">${esc(order.service ?? '—')}</span>
          <code dir="ltr" class="tiny muted">${esc(String(rep.id).slice(0, 8))}…</code>
        </div>
      </div>
      <button class="secondary icon-btn" id="drawer-close">${ICONS.x}</button>
    </div>
    <div class="drawer-body">
      <div class="panel">
        <h3>${ICONS.flag} نص الشكوى</h3>
        <div class="list-item">${esc(rep.body ?? '—')}</div>
        <dl class="kv">
          <dt>المُبلِّغ</dt><dd>${esc(d.reporter?.role ? (ROLE_LABEL[d.reporter.role] ?? d.reporter.role) : '—')} <button class="secondary tiny-btn" data-action="open-reporter">كشف حسابه</button></dd>
          <dt>المُبلَّغ عنه</dt><dd>${esc(d.accused?.role ? (ROLE_LABEL[d.accused.role] ?? d.accused.role) : '—')} <button class="secondary tiny-btn" data-action="open-accused">كشف حسابه</button></dd>
          <dt>حالة الطلب</dt><dd>${esc(ORDER_STATUS[order.status]?.label ?? order.status ?? '—')}</dd>
          ${ctx ? `<dt>سياق البلاغ</dt><dd>${esc(ctx.label)}</dd>` : ''}
          ${order.completion_requested_at ? `<dt>أتمّ المزوّد</dt><dd>${fmt(order.completion_requested_at)}</dd>` : ''}
          <dt>السعر</dt><dd>${order.price != null ? esc(order.price) + ' جنيه' : '—'}</dd>
          <dt>وقت البلاغ</dt><dd>${fmt(rep.created_at)}</dd>
          ${rep.decided_at ? `<dt>تاريخ القرار</dt><dd>${fmt(rep.decided_at)}</dd>` : ''}
          ${rep.admin_note ? `<dt>ملاحظة الإدارة</dt><dd>${esc(rep.admin_note)}</dd>` : ''}
        </dl>
      </div>

      <h3>${ICONS.users} نشاط الطرفين قبل القرار</h3>
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:12px;">
        <div class="panel"><h3>حساب المُبلِّغ</h3>${activityHtml(d.reporter)}</div>
        <div class="panel"><h3>حساب المُبلَّغ عنه</h3>${activityHtml(d.accused)}</div>
      </div>

      <h3>${ICONS.clipboard} أحداث الطلب (آخر 20)</h3>
      ${
        (d.events ?? [])
          .map(
            (e: any) =>
              `<div class="list-item"><span class="badge">${esc(eventLabels[e.event] ?? e.event)}</span>
                <span class="muted small">${e.actor_id ? 'بواسطة مستخدم' : 'تلقائي'} · ${fmt(e.created_at)}</span></div>`
          )
          .join('') || '<div class="muted">لا أحداث</div>'
      }

      <h3>${ICONS.shield} تحذيرات سابقة على المُبلَّغ عنه</h3>
      ${
        (d.warnings ?? [])
          .map(
            (w: any) =>
              `<div class="list-item"><span class="badge st-rejected">${esc(REPORT_CATEGORY[w.category] ?? w.category)}</span>
                <span class="small">${esc(w.message ?? '—')}</span>
                <span class="muted small">· ${fmt(w.created_at)}</span></div>`
          )
          .join('') || '<div class="muted">لا تحذيرات سابقة</div>'
      }

      ${
        isOpen
          ? `
        <h3>${ICONS.shield} قرار الإدارة</h3>
        <input type="text" id="rep-note" placeholder="نص التحذير اللي هيوصل للمستخدم (اختياري — الافتراضي جاهز)" />
        <div class="actions-row">
          <select id="rep-block">
            <option value="">تحذير فقط</option>
            <option value="1">حظر يوم</option>
            <option value="3">حظر 3 أيام</option>
            <option value="7">حظر أسبوع</option>
            <option value="14">حظر أسبوعين</option>
            <option value="30">حظر شهر</option>
          </select>
          <button class="danger" data-action="confirm">تأكيد الشكوى وإرسال التحذير</button>
          <button class="secondary" data-action="dismiss">تجاهل الشكوى</button>
        </div>
        <span class="muted small">التأكيد يبعت إشعار تحذير للمستخدم فورًا ويسجّل التحذير على حسابه. التجاهل لا يُعلم الطرف الآخر بأي شيء.</span>`
          : `<div class="sub">تم اتخاذ القرار في ${fmt(rep.decided_at)}.</div>`
      }

      ${
        canForceClose
          ? `
        <h3>${ICONS.shield} إغلاق إداري للطلب المعلّق</h3>
        <span class="muted small">الطلب بانتظار إغلاق العميل منذ ${fmt(order.completion_requested_at)}. الإغلاق الإداري يقفل الطلب مكتملاً (يُحسب للمزوّد)، ويسجّل تحذيرًا تلقائيًا على العميل «مخالفة سلوك التطبيق»، ويُشعر الطرفين مع سجل تدقيق.</span>
        <div class="actions-row">
          <button class="danger" data-action="force-close">إغلاق إداري للطلب</button>
        </div>`
          : ''
      }
    </div>`;

  (drawer.querySelector('#drawer-close') as HTMLButtonElement).onclick = closeDrawer;

  drawer.querySelector('.drawer-body')!.addEventListener('click', async (ev) => {
    const btn = (ev.target as HTMLElement).closest('[data-action]') as HTMLElement | null;
    if (!btn) return;
    const action = btn.dataset.action;

    if (action === 'open-reporter') {
      const uid = rep.reporter_id;
      if (uid) void openDrawer(uid);
      return;
    }
    if (action === 'open-accused') {
      const uid = rep.accused_id;
      if (uid) void openDrawer(uid);
      return;
    }

    const noteEl = drawer.querySelector('#rep-note') as HTMLInputElement | null;
    const blockEl = drawer.querySelector('#rep-block') as HTMLSelectElement | null;
    const note = noteEl?.value.trim() || null;
    const days = blockEl?.value ? Number(blockEl.value) : null;

    if (action === 'force-close') {
      const msg =
        'إغلاق الطلب إداريًا؟\n\n' +
        '• الطلب يُغلق مكتملاً ويُحسب للمزوّد\n' +
        '• يُسجَّل تحذير تلقائي على العميل: مخالفة سلوك التطبيق\n' +
        '• إشعار للطرفين + سجل تدقيق';
      if (!window.confirm(msg)) return;
      btn.setAttribute('disabled', 'true');
      try {
        await rpcSilent('admin_force_close_order', {
          p_order_id: order.id,
          p_report_id: rep.id,
          p_note: note,
        });
        window.alert('تم الإغلاق الإداري: الطلب مكتمل، والتحذير والإشعارات اتبعتوا.');
        closeDrawer();
        loadReports(v);
      } catch (e: any) {
        window.alert(e?.message ?? 'خطأ');
        btn.removeAttribute('disabled');
      }
      return;
    }

    if (action === 'confirm') {
      const msg =
        'تأكيد الشكوى؟\n\n' +
        '• هيتسجل تحذير على حساب المُبلَّغ عنه\n' +
        '• هيوصله إشعار (push + داخل التطبيق) بضرورة الالتزام بالمعايير\n' +
        (days
          ? `• هيتم حظره مؤقتًا ${days} يوم (تُقفل جلساته فورًا)\n`
          : '• بدون حظر — تحذير فقط\n') +
        '• الطرف الآخر (المُبلِّغ) هيوصله إشعار إن بلاغه اتأكد';
      if (!window.confirm(msg)) return;
      btn.setAttribute('disabled', 'true');
      try {
        const res = await rpcSilent('admin_decide_report', {
          p_report_id: rep.id,
          p_decision: 'confirmed',
          p_note: note,
          p_block_days: days,
        });
        window.alert(
          'تم تأكيد الشكوى وإرسال التحذير.' +
            (res?.blocked_until ? ` والحظر شغال حتى ${fmt(res.blocked_until)}.` : '')
        );
        closeDrawer();
        loadReports(v);
      } catch (e: any) {
        window.alert(e?.message ?? 'خطأ');
        btn.removeAttribute('disabled');
      }
    } else if (action === 'dismiss') {
      if (!window.confirm('تجاهل الشكوى؟\n\n• هيتعلم المُبلِّغ إن البلاغ اتفحص ومفيش مخالفة تأكدت\n• مش هيوصل أي إشعار للمُبلَّغ عنه')) return;
      btn.setAttribute('disabled', 'true');
      try {
        await rpcSilent('admin_decide_report', {
          p_report_id: rep.id,
          p_decision: 'dismissed',
          p_note: note,
        });
        window.alert('تم تجاهل الشكوى وإبلاغ المُبلِّغ.');
        closeDrawer();
        loadReports(v);
      } catch (e: any) {
        window.alert(e?.message ?? 'خطأ');
        btn.removeAttribute('disabled');
      }
    }
  });
}

let currentRatingRows: any[] = [];

function ratingReasonChips(reasons: any): string {
  const list = Array.isArray(reasons) ? reasons : [];
  if (!list.length) return '<span class="muted small">لا إشارات</span>';
  return list
    .map(
      (r: any) =>
        `<span class="badge st-pending">${esc(RATING_REASON_LABEL[String(r)] ?? String(r))}</span>`
    )
    .join(' ');
}

function fmtDuration(seconds: any): string {
  const s = Number(seconds ?? 0);
  if (!Number.isFinite(s) || s <= 0) return '—';
  const mins = Math.round(s / 60);
  if (mins < 60) return `${mins} دقيقة`;
  const h = Math.floor(mins / 60);
  return `${h} س ${mins % 60} د`;
}

function fmtMeters(m: any): string {
  const v = Number(m ?? 0);
  if (!Number.isFinite(v) || v <= 0) return '—';
  return v >= 1000 ? `${(v / 1000).toFixed(1)} كم` : `${Math.round(v)} م`;
}

function renderRatings(v: HTMLElement) {
  v.innerHTML = `
    <h1 class="view-title">${ICONS.star} التقييمات</h1>
    <div class="panel">
      <div class="sub">التقييم الحقيقي يُنشر فورًا. أي تقييم فيه إشارة شك (مدة قصيرة جدًا، حساب جديد، تقييمات متتالية، رابط في التعليق…) يقف هنا — لا يظهر ولا يدخل المتوسط ولا يوصل للمزوّد أي إشعار حتى تقرر.</div>
      <div class="toolbar">
        <select id="rt-status">
          ${[
            { k: 'pending', l: 'بانتظار المراجعة' },
            { k: 'approved', l: 'معتمدة' },
            { k: 'rejected', l: 'مرفوضة' },
            { k: 'all', l: 'الكل' },
          ]
            .map(
              (o) =>
                `<option value="${o.k}" ${ratingsState.status === o.k ? 'selected' : ''}>${o.l}</option>`
            )
            .join('')}
        </select>
        <button id="rt-apply">عرض</button>
        <button class="secondary" id="rt-refresh">${ICONS.refresh} تحديث</button>
      </div>
      <div class="table-wrap"><table>
        <thead><tr>
          <th>الحالة</th><th>التقييم</th><th>العميل</th><th>المزوّد</th>
          <th>الإشارات</th><th>المدة</th><th>التتبع</th><th>الوقت</th>
        </tr></thead>
        <tbody id="rt-rows"><tr><td class="muted">جارٍ التحميل…</td></tr></tbody>
      </table></div>
      <div class="pager">
        <button class="secondary" id="rt-prev">${ICONS.chevronL}</button>
        <span class="info" id="rt-pageinfo"></span>
        <button class="secondary" id="rt-next">${ICONS.chevronR}</button>
      </div>
    </div>`;

  (v.querySelector('#rt-apply') as HTMLButtonElement).onclick = () => {
    ratingsState.status = (v.querySelector('#rt-status') as HTMLSelectElement).value;
    ratingsState.page = 1;
    loadRatings(v);
  };
  (v.querySelector('#rt-prev') as HTMLButtonElement).onclick = () => {
    if (ratingsState.page > 1) {
      ratingsState.page--;
      loadRatings(v);
    }
  };
  (v.querySelector('#rt-next') as HTMLButtonElement).onclick = () => {
    if (ratingsState.page < ratingsState.totalPages) {
      ratingsState.page++;
      loadRatings(v);
    }
  };
  (v.querySelector('#rt-refresh') as HTMLButtonElement).onclick = () => loadRatings(v);

  loadRatings(v);
}

async function loadRatings(v: HTMLElement) {
  const rows = v.querySelector('#rt-rows') as HTMLElement;
  rows.innerHTML = '<tr><td class="muted">جارٍ التحميل…</td></tr>';
  try {
    const data: any[] = await rpcSilent('admin_list_rating_reviews', {
      p_status: ratingsState.status,
      p_page: ratingsState.page,
      p_page_size: ratingsState.pageSize,
    });
    ratingsState.total = Number(data[0]?.total_count ?? 0);
    ratingsState.totalPages = Math.max(1, Math.ceil(ratingsState.total / ratingsState.pageSize));
    currentRatingRows = data;

    if (!data.length) {
      rows.innerHTML = '<tr><td class="muted">لا تقييمات في هذه الحالة</td></tr>';
    } else {
      rows.innerHTML = data
        .map((r, idx) => {
          const st = RATING_STATUS[r.review_status] ?? { label: r.review_status, cls: '' };
          const stars = Math.max(0, Math.min(5, Number(r.rating) || 0));
          return `<tr data-rtidx="${idx}">
            <td><span class="badge ${st.cls}">${esc(st.label)}</span></td>
            <td class="small" dir="ltr">${'★'.repeat(stars)}</td>
            <td>${esc(r.owner_name ?? '—')}</td>
            <td>${esc(r.provider_name ?? '—')}</td>
            <td>${ratingReasonChips(r.review_reasons)}</td>
            <td class="small muted">${esc(fmtDuration(r.order_duration_seconds))}</td>
            <td class="small muted">${esc(String(r.tracking_points ?? 0))} نقطة</td>
            <td class="small muted">${esc(fmt(r.rating_created_at))}</td>
          </tr>`;
        })
        .join('');
      rows.querySelectorAll('tr[data-rtidx]').forEach((tr) => {
        (tr as HTMLElement).onclick = () =>
          void openRatingDrawer(
            currentRatingRows[Number((tr as HTMLElement).dataset.rtidx)],
            v
          );
      });
    }
    (v.querySelector('#rt-pageinfo') as HTMLElement).textContent =
      `صفحة ${ratingsState.page} من ${ratingsState.totalPages} — إجمالي ${ratingsState.total}`;
  } catch (e: any) {
    rows.innerHTML = `<tr><td class="muted">${esc(e?.message ?? 'خطأ')}</td></tr>`;
  }
}

function openRatingDrawer(r: any, v: HTMLElement) {
  const overlay = document.getElementById('drawer-overlay') as HTMLElement;
  const drawer = document.getElementById('drawer') as HTMLElement;
  overlay.classList.remove('hidden');
  document.body.style.overflow = 'hidden';
  overlay.onclick = (ev) => {
    if (ev.target === overlay) closeDrawer();
  };

  const st = RATING_STATUS[r.review_status] ?? { label: r.review_status, cls: '' };
  const isPending = r.review_status === 'pending';

  drawer.innerHTML = `
    <div class="drawer-head">
      <div>
        <h2>${ICONS.star} تقييم ${Number(r.rating) || 0}/5</h2>
        <div class="drawer-sub">
          <span class="badge ${st.cls}">${esc(st.label)}</span>
          <span class="badge">${esc(r.service_name_ar ?? r.service_type_id ?? '—')}</span>
        </div>
      </div>
      <button class="secondary icon-btn" id="drawer-close">${ICONS.x}</button>
    </div>
    <div class="drawer-body">
      <div class="panel">
        <h3>${ICONS.star} الإشارات المرصودة</h3>
        <div class="list-item">${ratingReasonChips(r.review_reasons)}</div>
        <dl class="kv">
          <dt>العميل</dt><dd>${esc(r.owner_name ?? '—')}${
            r.owner_id
              ? ` <button class="secondary tiny-btn" data-uid="${esc(String(r.owner_id))}">كشف حسابه</button>`
              : ''
          }</dd>
          <dt>المزوّد</dt><dd>${esc(r.provider_name ?? '—')}${
            r.provider_id
              ? ` <button class="secondary tiny-btn" data-uid="${esc(String(r.provider_id))}">كشف حسابه</button>`
              : ''
          }</dd>
          <dt>مدة الطلب</dt><dd>${esc(fmtDuration(r.order_duration_seconds))}</dd>
          <dt>نقاط تتبع المزوّد</dt><dd>${esc(String(r.tracking_points ?? 0))}</dd>
          <dt>مسافة التحرك</dt><dd>${esc(fmtMeters(r.moved_meters))}</dd>
          <dt>وقت التقييم</dt><dd>${esc(fmt(r.rating_created_at))}</dd>
          <dt>الطلب</dt><dd dir="ltr" class="tiny muted">${esc(String(r.order_id ?? '').slice(0, 8))}…</dd>
        </dl>
      </div>

      <div class="panel">
        <h3>${ICONS.flag} تعليق العميل</h3>
        <div class="list-item">${esc(r.comment ?? 'بدون تعليق')}</div>
      </div>

      ${
        isPending
          ? `
        <h3>${ICONS.shield} قرارك</h3>
        <input type="text" id="rt-note" placeholder="ملاحظة داخلية (اختياري — تُسجَّل في سجل التدقيق)" />
        <div class="actions-row">
          <button data-action="approve">اعتماد ونشر التقييم</button>
          <button class="danger" data-action="reject">رفض التقييم</button>
        </div>
        <span class="muted small">الاعتماد ينشر التقييم ويدخله المتوسط ويُرسل إشعارًا للمزوّد. الرفض لا ينشره ولا يُعلم أحدًا.</span>`
          : `<div class="sub">تم اتخاذ القرار — التقييم ${r.review_status === 'approved' ? 'منشور' : 'مرفوض وغير منشور'}.</div>`
      }
    </div>`;

  (drawer.querySelector('#drawer-close') as HTMLButtonElement).onclick = closeDrawer;

  drawer.querySelector('.drawer-body')!.addEventListener('click', async (ev) => {
    const uidBtn = (ev.target as HTMLElement).closest('[data-uid]') as HTMLElement | null;
    if (uidBtn?.dataset.uid) {
      void openDrawer(uidBtn.dataset.uid);
      return;
    }

    const btn = (ev.target as HTMLElement).closest('[data-action]') as HTMLElement | null;
    if (!btn) return;
    const action = btn.dataset.action;
    if (action !== 'approve' && action !== 'reject') return;

    const noteEl = drawer.querySelector('#rt-note') as HTMLInputElement | null;
    const note = noteEl?.value.trim() || null;

    if (action === 'approve') {
      if (
        !window.confirm(
          'اعتماد هذا التقييم ونشره؟\n\n• هيظهر في ملف المزوّد وداخل المتوسط\n• هيوصله إشعار بالتقييم'
        )
      )
        return;
    } else if (
      !window.confirm(
        'رفض هذا التقييم؟\n\n• مش هينشر ومش هيدخل المتوسط\n• مش هيوصل للمزوّد أي إشعار'
      )
    ) {
      return;
    }

    btn.setAttribute('disabled', 'true');
    try {
      await rpcSilent('admin_decide_rating', {
        p_rating_id: r.rating_id,
        p_decision: action,
        p_note: note,
      });
      window.alert(action === 'approve' ? 'تم اعتماد التقييم ونشره.' : 'تم رفض التقييم.');
      closeDrawer();
      loadRatings(v);
    } catch (e: any) {
      window.alert(e?.message ?? 'خطأ');
      btn.removeAttribute('disabled');
    }
  });
}

const REVIEW_REPORT_REASON: Record<string, string> = {
  abuse: 'سب أو إهانة',
  spam: 'إعلان أو تكرار',
  false_info: 'معلومات مضلّلة',
  contact_info: 'رقم/رابط تواصل',
  other: 'سبب آخر',
};

const REVIEW_REPORT_STATUS: Record<string, { label: string; cls: string }> = {
  open: { label: 'قيد المراجعة', cls: 'st-pending' },
  actioned: { label: 'تم اتخاذ إجراء', cls: 'st-confirmed' },
  dismissed: { label: 'متجاهل', cls: 'st-cancelled' },
};

const reviewReportsState = { page: 1, pageSize: 25, status: 'open', total: 0, totalPages: 1 };
let currentReviewReportRows: any[] = [];

function renderReviewReports(v: HTMLElement) {
  v.innerHTML = `
    <h1 class="view-title">${ICONS.flag} بلاغات التقييمات</h1>
    <div class="panel">
      <div class="sub">بلاغات المستخدمين على تعليقات العملاء في ملفات المزوّدين. البلاغ يوصلك أنت فقط — صاحب التعليق والمزوّد لا يعرفان بيه. قرارك: تجاهل، حذف التعليق، تحذير، أو حظر لأي من الطرفين.</div>
      <div class="toolbar">
        <select id="rr-status">
          ${[{ k: 'open', l: 'قيد المراجعة' }, { k: 'actioned', l: 'تم اتخاذ إجراء' }, { k: 'dismissed', l: 'متجاهل' }, { k: 'all', l: 'الكل' }]
            .map((o) => `<option value="${o.k}" ${reviewReportsState.status === o.k ? 'selected' : ''}>${o.l}</option>`)
            .join('')}
        </select>
        <button id="rr-apply">عرض</button>
        <button class="secondary" id="rr-refresh">${ICONS.refresh} تحديث</button>
      </div>
      <div class="table-wrap"><table>
        <thead><tr>
          <th>الحالة</th><th>السبب</th><th>التعليق</th><th>صاحب التعليق</th>
          <th>المزوّد</th><th>وقت البلاغ</th>
        </tr></thead>
        <tbody id="rr-rows"><tr><td class="muted">جارٍ التحميل…</td></tr></tbody>
      </table></div>
      <div class="pager">
        <button class="secondary" id="rr-prev">${ICONS.chevronL}</button>
        <span class="info" id="rr-pageinfo"></span>
        <button class="secondary" id="rr-next">${ICONS.chevronR}</button>
      </div>
    </div>`;

  (v.querySelector('#rr-apply') as HTMLButtonElement).onclick = () => {
    reviewReportsState.status = (v.querySelector('#rr-status') as HTMLSelectElement).value;
    reviewReportsState.page = 1;
    loadReviewReports(v);
  };
  (v.querySelector('#rr-prev') as HTMLButtonElement).onclick = () => {
    if (reviewReportsState.page > 1) {
      reviewReportsState.page--;
      loadReviewReports(v);
    }
  };
  (v.querySelector('#rr-next') as HTMLButtonElement).onclick = () => {
    if (reviewReportsState.page < reviewReportsState.totalPages) {
      reviewReportsState.page++;
      loadReviewReports(v);
    }
  };
  (v.querySelector('#rr-refresh') as HTMLButtonElement).onclick = () => loadReviewReports(v);

  loadReviewReports(v);
}

async function loadReviewReports(v: HTMLElement) {
  const rows = v.querySelector('#rr-rows') as HTMLElement;
  rows.innerHTML = '<tr><td class="muted">جارٍ التحميل…</td></tr>';
  try {
    const data: any[] = await rpcSilent('admin_list_review_reports', {
      p_status: reviewReportsState.status,
      p_page: reviewReportsState.page,
      p_page_size: reviewReportsState.pageSize,
    });
    reviewReportsState.total = Number(data[0]?.total_count ?? 0);
    reviewReportsState.totalPages = Math.max(
      1,
      Math.ceil(reviewReportsState.total / reviewReportsState.pageSize)
    );
    currentReviewReportRows = data;

    if (!data.length) {
      rows.innerHTML = '<tr><td class="muted">لا بلاغات في هذه الحالة</td></tr>';
    } else {
      rows.innerHTML = data
        .map((r, idx) => {
          const st = REVIEW_REPORT_STATUS[r.status] ?? { label: r.status, cls: '' };
          const comment = (r.comment ?? '').trim();
          const shortComment = comment.length > 70 ? comment.slice(0, 70) + '…' : comment;
          return `<tr data-rridx="${idx}" style="cursor:pointer">
            <td><span class="badge ${st.cls}">${esc(st.label)}</span></td>
            <td class="small">${esc(REVIEW_REPORT_REASON[r.reason] ?? r.reason)}</td>
            <td class="small">${esc(shortComment || '—')}</td>
            <td>${esc(r.owner_name ?? '—')}</td>
            <td>${esc(r.provider_name ?? '—')}</td>
            <td class="small muted">${esc(fmt(r.reported_at))}</td>
          </tr>`;
        })
        .join('');
      rows.querySelectorAll('tr[data-rridx]').forEach((tr) => {
        (tr as HTMLElement).onclick = () =>
          openReviewReportDrawer(
            currentReviewReportRows[Number((tr as HTMLElement).dataset.rridx)],
            v
          );
      });
    }
    (v.querySelector('#rr-pageinfo') as HTMLElement).textContent =
      `صفحة ${reviewReportsState.page} من ${reviewReportsState.totalPages} — إجمالي ${reviewReportsState.total}`;
  } catch (e: any) {
    rows.innerHTML = `<tr><td class="muted">${esc(e?.message ?? 'خطأ')}</td></tr>`;
  }
}

function openReviewReportDrawer(r: any, v: HTMLElement) {
  const overlay = document.getElementById('drawer-overlay') as HTMLElement;
  const drawer = document.getElementById('drawer') as HTMLElement;
  overlay.classList.remove('hidden');
  document.body.style.overflow = 'hidden';
  overlay.onclick = (ev) => {
    if (ev.target === overlay) closeDrawer();
  };

  const st = REVIEW_REPORT_STATUS[r.status] ?? { label: r.status, cls: '' };
  const isOpen = r.status === 'open';
  const stars = Math.max(0, Math.min(5, Number(r.rating) || 0));

  const partyBlock = (title: string, uid: any, name: any, phone: any, warnings: any, banned: any) => `
    <div class="panel">
      <h3>${esc(title)}</h3>
      <dl class="kv">
        <dt>الاسم</dt><dd>${esc(name ?? '—')}${
          uid
            ? ` <button class="secondary tiny-btn" data-uid="${esc(String(uid))}">كشف حسابه</button>`
            : ''
        }</dd>
        <dt>الهاتف</dt><dd dir="ltr">${esc(phone ?? '—')}</dd>
        <dt>تحذيرات سابقة</dt><dd>${esc(Number(warnings ?? 0))}</dd>
        <dt>الحالة</dt><dd>${
          banned ? '<span class="badge st-rejected">محظور الآن</span>' : '<span class="muted small">غير محظور</span>'
        }</dd>
      </dl>
    </div>`;

  drawer.innerHTML = `
    <div class="drawer-head">
      <div>
        <h2>${ICONS.flag} بلاغ على تعليق</h2>
        <div class="drawer-sub">
          <span class="badge ${st.cls}">${esc(st.label)}</span>
          <span class="badge">${esc(REVIEW_REPORT_REASON[r.reason] ?? r.reason)}</span>
          <span class="badge">${esc(r.service_name_ar ?? '—')}</span>
        </div>
      </div>
      <button class="secondary icon-btn" id="drawer-close">${ICONS.x}</button>
    </div>
    <div class="drawer-body">
      <div class="panel">
        <h3>${ICONS.flag} البلاغ</h3>
        <dl class="kv">
          <dt>المبلّغ</dt><dd>${esc(r.reporter_name ?? '—')}${
            r.reporter_id
              ? ` <button class="secondary tiny-btn" data-uid="${esc(String(r.reporter_id))}">كشف حسابه</button>`
              : ''
          }</dd>
          <dt>هاتف المبلّغ</dt><dd dir="ltr">${esc(r.reporter_phone ?? '—')}</dd>
          <dt>السبب</dt><dd>${esc(REVIEW_REPORT_REASON[r.reason] ?? r.reason)}</dd>
          <dt>ملاحظة المبلّغ</dt><dd>${esc((r.report_body ?? '').trim() || '—')}</dd>
          <dt>وقت البلاغ</dt><dd>${esc(fmt(r.reported_at))}</dd>
        </dl>
      </div>

      <div class="panel">
        <h3>${ICONS.star} التعليق المُبلَّغ عنه</h3>
        <div class="list-item" dir="ltr">${'★'.repeat(stars)}${'☆'.repeat(5 - stars)}</div>
        <div class="list-item">${esc((r.comment ?? '').trim() || 'بدون تعليق')}</div>
        <dl class="kv">
          <dt>حالة التعليق الآن</dt><dd>${
            r.review_status === 'approved'
              ? 'منشور'
              : r.review_status === 'pending'
                ? 'بانتظار المراجعة'
                : 'محذوف/مرفوض'
          }</dd>
          <dt>تاريخ التعليق</dt><dd>${esc(fmt(r.rating_created_at))}</dd>
        </dl>
      </div>

      ${partyBlock('صاحب التعليق', r.owner_id, r.owner_name, r.owner_phone, r.owner_warnings, r.owner_banned)}
      ${partyBlock('المزوّد', r.provider_id, r.provider_name, r.provider_phone, r.provider_warnings, r.provider_banned)}

      ${
        isOpen
          ? `
        <h3>${ICONS.shield} قرارك</h3>
        <input type="text" id="rr-note" placeholder="ملاحظة داخلية (اختياري — تُسجَّل في سجل التدقيق)" />
        <div class="toolbar">
          <label class="small muted" for="rr-days">مدة الحظر عند اختيار حظر:</label>
          <select id="rr-days">
            ${[1, 3, 7, 14, 30].map((d) => `<option value="${d}" ${d === 7 ? 'selected' : ''}>${d} يوم</option>`).join('')}
          </select>
        </div>
        <div class="actions-row">
          <button class="danger" data-action="hide_review">${ICONS.trash} حذف التعليق</button>
          <button class="secondary" data-action="dismiss">${ICONS.x} تجاهل البلاغ</button>
        </div>
        <div class="actions-row">
          <button data-action="warn_commenter">تحذير صاحب التعليق</button>
          <button data-action="ban_commenter">حظر صاحب التعليق</button>
        </div>
        <div class="actions-row">
          <button data-action="warn_provider">تحذير المزوّد</button>
          <button data-action="ban_provider">حظر المزوّد</button>
        </div>
        <div class="actions-row">
          <button class="secondary" data-action="warn_reporter">تحذير المبلّغ</button>
          <button class="secondary" data-action="ban_reporter">حظر المبلّغ</button>
        </div>
        <span class="muted small">حذف التعليق يزيله من ملف المزوّد ومن متوسط التقييم نهائيًا (يظل محفوظًا في قاعدة البيانات للسجل). التحذير والحظر يوصلان إشعارًا للطرف. المبلّغ يستلم ردًا في كل الأحوال — إلا لو الإجراء نفسه كان عليه.</span>`
          : `<div class="sub">تم البت في هذا البلاغ${
              r.decided_at ? ' في ' + esc(fmt(r.decided_at)) : ''
            }${r.admin_note ? ' — ملاحظة: ' + esc(r.admin_note) : ''}.</div>`
      }
    </div>`;

  (drawer.querySelector('#drawer-close') as HTMLButtonElement).onclick = closeDrawer;

  drawer.querySelector('.drawer-body')!.addEventListener('click', async (ev) => {
    // «كشف حسابه» على أي طرف يفتح درج الحساب فوق البلاغ نفسه.
    const uidBtn = (ev.target as HTMLElement).closest('[data-uid]') as HTMLElement | null;
    if (uidBtn?.dataset.uid) {
      void openDrawer(uidBtn.dataset.uid);
      return;
    }

    const btn = (ev.target as HTMLElement).closest('[data-action]') as HTMLElement | null;
    if (!btn) return;
    const action = btn.dataset.action!;
    const noteEl = drawer.querySelector('#rr-note') as HTMLInputElement | null;
    const daysEl = drawer.querySelector('#rr-days') as HTMLSelectElement | null;
    const note = noteEl?.value.trim() || null;
    const days = daysEl ? Number(daysEl.value) : null;

    const confirmText: Record<string, string> = {
      hide_review: 'حذف هذا التعليق نهائيًا من ملف المزوّد ومن المتوسط؟',
      dismiss: 'تجاهل البلاغ؟ لن يترتب أي أثر على أي طرف، وسيصل المبلّغ رد بأنه لا توجد مخالفة.',
      warn_commenter: 'إرسال تحذير لصاحب التعليق؟',
      warn_provider: 'إرسال تحذير للمزوّد؟',
      ban_commenter: `حظر صاحب التعليق ${days ?? ''} يوم؟`,
      ban_provider: `حظر المزوّد ${days ?? ''} يوم؟`,
      warn_reporter: 'إرسال تحذير للمبلّغ؟',
      ban_reporter: `حظر المبلّغ ${days ?? ''} يوم؟`,
    };
    if (!window.confirm(confirmText[action] ?? 'تنفيذ الإجراء؟')) return;

    btn.setAttribute('disabled', 'true');
    try {
      await rpcSilent('admin_handle_review_report', {
        p_report_id: r.report_id,
        p_action: action,
        p_note: note,
        p_block_days: action.startsWith('ban_') ? days : null,
      });
      window.alert('تم تنفيذ القرار وتسجيله في سجل التدقيق.');
      closeDrawer();
      loadReviewReports(v);
    } catch (e: any) {
      window.alert(e?.message ?? 'خطأ');
      btn.removeAttribute('disabled');
    }
  });
}

function renderBans(v: HTMLElement) {
  v.innerHTML = `
    <h1 class="view-title">${ICONS.shield} سجل الحظر</h1>
    <div class="panel">
      <div class="sub">كل عمليات الحظر والرفع متسجلة تلقائيًا من قاعدة البيانات (المستخدم، السبب، المدة، الحالة الآن).</div>
      <div class="table-wrap"><table>
        <thead><tr>
          <th>الحدث</th><th>المستخدم</th><th>السبب</th><th>المدة</th>
          <th>ينتهي</th><th>الوقت</th><th>الآن</th>
        </tr></thead>
        <tbody id="b-rows"><tr><td class="muted">جارٍ التحميل…</td></tr></tbody>
      </table></div>
      <div class="pager">
        <button class="secondary" id="b-prev">${ICONS.chevronL}</button>
        <span class="info" id="b-pageinfo"></span>
        <button class="secondary" id="b-next">${ICONS.chevronR}</button>
        <button class="secondary" id="b-refresh">${ICONS.refresh} تحديث</button>
      </div>
    </div>`;

  (v.querySelector('#b-prev') as HTMLButtonElement).onclick = () => {
    if (bansState.page > 1) { bansState.page--; loadBans(v); }
  };
  (v.querySelector('#b-next') as HTMLButtonElement).onclick = () => {
    if (bansState.page < bansState.totalPages) { bansState.page++; loadBans(v); }
  };
  (v.querySelector('#b-refresh') as HTMLButtonElement).onclick = () => loadBans(v);

  // رفع الحظر من داخل السجل مباشرة
  v.querySelector('#b-rows')!.addEventListener('click', async (ev) => {
    const uidBtn = (ev.target as HTMLElement).closest('[data-uid]') as HTMLElement | null;
    if (uidBtn?.dataset.uid) {
      void openDrawer(uidBtn.dataset.uid);
      return;
    }

    const btn = (ev.target as HTMLElement).closest('[data-unban]') as HTMLElement | null;
    if (!btn) return;
    const uid = btn.dataset.unban!;
    if (!window.confirm('رفع الحظر عن الحساب؟')) return;
    try {
      await rpcSilent('admin_unban_user', { p_user_id: uid });
      window.alert('تم رفع الحظر + الإشعار اتبعت + اتسجل في سجل الأدمن.');
      loadBans(v);
    } catch (e: any) {
      window.alert(e?.message ?? 'خطأ');
    }
  });

  loadBans(v);
}

async function loadBans(v: HTMLElement) {
  const rows = v.querySelector('#b-rows') as HTMLElement;
  rows.innerHTML = '<tr><td class="muted">جارٍ التحميل…</td></tr>';
  try {
    const data: any[] = await rpcSilent('admin_ban_history', {
      p_page: bansState.page,
      p_page_size: bansState.pageSize,
    });
    bansState.total = Number(data[0]?.total_count ?? 0);
    bansState.totalPages = Math.max(1, Math.ceil(bansState.total / bansState.pageSize));
    currentBanRows = data;
    if (!data.length) {
      rows.innerHTML = '<tr><td class="muted">لا عمليات بعد</td></tr>';
    } else {
      rows.innerHTML = data
        .map((b) => {
          const isBan = b.action === 'ban_user';
          return `<tr>
            <td><span class="badge ${isBan ? 'st-rejected' : 'st-completed'}">${isBan ? 'حظر' : 'رفع الحظر'}</span></td>
            <td>${esc(b.target_name ?? '—')}${
              b.target_id
                ? ` <button class="secondary tiny-btn" data-uid="${esc(String(b.target_id))}">كشف حسابه</button>`
                : ''
            }<div class="tiny muted" dir="ltr">${esc(b.target_email ?? '')}</div></td>
            <td class="small">${esc(b.reason ?? '—')}</td>
            <td>${b.ban_days != null ? esc(b.ban_days) + ' يوم' : (isBan ? 'دائم' : '—')}</td>
            <td class="small muted">${isBan && b.banned_until ? fmt(b.banned_until) : '—'}</td>
            <td class="small muted">${fmt(b.created_at)}</td>
            <td>${
              b.currently_banned
                ? `<span class="badge st-rejected">محظور حاليًا</span>
                   <button class="secondary tiny-btn" data-unban="${esc(String(b.target_id))}">رفع</button>`
                : (isBan ? '<span class="muted small">مرتفع (انتهى)</span>' : '<span class="muted small">—</span>')
            }</td>
          </tr>`;
        })
        .join('');
    }
    (v.querySelector('#b-pageinfo') as HTMLElement).textContent =
      `صفحة ${bansState.page} من ${bansState.totalPages} — إجمالي ${bansState.total}`;
  } catch (e: any) {
    rows.innerHTML = `<tr><td class="muted">${esc(e?.message ?? 'خطأ')}</td></tr>`;
  }
}

// ---------------------------------------------------------------------------
// View: user-to-user blocks — كل حظر سجّله صاحب سيارة على مزوّد.
// ---------------------------------------------------------------------------
const blocksState = { page: 1, pageSize: 25, total: 0, totalPages: 1 };

const BLOCK_REASON_LABEL: Record<string, string> = {
  behavior: 'تعامل غير لائق',
  no_show: 'مش بيحضر في الميعاد',
  price_dispute: 'سعر مختلف عن المتفق',
  quality: 'جودة شغل غير مرضية',
  spam: 'إزعاج أو رسائل متكررة',
  safety: 'خطر على السلامة',
  other: 'سبب آخر',
};

function renderUserBlocks(v: HTMLElement) {
  v.innerHTML = `
    <h1 class="view-title">${ICONS.block} حظر بين المستخدمين</h1>
    <div class="panel">
      <div class="sub">كل حالة حظر سجّلها صاحب سيارة على مزوّد من داخل التطبيق. الحظر يخفي المزوّد من قوائم الطلبات والخريطة والإسناد عند صاحب السيارة وحده، ويُلغى من «المحظورون» في إعداداته.</div>
      <div class="table-wrap"><table>
        <thead><tr>
          <th>صاحب السيارة</th><th>المزوّد المحظور</th><th>الورشة</th><th>السبب</th><th>وقت الحظر</th>
        </tr></thead>
        <tbody id="ub-rows"><tr><td class="muted" colspan="5">جارٍ التحميل…</td></tr></tbody>
      </table></div>
      <div class="pager">
        <button class="secondary" id="ub-prev">${ICONS.chevronL}</button>
        <span class="info" id="ub-pageinfo"></span>
        <button class="secondary" id="ub-next">${ICONS.chevronR}</button>
        <button class="secondary" id="ub-refresh">${ICONS.refresh} تحديث</button>
      </div>
    </div>`;

  (v.querySelector('#ub-prev') as HTMLButtonElement).onclick = () => {
    if (blocksState.page > 1) { blocksState.page--; loadUserBlocks(v); }
  };
  (v.querySelector('#ub-next') as HTMLButtonElement).onclick = () => {
    if (blocksState.page < blocksState.totalPages) { blocksState.page++; loadUserBlocks(v); }
  };
  (v.querySelector('#ub-refresh') as HTMLButtonElement).onclick = () => loadUserBlocks(v);

  loadUserBlocks(v);
}

async function loadUserBlocks(v: HTMLElement) {
  const rows = v.querySelector('#ub-rows') as HTMLElement;
  rows.innerHTML = '<tr><td class="muted" colspan="5">جارٍ التحميل…</td></tr>';
  try {
    const data: any[] = await rpcSilent('admin_list_user_blocks', {
      p_page: blocksState.page,
      p_page_size: blocksState.pageSize,
    });
    blocksState.total = Number(data[0]?.total_count ?? 0);
    blocksState.totalPages = Math.max(1, Math.ceil(blocksState.total / blocksState.pageSize));
    if (!data.length) {
      rows.innerHTML = '<tr><td class="muted" colspan="5">لا حالات حظر بعد</td></tr>';
    } else {
      rows.innerHTML = data
        .map(
          (b) => `<tr>
            <td>${
              b.blocker_id
                ? `<button class="secondary tiny-btn" data-uid="${esc(String(b.blocker_id))}">${esc(b.blocker_name || '—')}</button>`
                : esc(b.blocker_name || '—')
            }<div class="tiny muted" dir="ltr">${esc(b.blocker_phone ?? '')}</div></td>
            <td>${
              b.blocked_id
                ? `<button class="secondary tiny-btn" data-uid="${esc(String(b.blocked_id))}">${esc(b.blocked_name || '—')}</button>`
                : esc(b.blocked_name || '—')
            }<div class="tiny muted" dir="ltr">${esc(b.blocked_phone ?? '')}</div></td>
            <td class="small">${esc(b.workshop_name || '—')}</td>
            <td class="small">${
              b.reason_code
                ? esc(BLOCK_REASON_LABEL[b.reason_code] ?? b.reason_code)
                : '<span class="muted">—</span>'
            }${b.reason_text ? `<div class="tiny muted">${esc(b.reason_text)}</div>` : ''}</td>
            <td class="small muted">${fmt(b.created_at)}</td>
          </tr>`
        )
        .join('');
      rows.querySelectorAll('[data-uid]').forEach((el) => {
        (el as HTMLElement).onclick = () =>
          void openDrawer((el as HTMLElement).dataset.uid!);
      });
    }
    (v.querySelector('#ub-pageinfo') as HTMLElement).textContent =
      `صفحة ${blocksState.page} من ${blocksState.totalPages} — إجمالي ${blocksState.total}`;
  } catch (e: any) {
    rows.innerHTML = `<tr><td class="muted" colspan="5">${esc(e?.message ?? 'خطأ')}</td></tr>`;
  }
}

// ---------------------------------------------------------------------------
// View: frozen accounts + reasons people gave when leaving.
// التجميد فعل ذاتي قابل للعكس، والحذف نهائي — والسبب في الحالتين اختياري
// وبيوصل هنا فقط. «حذف نهائي» يمر بنفس مسار الحذف الذاتي على الخادم.
// ---------------------------------------------------------------------------
const frozenState = { page: 1, pageSize: 25, search: '', total: 0, totalPages: 1 };
const deletionsState = { page: 1, pageSize: 25, total: 0, totalPages: 1 };

const EXIT_REASON_LABEL: Record<string, string> = {
  not_using: 'مش محتاج الخدمة دلوقتي',
  too_expensive: 'الأسعار غالية',
  bad_experience: 'تجربة سيئة مع الخدمة',
  privacy: 'قلق على خصوصية بياناته',
  duplicate: 'عنده حساب تاني',
  other: 'سبب آخر',
};

function renderFrozenAccounts(v: HTMLElement) {
  v.innerHTML = `
    <h1 class="view-title">${ICONS.pause} الحسابات المجمّدة</h1>
    <div class="panel">
      <div class="sub">حسابات جمّدها أصحابها من داخل التطبيق. التجميد مفتوح المدة وقابل للعكس في أي لحظة من صاحبه، ولا يحذف أي بيانات. «حذف نهائي» يمر بنفس مسار الحذف الذاتي على الخادم ويمحو الحساب وكل ما يخصه.</div>
      <div class="toolbar">
        <div class="searchbox">${ICONS.search}<input type="text" id="fz-search" value="${esc(frozenState.search)}" placeholder="بحث بالإسم / الموبايل / الورشة / العنوان…" /></div>
        <button class="secondary" id="fz-refresh">${ICONS.refresh} تحديث</button>
      </div>
      <div class="table-wrap"><table>
        <thead><tr>
          <th>المستخدم</th><th>الدور</th><th>الورشة / العنوان</th><th>سبب التجميد</th><th>تاريخ التجميد</th><th></th>
        </tr></thead>
        <tbody id="fz-rows"><tr><td class="muted" colspan="6">جارٍ التحميل…</td></tr></tbody>
      </table></div>
      <div class="pager">
        <button class="secondary" id="fz-prev">${ICONS.chevronL}</button>
        <span class="info" id="fz-pageinfo"></span>
        <button class="secondary" id="fz-next">${ICONS.chevronR}</button>
      </div>
    </div>

    <div class="panel" style="margin-top:16px">
      <div class="sub">أسباب قالها الناس لحظة الحذف النهائي (ذاتي من التطبيق أو عن طريق الفريق من هنا). سجل للقراءة فقط — الحساب نفسه اتمسح بالفعل.</div>
      <div class="table-wrap"><table>
        <thead><tr>
          <th>المستخدم</th><th>الدور</th><th>السبب</th><th>المصدر</th><th>وقت الحذف</th>
        </tr></thead>
        <tbody id="dl-rows"><tr><td class="muted" colspan="5">جارٍ التحميل…</td></tr></tbody>
      </table></div>
      <div class="pager">
        <button class="secondary" id="dl-prev">${ICONS.chevronL}</button>
        <span class="info" id="dl-pageinfo"></span>
        <button class="secondary" id="dl-next">${ICONS.chevronR}</button>
        <button class="secondary" id="dl-refresh">${ICONS.refresh} تحديث</button>
      </div>
    </div>`;

  const search = v.querySelector('#fz-search') as HTMLInputElement;
  let searchTimer: number | undefined;
  search.oninput = () => {
    window.clearTimeout(searchTimer);
    searchTimer = window.setTimeout(() => {
      frozenState.search = search.value.trim();
      frozenState.page = 1;
      loadFrozenAccounts(v);
    }, 350);
  };

  (v.querySelector('#fz-prev') as HTMLButtonElement).onclick = () => {
    if (frozenState.page > 1) { frozenState.page--; loadFrozenAccounts(v); }
  };
  (v.querySelector('#fz-next') as HTMLButtonElement).onclick = () => {
    if (frozenState.page < frozenState.totalPages) { frozenState.page++; loadFrozenAccounts(v); }
  };
  (v.querySelector('#fz-refresh') as HTMLButtonElement).onclick = () => loadFrozenAccounts(v);
  (v.querySelector('#dl-prev') as HTMLButtonElement).onclick = () => {
    if (deletionsState.page > 1) { deletionsState.page--; loadAccountDeletions(v); }
  };
  (v.querySelector('#dl-next') as HTMLButtonElement).onclick = () => {
    if (deletionsState.page < deletionsState.totalPages) { deletionsState.page++; loadAccountDeletions(v); }
  };
  (v.querySelector('#dl-refresh') as HTMLButtonElement).onclick = () => loadAccountDeletions(v);

  loadFrozenAccounts(v);
  loadAccountDeletions(v);
}

function reasonCell(code: unknown, text: unknown): string {
  const label = typeof code === 'string' && code
    ? esc(EXIT_REASON_LABEL[code] ?? code)
    : '<span class="muted">—</span>';
  const note = typeof text === 'string' && text ? `<div class="tiny muted">${esc(text)}</div>` : '';
  return `<td class="small">${label}${note}</td>`;
}

async function loadFrozenAccounts(v: HTMLElement) {
  const rows = v.querySelector('#fz-rows') as HTMLElement;
  if (!rows) return;
  rows.innerHTML = '<tr><td class="muted" colspan="6">جارٍ التحميل…</td></tr>';
  try {
    const data: any[] = await rpcSilent('admin_list_frozen_accounts', {
      p_page: frozenState.page,
      p_page_size: frozenState.pageSize,
      p_search: frozenState.search || null,
    });
    frozenState.total = Number(data[0]?.total_count ?? 0);
    frozenState.totalPages = Math.max(1, Math.ceil(frozenState.total / frozenState.pageSize));
    if (!data.length) {
      rows.innerHTML = '<tr><td class="muted" colspan="6">لا حسابات مجمّدة حاليًا</td></tr>';
    } else {
      rows.innerHTML = data
        .map(
          (u) => `<tr>
            <td><button class="secondary tiny-btn" data-uid="${esc(String(u.user_id))}">${esc(u.full_name || '—')}</button><div class="tiny muted" dir="ltr">${esc(u.phone_number ?? '')}</div></td>
            <td class="small">${esc(ROLE_LABEL[u.role] ?? u.role ?? '—')}</td>
            <td class="small">${esc(u.workshop_name || u.address || '—')}</td>
            ${reasonCell(u.reason_code, u.reason_text)}
            <td class="small muted">${fmt(u.frozen_at)}</td>
            <td><button class="secondary tiny-btn" data-del="${esc(String(u.user_id))}" data-name="${esc(u.full_name || '')}">${ICONS.trash} حذف نهائي</button></td>
          </tr>`
        )
        .join('');
      rows.querySelectorAll('[data-uid]').forEach((el) => {
        (el as HTMLElement).onclick = () =>
          void openDrawer((el as HTMLElement).dataset.uid!);
      });
      rows.querySelectorAll('[data-del]').forEach((el) => {
        (el as HTMLElement).onclick = async () => {
          const uid = (el as HTMLElement).dataset.del!;
          const name = (el as HTMLElement).dataset.name || 'هذا الحساب';
          if (!window.confirm(
            `حذف حساب «${name}» نهائيًا؟\n\n• هيتشال من auth.users وكل الجداول المرتبطة (طلبات، تقييمات، مركبات…)\n• الحذف لا يمكن التراجع عنه`,
          )) return;
          try {
            await rpcSilent('admin_delete_frozen_account', { p_user_id: uid });
            await loadFrozenAccounts(v);
            await loadAccountDeletions(v);
          } catch (e: any) {
            window.alert(e?.message ?? 'تعذّر الحذف');
          }
        };
      });
    }
    (v.querySelector('#fz-pageinfo') as HTMLElement).textContent =
      `صفحة ${frozenState.page} من ${frozenState.totalPages} — إجمالي ${frozenState.total}`;
  } catch (e: any) {
    rows.innerHTML = `<tr><td class="muted" colspan="6">${esc(e?.message ?? 'خطأ')}</td></tr>`;
  }
}

async function loadAccountDeletions(v: HTMLElement) {
  const rows = v.querySelector('#dl-rows') as HTMLElement;
  if (!rows) return;
  rows.innerHTML = '<tr><td class="muted" colspan="5">جارٍ التحميل…</td></tr>';
  try {
    const data: any[] = await rpcSilent('admin_list_account_deletions', {
      p_page: deletionsState.page,
      p_page_size: deletionsState.pageSize,
    });
    deletionsState.total = Number(data[0]?.total_count ?? 0);
    deletionsState.totalPages = Math.max(1, Math.ceil(deletionsState.total / deletionsState.pageSize));
    if (!data.length) {
      rows.innerHTML = '<tr><td class="muted" colspan="5">لا حالات حذف مسجّلة بعد</td></tr>';
    } else {
      rows.innerHTML = data
        .map(
          (d) => `<tr>
            <td class="small muted" dir="ltr">${esc(String(d.user_id ?? '—'))}</td>
            <td class="small">${esc(ROLE_LABEL[d.role] ?? d.role ?? '—')}</td>
            ${reasonCell(d.reason_code, d.reason_text)}
            <td class="small">${d.source === 'admin' ? 'الفريق' : 'المستخدم نفسه'}</td>
            <td class="small muted">${fmt(d.created_at)}</td>
          </tr>`
        )
        .join('');
    }
    (v.querySelector('#dl-pageinfo') as HTMLElement).textContent =
      `صفحة ${deletionsState.page} من ${deletionsState.totalPages} — إجمالي ${deletionsState.total}`;
  } catch (e: any) {
    rows.innerHTML = `<tr><td class="muted" colspan="5">${esc(e?.message ?? 'خطأ')}</td></tr>`;
  }
}

// ---------------------------------------------------------------------------
// View: support inbox (item 10) — tickets submitted from the app + reply.
// ---------------------------------------------------------------------------
const supportState = { page: 1, pageSize: 25, status: '', search: '', total: 0, totalPages: 1 };
let currentSupportRows: any[] = [];

const SUPPORT_KIND_LABEL: Record<string, string> = {
  complaint: 'شكوى',
  suggestion: 'اقتراح',
  inquiry: 'استفسار',
};

const SUPPORT_STATUS: Record<string, { label: string; cls: string }> = {
  open: { label: 'قيد المراجعة', cls: 'st-pending' },
  replied: { label: 'تم الرد', cls: 'st-completed' },
  closed: { label: 'مغلقة', cls: 'st-cancelled' },
};

function renderSupport(v: HTMLElement) {
  v.innerHTML = `
    <h1 class="view-title">${ICONS.headset} الدعم والشكاوى</h1>
    <div class="panel">
      <div class="sub">تذاكر يرسلها المستخدمون من داخل التطبيق (قبل أو بعد تسجيل الدخول). الرد هنا يظهر لهم في «تذاكراتي».</div>
      <div class="toolbar">
        <div class="searchbox">${ICONS.search}<input type="text" id="s-search" value="${esc(supportState.search)}" placeholder="بحث بالإسم / الموبايل / الموضوع / النص…" /></div>
        <select id="s-status">
          <option value="" ${supportState.status === '' ? 'selected' : ''}>كل الحالات</option>
          ${Object.entries(SUPPORT_STATUS)
            .map(([k, m]) => `<option value="${k}" ${supportState.status === k ? 'selected' : ''}>${esc(m.label)}</option>`)
            .join('')}
        </select>
        <button id="s-apply">بحث</button>
      </div>
      <div class="table-wrap"><table>
        <thead><tr>
          <th>الحالة</th><th>النوع</th><th>الموضوع</th><th>المرسل</th>
          <th>الهاتف</th><th>مرفق</th><th>أُنشئت</th><th>آخر رد</th>
        </tr></thead>
        <tbody id="s-rows"><tr><td class="muted">جارٍ التحميل…</td></tr></tbody>
      </table></div>
      <div class="pager">
        <button class="secondary" id="s-prev">${ICONS.chevronL}</button>
        <span class="info" id="s-pageinfo"></span>
        <button class="secondary" id="s-next">${ICONS.chevronR}</button>
        <button class="secondary" id="s-refresh">${ICONS.refresh} تحديث</button>
      </div>
    </div>`;

  (v.querySelector('#s-apply') as HTMLButtonElement).onclick = () => {
    supportState.search = (v.querySelector('#s-search') as HTMLInputElement).value.trim();
    supportState.status = (v.querySelector('#s-status') as HTMLSelectElement).value;
    supportState.page = 1;
    loadSupport(v);
  };
  (v.querySelector('#s-search') as HTMLInputElement).onkeydown = (ev) => {
    if ((ev as KeyboardEvent).key === 'Enter')
      (v.querySelector('#s-apply') as HTMLButtonElement).click();
  };
  (v.querySelector('#s-prev') as HTMLButtonElement).onclick = () => {
    if (supportState.page > 1) {
      supportState.page--;
      loadSupport(v);
    }
  };
  (v.querySelector('#s-next') as HTMLButtonElement).onclick = () => {
    if (supportState.page < supportState.totalPages) {
      supportState.page++;
      loadSupport(v);
    }
  };
  (v.querySelector('#s-refresh') as HTMLButtonElement).onclick = () => loadSupport(v);

  loadSupport(v);
}

async function loadSupport(v: HTMLElement) {
  const rows = v.querySelector('#s-rows') as HTMLElement;
  rows.innerHTML = '<tr><td class="muted">جارٍ التحميل…</td></tr>';
  try {
    const data: any[] = await rpcSilent('admin_list_support_tickets', {
      p_page: supportState.page,
      p_page_size: supportState.pageSize,
      p_status: supportState.status || null,
      p_search: supportState.search || null,
    });
    supportState.total = Number(data[0]?.total_count ?? 0);
    supportState.totalPages = Math.max(1, Math.ceil(supportState.total / supportState.pageSize));
    currentSupportRows = data;

    if (!data.length) {
      rows.innerHTML = '<tr><td class="muted">لا تذاكر</td></tr>';
    } else {
      rows.innerHTML = data
        .map((t, idx) => {
          const st = SUPPORT_STATUS[t.status] ?? { label: t.status, cls: '' };
          return `<tr data-sidx="${idx}">
            <td><span class="badge ${st.cls}">${esc(st.label)}</span></td>
            <td class="small">${esc(SUPPORT_KIND_LABEL[t.kind] ?? t.kind ?? '—')}</td>
            <td>${esc(t.subject ?? '—')}</td>
            <td>${esc(t.contact_name ?? '—')}<div class="tiny muted">${t.user_id ? 'مسجّل' : 'زائر'}</div></td>
            <td class="small" dir="ltr">${esc(t.contact_phone ?? '—')}</td>
            <td class="small">${t.has_attachment ? '📎' : '<span class="muted">—</span>'}</td>
            <td class="small muted">${fmt(t.created_at)}</td>
            <td class="small muted">${t.replied_at ? fmt(t.replied_at) : '—'}</td>
          </tr>`;
        })
        .join('');
      rows.querySelectorAll('tr[data-sidx]').forEach((tr) => {
        (tr as HTMLElement).onclick = () =>
          void openSupportDrawer(currentSupportRows[Number((tr as HTMLElement).dataset.sidx)], v);
      });
    }
    (v.querySelector('#s-pageinfo') as HTMLElement).textContent =
      `صفحة ${supportState.page} من ${supportState.totalPages} — إجمالي ${supportState.total}`;
  } catch (e: any) {
    rows.innerHTML = `<tr><td class="muted">${esc(e?.message ?? 'خطأ')}</td></tr>`;
  }
}

async function openSupportDrawer(t: any, v: HTMLElement) {
  const overlay = document.getElementById('drawer-overlay') as HTMLElement;
  const drawer = document.getElementById('drawer') as HTMLElement;
  overlay.classList.remove('hidden');
  document.body.style.overflow = 'hidden';
  overlay.onclick = (ev) => {
    if (ev.target === overlay) closeDrawer();
  };
  drawer.innerHTML = '<div class="drawer-body"><span class="muted">جارٍ التحميل…</span></div>';

  let d: any;
  try {
    d = await rpcSilent('admin_get_support_ticket', { p_ticket_id: t.id });
  } catch (e: any) {
    drawer.innerHTML = `<div class="drawer-body"><div class="msg err show">${esc(e?.message ?? 'خطأ')}</div></div>`;
    return;
  }

  const st = SUPPORT_STATUS[d.status] ?? { label: d.status, cls: '' };
  const user = d.user as null | { id: string; full_name?: string; phone_number?: string; role?: string };
  const canReply = d.status !== 'closed';

  drawer.innerHTML = `
    <div class="drawer-head">
      <div>
        <h2>${esc(d.subject ?? 'تذكرة دعم')}</h2>
        <div class="drawer-sub">
          <span class="badge ${st.cls}">${esc(st.label)}</span>
          <span class="badge">${esc(SUPPORT_KIND_LABEL[d.kind] ?? d.kind ?? '—')}</span>
          <code dir="ltr" class="tiny muted">${esc(String(d.id).slice(0, 8))}…</code>
        </div>
      </div>
      <button class="secondary icon-btn" id="drawer-close">${ICONS.x}</button>
    </div>
    <div class="drawer-body">
      <dl class="kv">
        <dt>المرسل</dt><dd>${esc(d.contact_name ?? '—')}${user ? ` · <span class="muted">${esc(ROLE_LABEL[user.role ?? ''] ?? 'حساب مسجّل')}</span> <button class="secondary tiny-btn" data-uid="${esc(String(user.id))}">كشف حسابه</button>` : ' · <span class="muted">زائر</span>'}</dd>
        <dt>الهاتف</dt><dd dir="ltr">${esc(d.contact_phone ?? '—')}</dd>
        <dt>التصنيف</dt><dd>${esc(d.category ?? '—')}</dd>
        <dt>تاريخ الإرسال</dt><dd>${fmt(d.created_at)}</dd>
      </dl>
      <div class="field"><label>نص الرسالة</label><div style="white-space:pre-wrap">${esc(d.body ?? '')}</div></div>
      ${d.attachment_path ? `<div class="field"><label>المرفق</label><button class="secondary" id="st-attach">${ICONS.download} فتح الصورة</button></div>` : ''}
      ${d.reply_body ? `<div class="field"><label>الرد الحالي (${esc(fmt(d.replied_at))})</label><div style="white-space:pre-wrap">${esc(d.reply_body)}</div></div>` : ''}
      <div class="field">
        <label>${canReply ? 'الرد على المستخدم (2–4000 حرف)' : 'التذكرة مغلقة — أعد فتحها للرد'}</label>
        <textarea id="st-reply" maxlength="4000" ${canReply ? '' : 'disabled'}>${esc(d.reply_body ?? '')}</textarea>
      </div>
      <div class="btn-row">
        ${canReply ? `<button id="st-send">${ICONS.headset} إرسال الرد</button>` : ''}
        ${d.status === 'closed' ? `<button class="secondary" id="st-reopen">إعادة فتح</button>` : `<button class="secondary" id="st-close">إغلاق التذكرة</button>`}
      </div>
      <div class="msg info hidden" id="st-msg"></div>
    </div>`;

  (drawer.querySelector('#drawer-close') as HTMLButtonElement).onclick = closeDrawer;

  const supportUserBtn = drawer.querySelector('[data-uid]') as HTMLElement | null;
  if (supportUserBtn) {
    supportUserBtn.onclick = () => void openDrawer(supportUserBtn.dataset.uid!);
  }

  const msgBox = drawer.querySelector('#st-msg') as HTMLElement;
  const setMsg = (text: string) => {
    msgBox.textContent = text;
    msgBox.className = 'msg err show';
    setTimeout(() => msgBox.classList.add('hidden'), 8000);
  };

  const attachBtn = drawer.querySelector('#st-attach') as HTMLButtonElement | null;
  if (attachBtn) {
    attachBtn.onclick = async () => {
      try {
        const { data: signed, error } = await sb.storage
          .from('support-attachments')
          .createSignedUrl(d.attachment_path, 3600);
        if (error || !signed?.signedUrl) throw error ?? new Error('تعذّر إنشاء رابط الصورة');
        window.open(signed.signedUrl, '_blank', 'noopener');
      } catch (e: any) {
        setMsg(e?.message ?? 'تعذّر فتح المرفق');
      }
    };
  }

  const sendBtn = drawer.querySelector('#st-send') as HTMLButtonElement | null;
  if (sendBtn) {
    sendBtn.onclick = async () => {
      const body = (drawer.querySelector('#st-reply') as HTMLTextAreaElement).value.trim();
      if (body.length < 2) {
        setMsg('اكتب نص الرد أولًا');
        return;
      }
      sendBtn.disabled = true;
      try {
        await rpcSilent('admin_reply_support_ticket', { p_ticket_id: d.id, p_reply_body: body });
        closeDrawer();
        loadSupport(v);
      } catch (e: any) {
        sendBtn.disabled = false;
        setMsg(e?.message ?? 'خطأ');
      }
    };
  }

  const closeBtn = drawer.querySelector('#st-close') as HTMLButtonElement | null;
  if (closeBtn) {
    closeBtn.onclick = async () => {
      if (!window.confirm('إغلاق التذكرة؟ لن يمكن الرد عليها بعد ذلك إلا بإعادة فتحها.')) return;
      try {
        await rpcSilent('admin_set_support_status', { p_ticket_id: d.id, p_status: 'closed' });
        closeDrawer();
        loadSupport(v);
      } catch (e: any) {
        setMsg(e?.message ?? 'خطأ');
      }
    };
  }

  const reopenBtn = drawer.querySelector('#st-reopen') as HTMLButtonElement | null;
  if (reopenBtn) {
    reopenBtn.onclick = async () => {
      try {
        await rpcSilent('admin_set_support_status', { p_ticket_id: d.id, p_status: 'open' });
        closeDrawer();
        loadSupport(v);
      } catch (e: any) {
        setMsg(e?.message ?? 'خطأ');
      }
    };
  }
}

// ---------------------------------------------------------------------------
// View: client events — what the app reports about the user's experience:
// slow calls, 5xx, unexpected sign-outs, framework errors.
// ---------------------------------------------------------------------------
const CLIENT_EVENT_KIND: Record<string, string> = {
  page: 'صفحة',
  request: 'طلب شبكة',
  auth: 'الجلسة',
  error: 'خطأ تطبيق',
};

const CLIENT_EVENT_SEVERITY: Record<string, { label: string; cls: string }> = {
  error: { label: 'خطأ', cls: 'st-cancelled' },
  warn: { label: 'تحذير', cls: 'st-pending' },
  info: { label: 'معلومة', cls: 'st-completed' },
};

const clientEventsState = {
  days: 7,
  kind: '',
  severity: '',
  search: '',
  page: 1,
  pageSize: 30,
  total: 0,
  totalPages: 1,
};
let currentClientEventRows: any[] = [];
let clientEventsTimer: number | null = null;

function renderClientEvents(v: HTMLElement) {
  v.innerHTML = `
    <h1 class="view-title">${ICONS.activity} أحداث التطبيق</h1>
    <div class="panel">
      <div class="sub">كل ما يرسله التطبيق عن تجربة المستخدم: طلبات بطيئة، أعطال 5xx، خروج غير مقصود من الجلسة، وأخطاء داخلية — يُحدَّث تلقائيًا كل دقيقة، ويُحذف تلقائيًا بعد 30 يومًا.</div>
      <div class="cards" id="ce-cards"><span class="muted">جارٍ التحميل…</span></div>
    </div>
    <div class="panel">
      <h2>${ICONS.chart} أكثر المشاكل تكرارًا</h2>
      <div id="ce-top"><span class="muted">جارٍ التحميل…</span></div>
    </div>
    <div class="panel">
      <h2>${ICONS.clipboard} سجل الأحداث</h2>
      <div class="toolbar">
        <div class="searchbox">${ICONS.search}<input type="text" id="ce-search" value="${esc(clientEventsState.search)}" placeholder="بحث بالتوقيع / اسم المستخدم / الهاتف…" /></div>
        <select id="ce-days">
          ${[1, 7, 30]
            .map((d) => `<option value="${d}" ${clientEventsState.days === d ? 'selected' : ''}>آخر ${d} ${d === 1 ? 'يوم' : 'أيام'}</option>`)
            .join('')}
        </select>
        <select id="ce-kind">
          <option value="" ${clientEventsState.kind === '' ? 'selected' : ''}>كل الأنواع</option>
          ${Object.entries(CLIENT_EVENT_KIND)
            .map(([k, label]) => `<option value="${k}" ${clientEventsState.kind === k ? 'selected' : ''}>${esc(label)}</option>`)
            .join('')}
        </select>
        <select id="ce-severity">
          <option value="" ${clientEventsState.severity === '' ? 'selected' : ''}>كل الخطورة</option>
          ${Object.entries(CLIENT_EVENT_SEVERITY)
            .map(([k, m]) => `<option value="${k}" ${clientEventsState.severity === k ? 'selected' : ''}>${esc(m.label)}</option>`)
            .join('')}
        </select>
        <button id="ce-apply">بحث</button>
      </div>
      <div class="table-wrap"><table>
        <thead><tr>
          <th>الوقت</th><th>النوع</th><th>التوقيع</th><th>الخطورة</th>
          <th>مرات</th><th>الزمن/الحالة</th><th>المستخدم</th><th>الإصدار</th>
        </tr></thead>
        <tbody id="ce-rows"><tr><td class="muted">جارٍ التحميل…</td></tr></tbody>
      </table></div>
      <div class="pager">
        <button class="secondary" id="ce-prev">${ICONS.chevronL}</button>
        <span class="info" id="ce-pageinfo"></span>
        <button class="secondary" id="ce-next">${ICONS.chevronR}</button>
        <button class="secondary" id="ce-refresh">${ICONS.refresh} تحديث</button>
      </div>
    </div>`;

  (v.querySelector('#ce-apply') as HTMLButtonElement).onclick = () => {
    clientEventsState.search = (v.querySelector('#ce-search') as HTMLInputElement).value.trim();
    clientEventsState.days = Number((v.querySelector('#ce-days') as HTMLSelectElement).value) || 7;
    clientEventsState.kind = (v.querySelector('#ce-kind') as HTMLSelectElement).value;
    clientEventsState.severity = (v.querySelector('#ce-severity') as HTMLSelectElement).value;
    clientEventsState.page = 1;
    void loadClientEvents(v);
  };
  (v.querySelector('#ce-search') as HTMLInputElement).onkeydown = (ev) => {
    if ((ev as KeyboardEvent).key === 'Enter')
      (v.querySelector('#ce-apply') as HTMLButtonElement).click();
  };
  (v.querySelector('#ce-prev') as HTMLButtonElement).onclick = () => {
    if (clientEventsState.page > 1) {
      clientEventsState.page--;
      void loadClientEvents(v);
    }
  };
  (v.querySelector('#ce-next') as HTMLButtonElement).onclick = () => {
    if (clientEventsState.page < clientEventsState.totalPages) {
      clientEventsState.page++;
      void loadClientEvents(v);
    }
  };
  (v.querySelector('#ce-refresh') as HTMLButtonElement).onclick = () => {
    void loadClientEvents(v);
    void loadClientEventsOverview(v);
  };

  // تحديث تلقائي كل دقيقة أثناء فتح الصفحة فقط — الشغّال بيحب يشوف
  // المشكلة تنزل بتحدّث نفسها قبل ما يفتحها هو.
  if (clientEventsTimer) window.clearInterval(clientEventsTimer);
  clientEventsTimer = window.setInterval(() => {
    if (!v.classList.contains('hidden')) {
      void loadClientEventsOverview(v);
      void loadClientEvents(v);
    }
  }, 60000);

  void loadClientEventsOverview(v);
  void loadClientEvents(v);
}

async function loadClientEventsOverview(v: HTMLElement) {
  const cards = v.querySelector('#ce-cards') as HTMLElement;
  const top = v.querySelector('#ce-top') as HTMLElement;
  try {
    const o: any = await rpcSilent('admin_client_events_overview', { p_days: clientEventsState.days });
    const s = o?.stats ?? {};
    const card = (val: any, label: string) =>
      `<div class="card"><div class="v">${esc(val ?? 0)}</div><div class="k">${esc(label)}</div></div>`;
    cards.innerHTML = [
      card(s.events, 'إجمالي الأحداث'),
      card(s.errors, 'أحداث خطأ'),
      card(s.warns, 'تحذيرات'),
      card(s.users, 'مستخدمون متأثرون'),
      card(s.auth_events, 'أحداث جلسة'),
      card(s.slow, 'طلبات/شاشات بطيئة'),
    ].join('');

    const rows: any[] = Array.isArray(o?.top) ? o.top : [];
    if (!rows.length) {
      top.innerHTML = '<span class="muted">لا أحداث في هذه الفترة — لا شيء يُقلق.</span>';
      return;
    }
    top.innerHTML = `
      <div class="table-wrap"><table>
        <thead><tr><th>التوقيع</th><th>النوع</th><th>الخطورة</th><th>مرات</th><th>مستخدمون</th><th>آخر ظهور</th></tr></thead>
        <tbody>
          ${rows
            .map((r) => {
              const sev = CLIENT_EVENT_SEVERITY[r.severity] ?? { label: r.severity, cls: '' };
              return `<tr>
                <td dir="ltr" class="small"><code>${esc(r.name)}</code></td>
                <td class="small">${esc(CLIENT_EVENT_KIND[r.kind] ?? r.kind ?? '—')}</td>
                <td><span class="badge ${sev.cls}">${esc(sev.label)}</span></td>
                <td>${esc(r.events ?? 0)}</td>
                <td>${esc(r.users ?? 0)}</td>
                <td class="small muted">${fmt(r.last_seen)}</td>
              </tr>`;
            })
            .join('')}
        </tbody>
      </table></div>`;
  } catch (e: any) {
    cards.innerHTML = `<span class="muted">${esc(e?.message ?? 'خطأ')}</span>`;
    top.innerHTML = `<span class="muted">${esc(e?.message ?? 'خطأ')}</span>`;
  }
}

async function loadClientEvents(v: HTMLElement) {
  const rows = v.querySelector('#ce-rows') as HTMLElement;
  rows.innerHTML = '<tr><td class="muted">جارٍ التحميل…</td></tr>';
  try {
    const data: any[] = await rpcSilent('admin_client_events', {
      p_days: clientEventsState.days,
      p_kind: clientEventsState.kind || null,
      p_severity: clientEventsState.severity || null,
      p_search: clientEventsState.search || null,
      p_page: clientEventsState.page,
      p_page_size: clientEventsState.pageSize,
    });
    clientEventsState.total = Number(data[0]?.total_count ?? 0);
    clientEventsState.totalPages = Math.max(
      1,
      Math.ceil(clientEventsState.total / clientEventsState.pageSize)
    );
    currentClientEventRows = data;

    if (!data.length) {
      rows.innerHTML = '<tr><td class="muted">لا أحداث</td></tr>';
    } else {
      rows.innerHTML = data
        .map((e, idx) => {
          const sev = CLIENT_EVENT_SEVERITY[e.severity] ?? { label: e.severity, cls: '' };
          const timing =
            e.duration_ms != null
              ? `${(Number(e.duration_ms) / 1000).toFixed(1)} ث`
              : e.http_status != null
                ? `HTTP ${e.http_status}`
                : '—';
          return `<tr data-ceidx="${idx}" style="cursor:pointer">
            <td class="small muted">${fmt(e.created_at)}</td>
            <td class="small">${esc(CLIENT_EVENT_KIND[e.kind] ?? e.kind ?? '—')}</td>
            <td dir="ltr" class="small"><code>${esc(e.name ?? '—')}</code></td>
            <td><span class="badge ${sev.cls}">${esc(sev.label)}</span></td>
            <td>${esc(e.occurrences ?? 1)}</td>
            <td class="small">${esc(timing)}</td>
            <td class="small">${esc(e.user_name ?? '—')}</td>
            <td class="small muted">${esc([e.app_version, e.platform].filter(Boolean).join(' · ') || '—')}</td>
          </tr>`;
        })
        .join('');
      rows.querySelectorAll('tr[data-ceidx]').forEach((tr) => {
        (tr as HTMLElement).onclick = () =>
          openClientEventDrawer(
            currentClientEventRows[Number((tr as HTMLElement).dataset.ceidx)]
          );
      });
    }
    (v.querySelector('#ce-pageinfo') as HTMLElement).textContent =
      `صفحة ${clientEventsState.page} من ${clientEventsState.totalPages} — إجمالي ${clientEventsState.total}`;
  } catch (e: any) {
    rows.innerHTML = `<tr><td class="muted">${esc(e?.message ?? 'خطأ')}</td></tr>`;
  }
}

function openClientEventDrawer(e: any) {
  const overlay = document.getElementById('drawer-overlay') as HTMLElement;
  const drawer = document.getElementById('drawer') as HTMLElement;
  overlay.classList.remove('hidden');
  document.body.style.overflow = 'hidden';
  overlay.onclick = (ev) => {
    if (ev.target === overlay) closeDrawer();
  };

  const sev = CLIENT_EVENT_SEVERITY[e.severity] ?? { label: e.severity, cls: '' };
  const detail = JSON.stringify(e.detail ?? {}, null, 2);
  drawer.innerHTML = `
    <div class="drawer-head">
      <div>
        <h2 dir="ltr" style="font-size:16px">${esc(e.name ?? '—')}</h2>
        <div class="drawer-sub">
          <span class="badge ${sev.cls}">${esc(sev.label)}</span>
          <span class="badge">${esc(CLIENT_EVENT_KIND[e.kind] ?? e.kind ?? '—')}</span>
          <code dir="ltr" class="tiny muted">${esc(String(e.id).slice(0, 8))}…</code>
        </div>
      </div>
      <button class="secondary icon-btn" id="drawer-close">${ICONS.x}</button>
    </div>
    <div class="drawer-body">
      <dl class="kv">
        <dt>الوقت</dt><dd>${fmt(e.created_at)}</dd>
        <dt>عدد التكرار</dt><dd>${esc(e.occurrences ?? 1)}</dd>
        <dt>الزمن</dt><dd>${e.duration_ms != null ? esc(`${(Number(e.duration_ms) / 1000).toFixed(1)} ثانية`) : '—'}</dd>
        <dt>حالة HTTP</dt><dd dir="ltr">${e.http_status != null ? esc(e.http_status) : '—'}</dd>
        <dt>المستخدم</dt><dd>${e.user_id ? `${esc(e.user_name ?? '—')} · <span class="muted">${esc(ROLE_LABEL[e.user_role ?? ''] ?? 'حساب مسجّل')}</span> <button class="secondary tiny-btn" data-uid="${esc(String(e.user_id))}">كشف حسابه</button>` : '<span class="muted">—</span>'}</dd>
        <dt>الهاتف</dt><dd dir="ltr">${esc(e.user_phone ?? '—')}</dd>
        <dt>الجهاز</dt><dd>${esc([e.app_version, e.platform, e.mode].filter(Boolean).join(' · ') || '—')}</dd>
      </dl>
      <h3 class="muted">التفاصيل التقنية</h3>
      <pre dir="ltr" class="small" style="background:var(--bg2);border:1px solid var(--line);border-radius:10px;padding:12px;overflow:auto;white-space:pre-wrap">${esc(detail)}</pre>
    </div>`;

  (drawer.querySelector('#drawer-close') as HTMLButtonElement).onclick = closeDrawer;
  const userBtn = drawer.querySelector('button[data-uid]') as HTMLButtonElement | null;
  if (userBtn) {
    userBtn.onclick = () => {
      closeDrawer();
      openDrawer(String(userBtn.dataset.uid));
    };
  }
}

// ---------------------------------------------------------------------------
// View: messages (targeted custom broadcast composer).
// ---------------------------------------------------------------------------
type PickerUser = { id: string; name: string; phone: string; role: string };
const selectedUsers = new Map<string, PickerUser>();

function userChipsHtml() {
  return Array.from(selectedUsers.values())
    .map(
      (u) =>
        `<span class="chip">${esc(u.name || u.phone)}<button data-unpick="${esc(u.id)}" title="إزالة">${ICONS.x}</button></span>`
    )
    .join('');
}

async function renderMessages(v: HTMLElement) {
  v.innerHTML = `
    <h1 class="view-title">${ICONS.bell} الرسائل والإشعارات</h1>
    <div class="panel">
      <h2>${ICONS.bell} رسالة مخصصة</h2>
      <div class="sub">
        نفس نظام إشعارات التطبيق الحالي (type=broadcast): الرسالة تتسجل في شاشة
        الإشعارات عند كل مستخدم وبيوصل FCM push فوري لكل جهاز محدد. المستخدمون
        المنضمون من غير profile (زي حساب الأدمن) بيتم تخطيهم تلقائيًا.
      </div>
      <div class="msg info hidden" id="m-msg"></div>

      <div class="field">
        <label>المستلمون</label>
        <select id="rcpt-mode">
          <option value="all">الجميع (كل المستخدمين)</option>
          <option value="car_owner">أصحاب السيارات فقط</option>
          <option value="provider">مقدمو الخدمة فقط</option>
          <option value="custom">مستخدمون محددون (اختيار يدوي)</option>
        </select>
      </div>

      <div id="picker" class="hidden">
        <div class="toolbar">
          <div class="searchbox">${ICONS.search}<input type="text" id="pk-search" placeholder="بحث بالإسم / الموبايل / الإيميل…" /></div>
          <button class="secondary" id="pk-search-btn">بحث</button>
        </div>
        <div id="pk-results" class="picker-list"><span class="muted">ابحث واختار…</span></div>
        <div id="pk-selected" class="chips"></div>
      </div>

      <div class="field"><label>العنوان (حتى 100 حرف)</label><input type="text" id="m-title" maxlength="100" /></div>
      <div class="field"><label>النص (حتى 400 حرف)</label><textarea id="m-body" maxlength="400"></textarea></div>
      <div class="field">
        <label>وجهة الضغط (اختياري): "home" = شاشة الرئيسية، أو رابط http/https خارجي، فاضي = صفحة الإشعارات</label>
        <input type="text" id="m-link" dir="ltr" maxlength="500" />
      </div>
      <div class="btn-row"><button id="m-send">${ICONS.bell} إرسال الرسالة</button></div>
    </div>`;

  const msgBox = v.querySelector('#m-msg') as HTMLElement;
  const setMsg = (text: string, kind: 'err' | 'info' = 'err') => {
    msgBox.textContent = text;
    msgBox.className = `msg ${kind} show`;
    setTimeout(() => msgBox.classList.add('hidden'), 8000);
  };

  const modeSel = v.querySelector('#rcpt-mode') as HTMLSelectElement;
  const picker = v.querySelector('#picker') as HTMLElement;

  modeSel.onchange = () => {
    if (modeSel.value === 'custom') picker.classList.remove('hidden');
    else picker.classList.add('hidden');
  };

  // ---- manual picker --------------------------------------------------------
  const searchBtn = v.querySelector('#pk-search-btn') as HTMLButtonElement;
  const searchInput = v.querySelector('#pk-search') as HTMLInputElement;
  const resultsBox = v.querySelector('#pk-results') as HTMLElement;
  const chipsBox = v.querySelector('#pk-selected') as HTMLElement;

  const renderChips = () => {
    chipsBox.innerHTML = userChipsHtml();
  };

  const loadPicker = async () => {
    const q = searchInput.value.trim();
    resultsBox.innerHTML = '<span class="muted">جارٍ البحث…</span>';
    try {
      const rows: any[] = await rpcSilent('admin_list_users', {
        p_page: 1, p_page_size: 20, p_search: q || null, p_role: null,
      });
      if (!rows.length) {
        resultsBox.innerHTML = '<span class="muted">لا نتائج</span>';
        return;
      }
      resultsBox.innerHTML = rows
        .map(
          (u) => `<label class="picker-item">
            <input type="checkbox" data-pu="${esc(u.user_id)}" data-name="${esc(u.full_name ?? '')}" data-phone="${esc(u.phone_number ?? '')}" data-role="${esc(u.role ?? '')}" ${selectedUsers.has(u.user_id) ? 'checked' : ''} />
            <span>${esc(u.full_name ?? '—')}</span>
            <span dir="ltr" class="muted small">${esc(u.phone_number ?? '')}</span>
            <span class="badge ${u.role === 'provider' ? 'provider' : 'owner'}">${esc(ROLE_LABEL[u.role] ?? u.role)}</span>
            ${u.banned ? '<span class="badge st-rejected">محظور</span>' : ''}
          </label>`
        )
        .join('');
    } catch (e: any) {
      resultsBox.innerHTML = `<span class="muted">${esc(e?.message ?? 'خطأ')}</span>`;
    }
  };

  searchBtn.onclick = loadPicker;
  searchInput.onkeydown = (ev) => {
    if ((ev as KeyboardEvent).key === 'Enter') loadPicker();
  };

  resultsBox.onchange = (ev) => {
    const input = ev.target as HTMLInputElement;
    if (!input?.dataset?.pu) return;
    if (input.checked) {
      selectedUsers.set(input.dataset.pu, {
        id: input.dataset.pu,
        name: input.dataset.name ?? '',
        phone: input.dataset.phone ?? '',
        role: input.dataset.role ?? '',
      });
    } else {
      selectedUsers.delete(input.dataset.pu);
    }
    renderChips();
  };

  chipsBox.onclick = (ev) => {
    const btn = (ev.target as HTMLElement).closest('[data-unpick]') as HTMLElement | null;
    if (!btn) return;
    selectedUsers.delete(btn.dataset.unpick!);
    renderChips();
  };

  // ---- send -----------------------------------------------------------------
  const sendBtn = v.querySelector('#m-send') as HTMLButtonElement;
  sendBtn.onclick = async () => {
    sendBtn.disabled = true;
    try {
      // 1) resolve recipients
      let ids: string[] = [];
      if (modeSel.value === 'custom') {
        ids = Array.from(selectedUsers.keys());
        if (!ids.length) throw new Error('اختار مستخدمًا واحدًا على الأقل');
      } else {
        const rows: any[] = await rpcSilent('admin_export_users', {
          p_search: null,
          p_role: modeSel.value === 'all' ? null : modeSel.value,
        });
        ids = rows.map((r) => r.user_id).filter(Boolean);
        if (!ids.length) throw new Error('لا مستخدمين في الفئة المختارة');
      }

      // 2) confirm summary
      const title = (v.querySelector('#m-title') as HTMLInputElement).value.trim();
      const bodyText = (v.querySelector('#m-body') as HTMLTextAreaElement).value.trim();
      if (!window.confirm(
        `تأكيد الإرسال؟\nالمستلمون: ${ids.length}\nالعنوان: ${title}\nالنص: ${bodyText}`
      )) {
        sendBtn.disabled = false;
        return;
      }

      const link = (v.querySelector('#m-link') as HTMLInputElement).value.trim();
      const inserted: number = await rpcSilent('admin_send_targeted_messages', {
        p_user_ids: ids,
        p_title: title,
        p_body: bodyText,
        p_deep_link: link || null,
      });
      window.alert(`تم إرسال الرسالة لـ ${inserted} مستخدم (تخطي غير المنضمين للفئة). العملية اتسجلت في سجل الأدمن.`);
      setMsg(`تم إرسال الرسالة لـ ${inserted} مستخدم.`, 'info');
    } catch (e: any) {
      setMsg(e?.message ?? 'خطأ في الإرسال');
    }
    sendBtn.disabled = false;
  };
}

// ---------------------------------------------------------------------------
// View: exports.
// ---------------------------------------------------------------------------
function renderExports(v: HTMLElement) {
  v.innerHTML = `
    <h1 class="view-title">${ICONS.download} التصدير</h1>
    <div class="panel">
      <h2>${ICONS.users} المستخدمون</h2>
      <div class="sub">تصدير كل الحسابات (أو الفلترة الحالية لصفحة المستخدمين لو فعّلت الخيار تحت). كل عملية تصدير بتتسجل في سجل المؤسسة.</div>
      <div class="row-check">
        <label><input type="checkbox" id="use-filters" /> استخدم فلترة المستخدمين الحالية (بحث/نوع)</label>
        <div class="muted small" id="filters-hint"></div>
      </div>
      <div class="btn-row">
        <button id="exp-csv">${ICONS.download} تصدير CSV</button>
        <button class="secondary" id="exp-json">${ICONS.download} تصدير JSON</button>
      </div>
    </div>
    <div class="panel">
      <h2>${ICONS.clipboard} الطلبات</h2>
      <div class="sub">تصدير الطلبات (بدون فلترة أو حسب فلترة صفحة الطلبات الحالية). كل تصدير متسجل في سجل المؤسسة.</div>
      <div class="row-check">
        <label><input type="checkbox" id="use-o-filters" /> استخدم فلترة الطلبات الحالية (حالة/بحث)</label>
        <div class="muted small" id="o-filters-hint"></div>
      </div>
      <div class="btn-row">
        <button id="o-exp-csv">${ICONS.download} تصدير الطلبات CSV</button>
        <button class="secondary" id="o-exp-json">${ICONS.download} تصدير الطلبات JSON</button>
      </div>
    </div>`;

  const hint = v.querySelector('#filters-hint') as HTMLElement;
  hint.textContent = listState.search
    ? `الفلاتر الحالية: بحث="${listState.search}"${listState.role ? ' · نوع=' + (ROLE_LABEL[listState.role] ?? listState.role) : ''}`
    : 'الفلاتر الحالية: بدون فلترة (الكل)';

  (v.querySelector('#exp-csv') as HTMLButtonElement).onclick = () =>
    doExport(v, 'csv');
  (v.querySelector('#exp-json') as HTMLButtonElement).onclick = () =>
    doExport(v, 'json');

  (v.querySelector('#use-filters') as HTMLInputElement).onchange = () => {
    hint.textContent = (v.querySelector('#use-filters') as HTMLInputElement).checked
      ? listState.search
        ? `الفلاتر الحالية: بحث="${listState.search}"${listState.role ? ' · نوع=' + (ROLE_LABEL[listState.role] ?? listState.role) : ''}`
        : 'الفلاتر الحالية: بدون فلترة (الكل)'
      : 'بدون فلترة (الكل)';
  };

  // ---- orders export ---------------------------------------------------------
  const oHint = v.querySelector('#o-filters-hint') as HTMLElement;
  const setOHint = () => {
    oHint.textContent = (v.querySelector('#use-o-filters') as HTMLInputElement).checked
      ? `الفلاتر الحالية: ${(ordersState.status ? ORDER_STATUS[ordersState.status]?.label + ' · ' : '')}${(ordersState.search ? 'بحث="' + ordersState.search + '"' : (ordersState.status ? '' : 'الكل'))}`
      : 'بدون فلترة (الكل)';
  };
  setOHint();
  (v.querySelector('#use-o-filters') as HTMLInputElement).onchange = setOHint as any;

  (v.querySelector('#o-exp-csv') as HTMLButtonElement).onclick = () =>
    doOrderExport(v, 'csv');
  (v.querySelector('#o-exp-json') as HTMLButtonElement).onclick = () =>
    doOrderExport(v, 'json');
}

async function doOrderExport(v: HTMLElement, format: 'csv' | 'json') {
  const csvBtn = v.querySelector('#o-exp-csv') as HTMLButtonElement;
  const jsonBtn = v.querySelector('#o-exp-json') as HTMLButtonElement;
  const btn = format === 'csv' ? csvBtn : jsonBtn;
  const orig = btn.textContent;
  btn.disabled = true;
  btn.textContent = 'جارٍ التصدير…';
  try {
    const useFilters = (v.querySelector('#use-o-filters') as HTMLInputElement).checked;
    const rows: any[] = await rpcSilent('admin_export_orders', {
      p_status: useFilters ? ordersState.status || null : null,
      p_search: useFilters ? ordersState.search || null : null,
    });
    const headers = [
      'id', 'service', 'status', 'offered_price', 'currency', 'owner_name',
      'provider_name', 'owner_phone', 'car_title', 'address_text', 'eta_minutes',
      'notes', 'provider_notes', 'attachments_count', 'provider_attachments_count',
      'share_phone', 'created_at', 'updated_at',
    ];
    if (format === 'csv') {
      const csv = [
        headers.join(','),
        ...rows.map((r) =>
          headers
            .map((h) => {
              let val = r[h] ?? '';
              if (val instanceof Date) val = val.toISOString();
              const s = String(val);
              return /[",\n]/.test(s) ? `"${s.replaceAll('"', '""')}"` : s;
            })
            .join(',')
        ),
      ].join('\n');
      downloadBlob(csv, 'text/csv;charset=utf-8', 'csv', rows.length, 'mahwar_orders');
    } else {
      downloadBlob(JSON.stringify(rows, null, 2), 'application/json', 'json', rows.length, 'mahwar_orders');
    }
  } catch (e: any) {
    window.alert(e?.message ?? 'خطأ في التصدير');
  }
  btn.disabled = false;
  btn.textContent = orig;
}

async function fetchExportRows(useFilters: boolean): Promise<any[]> {
  const verifiedOnly = useFilters && listState.role === 'verified';
  const rows: any[] = await rpcSilent('admin_export_users', {
    p_search: useFilters ? listState.search || null : null,
    // فلتر «الموثّقين» عميل فقط: يُصدَّر من مزوّدي الخدمة ثم يُفلتر بالتاريخ.
    p_role: useFilters ? (verifiedOnly ? 'provider' : listState.role || null) : null,
  });
  return verifiedOnly ? rows.filter(isVerifiedUser) : rows;
}

function downloadBlob(content: string, mime: string, ext: string, count: number, prefix = 'mahwar_users') {
  const blob = new Blob(['\ufeff', content], { type: mime });
  const a = document.createElement('a');
  a.href = URL.createObjectURL(blob);
  a.download = `${prefix}_${new Date().toISOString().slice(0, 10)}.${ext}`;
  a.click();
  URL.revokeObjectURL(a.href);
  window.alert(`تم تصدير ${count} صف. العملية متسجلة في سجل المؤسسة.`);
}

async function doExport(
  v: HTMLElement,
  format: 'csv' | 'json' | null,
  resetLock = false
) {
  const csvBtn = v.querySelector('#exp-csv') as HTMLButtonElement | null;
  const jsonBtn = v.querySelector('#exp-json') as HTMLButtonElement | null;
  if (resetLock || !format) return;
  const btn = format === 'csv' ? csvBtn! : jsonBtn!;
  const orig = btn.textContent;
  btn.disabled = true;
  btn.textContent = 'جارٍ التصدير…';
  try {
    const useFilters = (v.querySelector('#use-filters') as HTMLInputElement).checked;
    const rows = await fetchExportRows(useFilters);

    if (format === 'csv') {
    const headers = [
      'user_id', 'full_name', 'phone_number', 'email', 'national_id', 'role', 'workshop_name',
      'is_online', 'phone_verified', 'banned', 'orders_as_owner', 'orders_as_provider', 'created_at',
    ];
      const csv = [
        headers.join(','),
        ...rows.map((r) =>
          headers
            .map((h) => {
              let val = r[h] ?? '';
              if (val instanceof Date) val = val.toISOString();
              const s = String(val);
              return /[",\n]/.test(s) ? `"${s.replaceAll('"', '""')}"` : s;
            })
            .join(',')
        ),
      ].join('\n');
      downloadBlob(csv, 'text/csv;charset=utf-8', 'csv', rows.length);
    } else {
      downloadBlob(JSON.stringify(rows, null, 2), 'application/json', 'json', rows.length);
    }
  } catch (e: any) {
    window.alert(e?.message ?? 'خطأ في التصدير');
  }
  btn.disabled = false;
  btn.textContent = orig;
}

// ---------------------------------------------------------------------------
// View: تقارير الأسبوع (Gemini). التقرير يترشّح فقط — القرار (حظر/تحذير) بشري.
// ---------------------------------------------------------------------------
const aiReportsState = { page: 1, pageSize: 20, total: 0, totalPages: 1, days: 7 };

const AI_STATUS: Record<string, { label: string; cls: string }> = {
  running: { label: 'قيد التشغيل', cls: 'st-pending' },
  done: { label: 'مكتمل', cls: 'st-completed' },
  failed: { label: 'فشل', cls: 'st-rejected' },
};

const RISK_LABEL: Record<string, string> = { low: 'منخفض', medium: 'متوسط', high: 'مرتفع' };

const listHtml = (items: unknown, empty = 'لا يوجد') => {
  const arr = Array.isArray(items) ? items.filter((x) => String(x ?? '').trim()) : [];
  return arr.length
    ? `<ul class="bullets">${arr.map((x) => `<li>${esc(x)}</li>`).join('')}</ul>`
    : `<div class="muted small">${empty}</div>`;
};

async function fnErrorMessage(err: any): Promise<string> {
  try {
    const ctx = err?.context;
    if (ctx && typeof ctx.json === 'function') {
      const body = await ctx.json();
      const msg = body?.error ?? body?.message;
      if (msg) return String(msg);
    }
  } catch {
    /* body غير JSON */
  }
  return err?.message ?? 'خطأ';
}

function renderAiReports(v: HTMLElement) {
  v.innerHTML = `
    <h1 class="view-title">${ICONS.star} تقارير الأسبوع</h1>
    <div class="panel">
      <h2>${ICONS.refresh} تشغيل تقرير جديد</h2>
      <div class="sub">
        بيتم تصدير نشاط كل المستخدمين + البلاغات/التذاكر + الطلبات في الفترة كملفات CSV،
        والذكاء الاصطناعي يقراها ويرجع ملخص وحالة الاستخدام ومين أكتر الناس بيشتكي منهم
        ومين أكتر واحد بيقدّم بلاغات وترشيحات لمراجعة الحسابات. النتيجة <b>ترشيحات فقط</b> —
        الحظر أو التحذير قرارك إنت من تبويب النشاط/المستخدم.
      </div>
      <div class="toolbar">
        <select id="ai-days">
          ${[7, 14, 30].map((d) => `<option value="${d}" ${aiReportsState.days === d ? 'selected' : ''}>آخر ${d} يوم</option>`).join('')}
        </select>
        <button id="ai-run">${ICONS.star} تشغيل التقرير الآن</button>
        <span class="muted small" id="ai-run-hint">التشغيل اليدوي بياخد من دقيقة إلى ٣ دقايق تقريبًا.</span>
      </div>
    </div>

    <div class="panel">
      <h2>${ICONS.clipboard} التقارير السابقة</h2>
      <div class="table-wrap"><table>
        <thead><tr>
          <th>الفترة</th><th>الحالة</th><th>المستخدمون</th><th>الشكاوى</th><th>الطلبات</th>
          <th>الملخص</th><th>أُنشئ في</th>
        </tr></thead>
        <tbody id="ai-rows"><tr><td class="muted">جارٍ التحميل…</td></tr></tbody>
      </table></div>
      <div class="pager">
        <button class="secondary" id="ai-prev">${ICONS.chevronL}</button>
        <span class="info" id="ai-pageinfo"></span>
        <button class="secondary" id="ai-next">${ICONS.chevronR}</button>
      </div>
    </div>`;

  (v.querySelector('#ai-days') as HTMLSelectElement).onchange = (ev) => {
    aiReportsState.days = Number((ev.target as HTMLSelectElement).value);
  };
  (v.querySelector('#ai-run') as HTMLButtonElement).onclick = () => void runAiReport(v);
  (v.querySelector('#ai-prev') as HTMLButtonElement).onclick = () => {
    if (aiReportsState.page > 1) {
      aiReportsState.page--;
      loadAiReports(v);
    }
  };
  (v.querySelector('#ai-next') as HTMLButtonElement).onclick = () => {
    if (aiReportsState.page < aiReportsState.totalPages) {
      aiReportsState.page++;
      loadAiReports(v);
    }
  };

  loadAiReports(v);
}

async function loadAiReports(v: HTMLElement) {
  const rows = v.querySelector('#ai-rows') as HTMLElement;
  if (!rows) return;
  try {
    const data: any[] = await rpcSilent('admin_list_ai_reports', {
      p_page: aiReportsState.page,
      p_page_size: aiReportsState.pageSize,
    });
    aiReportsState.total = num(data[0]?.total_count);
    aiReportsState.totalPages = Math.max(
      1,
      Math.ceil(aiReportsState.total / aiReportsState.pageSize)
    );

    const anyRunning = data.some((r) => r.status === 'running');
    const runBtn = v.querySelector('#ai-run') as HTMLButtonElement | null;
    if (runBtn) runBtn.disabled = anyRunning;
    const hint = v.querySelector('#ai-run-hint') as HTMLElement | null;
    if (hint) {
      hint.textContent = anyRunning
        ? 'فيه تقرير شغّال دلوقتي — الصفحة بتتحدث لوحدها لحد ما يخلص.'
        : 'التشغيل اليدوي بياخد من دقيقة إلى ٣ دقايق تقريبًا.';
    }

    if (!data.length) {
      rows.innerHTML = '<tr><td class="muted">لا تقارير بعد</td></tr>';
    } else {
      rows.innerHTML = data
        .map((r) => {
          const st = AI_STATUS[r.status] ?? { label: r.status, cls: '' };
          return `<tr data-report="${esc(r.id)}" style="cursor:pointer">
            <td class="small">${fmt(r.period_from)}<div class="muted tiny">→ ${fmt(r.period_to)}</div></td>
            <td><span class="badge ${st.cls}">${esc(st.label)}</span></td>
            <td class="small">${r.users_count ?? '—'}</td>
            <td class="small">${r.complaints_count ?? '—'}</td>
            <td class="small">${r.orders_count ?? '—'}</td>
            <td class="small">${esc(r.summary ?? (r.status === 'failed' ? 'فشل التوليد — افتح للتفاصيل' : '—'))}</td>
            <td class="small muted">${fmt(r.created_at)}</td>
          </tr>`;
        })
        .join('');
      rows.querySelectorAll('tr[data-report]').forEach((tr) => {
        (tr as HTMLElement).onclick = () =>
          void openAiReport((tr as HTMLElement).dataset.report!);
      });
    }
    const info = v.querySelector('#ai-pageinfo') as HTMLElement | null;
    if (info) {
      info.textContent = `صفحة ${aiReportsState.page} من ${aiReportsState.totalPages} — إجمالي ${aiReportsState.total}`;
    }
  } catch (e: any) {
    rows.innerHTML = `<tr><td class="muted">${esc(e?.message ?? 'خطأ')}</td></tr>`;
  }
}

async function runAiReport(v: HTMLElement) {
  const btn = v.querySelector('#ai-run') as HTMLButtonElement;
  const hint = v.querySelector('#ai-run-hint') as HTMLElement;
  const days = aiReportsState.days;
  if (!window.confirm(
    `تشغيل تقرير نشاط لآخر ${days} يوم؟\n\n` +
    '• هيتم تصدير بيانات كل المستخدمين (الاسم/الموبايل/الرقم القومي) في ملفات وتُرسل لـ Gemini.\n' +
    '• النتيجة ترشيحات للمراجعة فقط — مفيش أي حظر تلقائي.\n' +
    '• ممكن ياخد دقيقة إلى ٣ دقايق.'
  )) return;

  btn.disabled = true;
  const orig = btn.innerHTML;
  btn.innerHTML = 'جارٍ التجميع والتحليل…';
  hint.textContent = 'شغّال… الصفحة بتتحدث لوحدها. متقفلش التبويب.';

  let stopped = false;
  const poll = async () => {
    if (stopped) return;
    await loadAiReports(v);
    if (!stopped) setTimeout(() => void poll(), 8000);
  };
  setTimeout(() => void poll(), 6000);

  try {
    const { error } = await sb.functions.invoke('weekly-activity-report', {
      body: { days },
    });
    if (error) throw error;
  } catch (e: any) {
    const msg = await fnErrorMessage(e);
    window.alert(
      msg === 'report_in_progress'
        ? 'فيه تقرير شغّال بالفعل — استنى يخلص.'
        : `تعذّر تشغيل التقرير: ${msg}`
    );
  } finally {
    stopped = true;
    btn.disabled = false;
    btn.innerHTML = orig;
    aiReportsState.page = 1;
    await loadAiReports(v);
  }
}

async function openAiReport(id: string) {
  const overlay = document.getElementById('drawer-overlay') as HTMLElement;
  const drawer = document.getElementById('drawer') as HTMLElement;
  overlay.classList.remove('hidden');
  document.body.style.overflow = 'hidden';
  drawer.innerHTML = '<div class="drawer-loading">جارٍ التحميل…</div>';
  overlay.onclick = (ev) => {
    if (ev.target === overlay) closeDrawer();
  };

  let r: any;
  try {
    r = await rpcSilent('admin_get_ai_report', { p_id: id });
  } catch (e: any) {
    drawer.innerHTML = `<div class="drawer-body"><div class="msg err show">${esc(e?.message ?? 'خطأ')}</div></div>`;
    return;
  }

  const st = AI_STATUS[r.status] ?? { label: r.status, cls: '' };
  const rep = r.report ?? {};
  const usage = rep.usage ?? {};

  const personRow = (u: any, stat: string) => {
    const uid = u?.user_id ? String(u.user_id) : '';
    const name = u?.name ?? '—';
    return `<div class="list-item">
      ${uid ? `<button class="secondary" data-uid="${esc(uid)}">${esc(name)}</button>` : esc(name)}
      <span class="badge">${esc(stat)}</span>
      ${u?.why ? `<span class="small muted">· ${esc(u.why)}</span>` : ''}
    </div>`;
  };

  const suspicious = Array.isArray(rep.suspicious_users) ? rep.suspicious_users : [];

  drawer.innerHTML = `
    <div class="drawer-head">
      <div>
        <h2>تقرير أسبوعي</h2>
        <div class="drawer-sub">
          <span class="badge ${st.cls}">${esc(st.label)}</span>
          <span class="small muted">${fmt(r.period_from)} → ${fmt(r.period_to)}</span>
          ${r.model ? `<span class="badge">${esc(r.model)}</span>` : ''}
        </div>
      </div>
      <button class="secondary icon-btn" id="drawer-close">${ICONS.x}</button>
    </div>
    <div class="drawer-body">
      ${
        r.status === 'failed'
          ? `<div class="msg err show">فشل التوليد: ${esc(r.error ?? 'سبب غير معروف')}</div>`
          : ''
      }
      ${
        r.status === 'running'
          ? '<div class="muted">التقرير لسه بيتولّد — اقفل وافتح تاني بعد شوية.</div>'
          : ''
      }

      <div class="field"><label>الملخص</label>
        <div style="white-space:pre-wrap">${esc(rep.summary ?? '—')}</div>
      </div>

      <h3>${ICONS.chart} حالة الاستخدام</h3>
      <dl class="kv">
        <dt>مستخدمون نشطون</dt><dd>${usage.active_users ?? '—'}</dd>
        <dt>غير نشطين</dt><dd>${usage.dormant_users ?? '—'}</dd>
        <dt>متوسط وقت الاستخدام</dt><dd>${usage.avg_minutes != null ? esc(usage.avg_minutes) + ' دقيقة' : '—'}</dd>
        <dt>ملاحظات</dt><dd>${esc(usage.notes ?? '—')}</dd>
      </dl>

      <h3>${ICONS.flag} أكثر من يُشتكى منه</h3>
      ${(Array.isArray(rep.most_complained_about) ? rep.most_complained_about : []).map((u: any) => personRow(u, `بلاغات: ${u.reports_against ?? 0} · مؤكدة: ${u.confirmed ?? 0}`)).join('') || '<div class="muted small">لا يوجد</div>'}

      <h3>${ICONS.flag} أكثر من يقدّم بلاغات</h3>
      ${(Array.isArray(rep.most_complaining) ? rep.most_complaining : []).map((u: any) => personRow(u, `بلاغات: ${u.reports_filed ?? 0}`)).join('') || '<div class="muted small">لا يوجد</div>'}

      <h3>${ICONS.shield} ترشيحات للمراجعة</h3>
      ${
        suspicious.length
          ? suspicious
              .map(
                (u: any) => `<div class="list-item" style="display:block">
                  <div>
                    ${u?.user_id ? `<button class="secondary" data-uid="${esc(String(u.user_id))}">${esc(u.name ?? '—')}</button>` : esc(u.name ?? '—')}
                    <span class="badge ${u?.risk_level === 'high' ? 'st-rejected' : ''}">${esc(RISK_LABEL[u?.risk_level] ?? u?.risk_level ?? '—')}</span>
                  </div>
                  <div class="small">${esc(u?.evidence ?? '')}</div>
                  <div class="small muted">إجراء مقترح: ${esc(u?.recommended_action ?? '—')}</div>
                </div>`
              )
              .join('')
          : '<div class="muted small">لا ترشيحات</div>'
      }

      <h3>${ICONS.users} ملاحظات على التجربة</h3>
      ${listHtml(rep.ux_findings)}

      <h3>${ICONS.star} توصيات</h3>
      ${listHtml(rep.recommendations)}

      <h3>${ICONS.download} ملفات الفترة</h3>
      <div class="actions-row">
        <button class="secondary" data-file="activity">${ICONS.download} نشاط المستخدمين</button>
        <button class="secondary" data-file="complaints">${ICONS.download} الشكاوى والدعم</button>
        <button class="secondary" data-file="orders">${ICONS.download} الطلبات</button>
      </div>
      <span class="muted small">الملفات دي اللي اتقرأت — روابط تحميل مؤقتة (ساعة).</span>
    </div>`;

  (drawer.querySelector('#drawer-close') as HTMLButtonElement).onclick = closeDrawer;

  drawer.querySelectorAll('[data-uid]').forEach((b) => {
    (b as HTMLElement).onclick = () => void openDrawer((b as HTMLElement).dataset.uid!);
  });

  drawer.querySelectorAll('[data-file]').forEach((b) => {
    const btn = b as HTMLButtonElement;
    btn.onclick = async () => {
      const path = r.files?.[btn.dataset.file!];
      if (!path) {
        window.alert('الملف غير متاح لهذا التقرير');
        return;
      }
      const orig = btn.innerHTML;
      btn.disabled = true;
      btn.textContent = 'جارٍ التحضير…';
      try {
        const { data, error } = await sb.storage
          .from('weekly-reports')
          .createSignedUrl(path, 3600);
        if (error || !data?.signedUrl) throw error ?? new Error('no_url');
        window.open(data.signedUrl, '_blank', 'noopener');
      } catch (e: any) {
        window.alert(e?.message ?? 'تعذّر إنشاء رابط التحميل');
      }
      btn.disabled = false;
      btn.innerHTML = orig;
    };
  });
}

boot();
