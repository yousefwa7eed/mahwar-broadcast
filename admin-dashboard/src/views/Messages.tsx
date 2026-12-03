import { useCallback, useEffect, useState } from 'react';
import type { ViewProps } from '../App';
import { Badge, Btn, Card, CardHead, ConfirmDialog, Empty, Field, Input, Select, useToast } from '../components/ui';
import { Icon } from '../components/Icon';
import { rpc, rpcErrorText } from '../lib/rpc';
import { fmtAgo, fmtNum } from '../lib/format';

type Audience = 'all' | 'owners' | 'providers' | 'providers_online';

const AUD_LABEL: Record<Audience, string> = {
  all: 'كل المستخدمين',
  owners: 'كل أصحاب السيارات',
  providers: 'كل مقدمي الخدمة',
  providers_online: 'المقدمون المتصلون الآن',
};

type Sent = { at: string; title: string; body: string; count: number; audience: Audience };

const LS_KEY = 'mahwar.control.sent.v1';

type MiniUser = { user_id: string; is_online: boolean | null; role: string };

export function Messages(_: ViewProps) {
  const toast = useToast();
  const [audience, setAudience] = useState<Audience>('providers_online');
  const [title, setTitle] = useState('');
  const [body, setBody] = useState('');
  const [link, setLink] = useState('');
  const [ids, setIds] = useState<string[] | null>(null);
  const [loading, setLoading] = useState(false);
  const [sending, setSending] = useState(false);
  const [progress, setProgress] = useState(0);
  const [confirm, setConfirm] = useState(false);
  const [sent, setSent] = useState<Sent[]>(() => {
    try { return JSON.parse(localStorage.getItem(LS_KEY) ?? '[]'); } catch { return []; }
  });

  const resolve = useCallback(async (aud: Audience) => {
    setLoading(true);
    setIds(null);
    try {
      const out: string[] = [];
      let page = 1;
      for (;;) {
        const role = aud === 'owners' ? 'car_owner' : aud === 'providers' || aud === 'providers_online' ? 'provider' : null;
        const rows = await rpc<MiniUser[]>('admin_list_users', { p_page: page, p_page_size: 100, p_role: role }, { fresh: true });
        for (const u of rows) {
          if (aud === 'providers_online' && !u.is_online) continue;
          out.push(u.user_id);
        }
        if (rows.length < 100 || page >= 60) break;
        page += 1;
      }
      setIds(out);
    } catch (e) {
      toast.push(rpcErrorText(e), 'err');
      setIds([]);
    } finally { setLoading(false); }
  }, [toast]);

  useEffect(() => { void resolve(audience); }, [audience, resolve]);

  const send = async () => {
    if (!ids?.length) return;
    setConfirm(false);
    setSending(true);
    setProgress(0);
    let ok = 0;
    try {
      for (let i = 0; i < ids.length; i += 500) {
        const batch = ids.slice(i, i + 500);
        const n = await rpc<number>('admin_send_targeted_messages', {
          p_user_ids: batch,
          p_title: title.trim(),
          p_body: body.trim(),
          p_deep_link: link.trim() || null,
        });
        ok += Number(n) || batch.length;
        setProgress(Math.round(((i + batch.length) / ids.length) * 100));
      }
      toast.push(`أُرسلت إلى ${fmtNum(ok)} مستخدمًا`, 'ok');
      const item: Sent = { at: new Date().toISOString(), title: title.trim(), body: body.trim(), count: ok, audience };
      const next = [item, ...sent].slice(0, 20);
      setSent(next);
      localStorage.setItem(LS_KEY, JSON.stringify(next));
      setTitle(''); setBody(''); setLink('');
    } catch (e) {
      toast.push(rpcErrorText(e), 'err');
    } finally { setSending(false); }
  };

  const valid = title.trim().length > 0 && body.trim().length > 0 && body.trim().length <= 400 && (ids?.length ?? 0) > 0;

  return (
    <>
      <div className="grid cols-2" style={{ gap: 12 }}>
        <Card>
          <CardHead icon="send" title="رسالة جماعية" hint="تظهر كإشعار داخل التطبيق" />
          <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
            <Field label="الجمهور">
              <Select value={audience} onChange={(e) => setAudience(e.target.value as Audience)}>
                {(Object.keys(AUD_LABEL) as Audience[]).map((k) => <option key={k} value={k}>{AUD_LABEL[k]}</option>)}
              </Select>
            </Field>
            <div className="hstack small">
              <Icon name="users" size={14} />
              {loading ? <span className="muted">أحسب المستلمين…</span> : <span><b>{fmtNum(ids?.length ?? 0)}</b> مستلمًا</span>}
              <span className="spacer" />
              <Btn size="sm" variant="ghost" icon="refresh" onClick={() => void resolve(audience)} disabled={loading}>إعادة الحساب</Btn>
            </div>
            <Field label="العنوان" hint={`${title.length}/100`}>
              <Input value={title} maxLength={100} onChange={(e) => setTitle(e.target.value)} placeholder="مثال: تحديث مواعيد الدعم" />
            </Field>
            <Field label="النص" hint={`${body.length}/400`}>
              <textarea className="input" rows={4} value={body} maxLength={400} onChange={(e) => setBody(e.target.value)}
                placeholder="اكتب رسالة قصيرة وواضحة…" style={{ resize: 'vertical', fontFamily: 'inherit' }} />
            </Field>
            <Field label="رابط اختياري (deep link)" hint="home أو رابط https">
              <Input value={link} onChange={(e) => setLink(e.target.value)} placeholder="home" dir="ltr" />
            </Field>
            <div className="hstack">
              <Btn icon="send" disabled={!valid || sending} busy={sending} onClick={() => setConfirm(true)}>
                {sending ? `جارٍ الإرسال ${progress}%` : 'مراجعة وإرسال'}
              </Btn>
              {(ids?.length ?? 0) > 2000 ? <span className="tiny dim">سيُرسل على دفعات — سقف الخادم 5000 لكل نداء.</span> : null}
            </div>
          </div>
        </Card>

        <Card>
          <CardHead icon="bell" title="معاينة الإشعار" hint="كما سيراه المستخدم" />
          <div className="notif-preview">
            <div className="np-icon"><Icon name="bell" size={18} /></div>
            <div>
              <b>{title || 'عنوان الإشعار'}</b>
              <p>{body || 'نص الرسالة سيظهر هنا…'}</p>
              <span className="tiny dim">محور · الآن</span>
            </div>
          </div>
          <div className="banner" style={{ marginTop: 14 }}>
            <Icon name="alert" size={15} />
            <span className="small">الإرسال نهائي ويصل فورًا لجميع المستهدفين. راجع النص جيدًا قبل التأكيد.</span>
          </div>
        </Card>
      </div>

      <Card>
        <CardHead icon="clock" title="آخر الرسائل من هذا الجهاز" hint="سجل محلي للاسترشاد" />
        {sent.length === 0 ? <Empty icon="bell" title="لم تُرسل رسائل بعد" /> : (
          <div className="list">
            {sent.map((s, i) => (
              <div key={s.at + i} className="row-item">
                <Badge tone="info">{AUD_LABEL[s.audience]}</Badge>
                <span className="grow"><span className="t">{s.title}</span><span className="s"> · {s.body}</span></span>
                <span className="small muted">{fmtNum(s.count)}</span>
                <span className="tiny dim">{fmtAgo(s.at)}</span>
                <Btn size="sm" variant="ghost" icon="copy" onClick={() => { setTitle(s.title); setBody(s.body); toast.push('تم نسخ النص للنموذج', 'ok'); }} />
              </div>
            ))}
          </div>
        )}
      </Card>

      <ConfirmDialog
        open={confirm}
        title="تأكيد الإرسال"
        text={`سيصل الإشعار إلى ${fmtNum(ids?.length ?? 0)} مستخدمًا ضمن «${AUD_LABEL[audience]}».`}
        confirmLabel="إرسال الآن"
        onClose={() => setConfirm(false)}
        onConfirm={() => void send()}
      />
    </>
  );
}
