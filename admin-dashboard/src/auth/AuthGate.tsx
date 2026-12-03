import { useCallback, useEffect, useRef, useState } from 'react';
import { supabase } from '../lib/supabase';
import { rpc } from '../lib/rpc';
import { Btn, Field, Input, useToast } from '../components/ui';
import { Brand } from '../components/Brand';

type SessionState = {
  user_id: string;
  is_admin_row: boolean;
  aal: string;
  mfa_enrolled: boolean;
};

type Phase = 'loading' | 'login' | 'unauthorized' | 'enroll' | 'verify' | 'error' | 'ready';

export function AuthGate({ children }: { children: (s: { userId: string }) => React.ReactNode }) {
  const [phase, setPhase] = useState<Phase>('loading');
  const [fatal, setFatal] = useState('');
  const [userId, setUserId] = useState('');
  const [notice, setNotice] = useState('');
  const booted = useRef(false);

  const boot = useCallback(async () => {
    setPhase('loading');
    try {
      const { data } = await supabase.auth.getSession();
      if (!data.session) {
        setPhase('login');
        return;
      }
      let st: SessionState;
      try {
        st = await rpc<SessionState>('admin_session_state', {}, { fresh: true });
      } catch {
        await supabase.auth.signOut();
        setNotice('انتهت صلاحية الجلسة، سجّل الدخول من جديد');
        setPhase('login');
        return;
      }
      setUserId(st.user_id);
      if (!st.is_admin_row) {
        setPhase('unauthorized');
        return;
      }
      if (!st.mfa_enrolled) {
        setPhase('enroll');
        return;
      }
      setPhase(st.aal === 'aal2' ? 'ready' : 'verify');
    } catch (e) {
      setFatal((e as Error)?.message ?? String(e));
      setPhase('error');
    }
  }, []);

  useEffect(() => {
    if (booted.current) return;
    booted.current = true;
    void boot();
  }, [boot]);

  // A session that drops to null anywhere (refresh failure, remote revoke)
  // must return to the login screen instead of showing stale data.
  useEffect(() => {
    const { data: sub } = supabase.auth.onAuthStateChange((event, session) => {
      if (event === 'SIGNED_OUT' || (!session && event !== 'INITIAL_SESSION')) {
        setPhase('login');
      }
    });
    return () => sub.subscription.unsubscribe();
  }, []);

  if (phase === 'ready') return <>{children({ userId })}</>;

  return (
    <div className="auth-screen">
      <div className="auth-card">
        <Brand />
        {phase === 'loading' ? <div className="sub">جارٍ التحقق من الجلسة…</div> : null}
        {phase === 'error' ? (
          <>
            <h1>تعذّر إكمال التحقق</h1>
            <div className="stack" style={{ marginTop: 12 }}>
              <div className="err">{fatal}</div>
              <Btn onClick={() => void boot()}>إعادة المحاولة</Btn>
              <Btn variant="link" onClick={async () => { await supabase.auth.signOut(); setPhase('login'); }}>تسجيل الخروج</Btn>
            </div>
          </>
        ) : null}
        {phase === 'unauthorized' ? <Unauthorized onOut={async () => { await supabase.auth.signOut(); setPhase('login'); }} /> : null}
        {phase === 'login' ? <Login notice={notice} onDone={() => void boot()} /> : null}
        {phase === 'enroll' ? <Enroll onDone={() => void boot()} /> : null}
        {phase === 'verify' ? <Verify onDone={() => void boot()} /> : null}
      </div>
    </div>
  );
}

function Login({ notice, onDone }: { notice?: string; onDone: () => void }) {
  const toast = useToast();
  const [mode, setMode] = useState<'login' | 'signup'>('login');
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState(notice ?? '');

  const submit = async (e: React.FormEvent) => {
    e.preventDefault();
    setBusy(true);
    setErr('');
    try {
      if (mode === 'login') {
        const { error } = await supabase.auth.signInWithPassword({ email: email.trim(), password });
        if (error) throw error;
        onDone();
      } else {
        const { data, error } = await supabase.auth.signUp({
          email: email.trim(),
          password,
          options: { data: { signup_source: 'admin_dashboard' } },
        });
        if (error) throw error;
        if (!data.session) {
          setErr('');
          toast.push('تم إنشاء الحساب — فعّل البريد ثم سجّل الدخول', 'ok');
          setMode('login');
        } else onDone();
      }
    } catch (e) {
      setErr((e as Error)?.message ?? String(e));
    } finally {
      setBusy(false);
    }
  };

  return (
    <>
      <h1>{mode === 'login' ? 'تسجيل الدخول' : 'إنشاء حساب أدمن'}</h1>
      <div className="sub">دخول محمي بخطوتين — لا يعمل إلا لحساب موجود في قائمة الأدمن.</div>
      <form className="stack" onSubmit={submit}>
        {err ? <div className="err">{err}</div> : null}
        <Field label="البريد الإلكتروني">
          <Input dir="ltr" type="email" autoComplete="username" required value={email} onChange={(e) => setEmail(e.target.value)} />
        </Field>
        <Field label={mode === 'signup' ? 'كلمة السر (12 حرفًا على الأقل)' : 'كلمة السر'}>
          <Input dir="ltr" type="password" autoComplete={mode === 'login' ? 'current-password' : 'new-password'} required minLength={mode === 'signup' ? 12 : undefined} value={password} onChange={(e) => setPassword(e.target.value)} />
        </Field>
        <Btn type="submit" busy={busy}>{mode === 'login' ? 'دخول' : 'إنشاء الحساب'}</Btn>
        <Btn type="button" variant="link" onClick={() => { setMode(mode === 'login' ? 'signup' : 'login'); setErr(''); }}>
          {mode === 'login' ? 'إنشاء حساب أدمن جديد' : 'رجوع لتسجيل الدخول'}
        </Btn>
      </form>
      <div className="note">الحساب يُنشأ خارج التطبيق. بعد الدخول الأول سيُطلب ضبط تطبيق المصادقة.</div>
    </>
  );
}

function Unauthorized({ onOut }: { onOut: () => void }) {
  return (
    <>
      <h1>غير مصرّح</h1>
      <div className="sub">هذا الحساب ليس في قائمة الأدمن. أضف معرّفه إلى جدول admins ثم أعد الدخول.</div>
      <Btn onClick={onOut}>رجوع لتسجيل الدخول</Btn>
    </>
  );
}

function Enroll({ onDone }: { onDone: () => void }) {
  const [qr, setQr] = useState('');
  const [secret, setSecret] = useState('');
  const [factorId, setFactorId] = useState('');
  const [code, setCode] = useState('');
  const [busy, setBusy] = useState(true);
  const [err, setErr] = useState('');

  useEffect(() => {
    (async () => {
      try {
        const { data: factors, error } = await supabase.auth.mfa.listFactors();
        if (error) throw error;
        for (const f of factors?.all ?? []) {
          if (f.status !== 'verified') await supabase.auth.mfa.unenroll({ factorId: f.id });
        }
        const { data, error: e2 } = await supabase.auth.mfa.enroll({ factorType: 'totp', friendlyName: 'mahwar-admin' });
        if (e2) throw e2;
        setQr(data?.totp.qr_code ?? '');
        setSecret(data?.totp.secret ?? '');
        setFactorId(data?.id ?? '');
      } catch (e) {
        setErr((e as Error)?.message ?? String(e));
      } finally {
        setBusy(false);
      }
    })();
  }, []);

  const confirm = async () => {
    if (!/^\d{6}$/.test(code.trim())) { setErr('أدخل 6 أرقام'); return; }
    setBusy(true);
    setErr('');
    try {
      const ch = await supabase.auth.mfa.challenge({ factorId });
      if (ch.error) throw ch.error;
      const { error } = await supabase.auth.mfa.verify({ factorId, challengeId: ch.data.id, code: code.trim() });
      if (error) throw error;
      onDone();
    } catch (e) {
      setErr((e as Error)?.message ?? String(e));
    } finally {
      setBusy(false);
    }
  };

  return (
    <>
      <h1>ضبط التحقق بخطوتين</h1>
      <div className="sub">
        امسح الرمز بتطبيق المصادقة، وكرّر إدخال الكود اليدوي على جهاز ثانٍ — لا توجد أكواد استرجاع.
      </div>
      <div className="stack">
        {qr.startsWith('<svg') ? <div style={{ background: '#fff', borderRadius: 12, padding: 10, width: 190, alignSelf: 'center' }} dangerouslySetInnerHTML={{ __html: qr }} /> : null}
        <Field label="الكود اليدوي">
          <Input dir="ltr" readOnly value={secret} style={{ fontFamily: 'var(--mono)' }} />
        </Field>
        <Field label="الكود المكوّن من 6 أرقام">
          <Input dir="ltr" inputMode="numeric" maxLength={6} value={code} onChange={(e) => setCode(e.target.value)} />
        </Field>
        {err ? <div className="err">{err}</div> : null}
        <Btn busy={busy} onClick={confirm}>تحقق وفعّل</Btn>
      </div>
    </>
  );
}

function Verify({ onDone }: { onDone: () => void }) {
  const [factorId, setFactorId] = useState('');
  const [code, setCode] = useState('');
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');

  useEffect(() => {
    (async () => {
      const { data, error } = await supabase.auth.mfa.listFactors();
      if (error) { setErr(error.message); return; }
      const f = (data?.all ?? []).find((x) => x.factor_type === 'totp' && x.status === 'verified');
      if (f) setFactorId(f.id);
      else setErr('لا يوجد عامل تحقق مسجّل');
    })();
  }, []);

  const confirm = async () => {
    if (!/^\d{6}$/.test(code.trim())) { setErr('أدخل 6 أرقام'); return; }
    setBusy(true);
    setErr('');
    try {
      const ch = await supabase.auth.mfa.challenge({ factorId });
      if (ch.error) throw ch.error;
      const { error } = await supabase.auth.mfa.verify({ factorId, challengeId: ch.data.id, code: code.trim() });
      if (error) throw error;
      onDone();
    } catch (e) {
      setErr((e as Error)?.message ?? String(e));
    } finally {
      setBusy(false);
    }
  };

  return (
    <>
      <h1>تحقق بخطوتين</h1>
      <div className="sub">أدخل الكود المؤقت من تطبيق المصادقة.</div>
      <div className="stack">
        <Input dir="ltr" inputMode="numeric" maxLength={6} placeholder="••••••" value={code} autoFocus
          style={{ textAlign: 'center', fontSize: 22, letterSpacing: 6, fontFamily: 'var(--mono)' }}
          onChange={(e) => setCode(e.target.value.replace(/\D/g, ''))}
          onKeyDown={(e) => { if (e.key === 'Enter') void confirm(); }} />
        {err ? <div className="err">{err}</div> : null}
        <Btn busy={busy} onClick={confirm}>تحقق</Btn>
        <Btn variant="link" onClick={async () => { await supabase.auth.signOut(); location.reload(); }}>تسجيل الخروج</Btn>
      </div>
    </>
  );
}
