import { useCallback, useEffect, useState } from 'react';
import type { ViewProps } from '../App';
import { Badge, Btn, Card, Drawer, Empty, ErrorBlock, Field, Input, LoadingBlock, Pager, Skel, Tabs, useToast } from '../components/ui';
import { Icon } from '../components/Icon';
import { rpc, rpcErrorText } from '../lib/rpc';
import { supabase } from '../lib/supabase';
import { fmtAgo, fmtDateTime } from '../lib/format';
import { ROLE_LABEL } from '../lib/constants';

type Ticket = {
  id: string;
  kind: string;
  category: string | null;
  subject: string;
  contact_name: string | null;
  contact_phone: string | null;
  status: string;
  user_id: string | null;
  user_role: string | null;
  has_attachment: boolean;
  created_at: string;
  replied_at: string | null;
  total_count: number;
};

const STATUS: Record<string, { label: string; tone: 'warn' | 'ok' | 'plain' }> = {
  open: { label: 'مفتوحة', tone: 'warn' },
  replied: { label: 'تم الرد', tone: 'ok' },
  closed: { label: 'مغلقة', tone: 'plain' },
};

const KIND: Record<string, string> = {
  complaint: 'شكوى', suggestion: 'اقتراح', inquiry: 'استفسار',
};

export function Support({ go }: ViewProps) {
  const [status, setStatus] = useState('open');
  const [search, setSearch] = useState('');
  const [q, setQ] = useState('');
  const [rows, setRows] = useState<Ticket[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const [openId, setOpenId] = useState<string | null>(null);

  const load = useCallback(async () => {
    setBusy(true);
    try {
      const data = await rpc<Ticket[]>('admin_list_support_tickets', {
        p_status: status === 'all' ? null : status, p_search: q || null, p_page: page, p_page_size: 20,
      }, { fresh: true });
      setRows(data);
      setTotal(Number(data[0]?.total_count ?? 0));
      setErr('');
    } catch (e) { setErr(rpcErrorText(e)); } finally { setBusy(false); }
  }, [status, q, page]);
  useEffect(() => { void load(); }, [load]);
  useEffect(() => {
    const t = window.setTimeout(() => { setPage(1); setQ(search.trim()); }, 350);
    return () => window.clearTimeout(t);
  }, [search]);

  const pages = Math.max(1, Math.ceil(total / 20));

  return (
    <>
      <div className="banner">
        <Icon name="mail" size={16} />
        <span className="grow">
          <b>من أين تأتي هذه التذاكر وكيف يصلك البريد؟</b>{' '}
          كل تذكرة هنا أُنشئت من شاشة «الدعم» داخل التطبيق فقط — مزوّد أو صاحب سيارة أو زائر — وليست رسالة بريد واردة.
          لحظة الحفظ يرسل الخادم نسخة بريدية منها مع مرفقها إلى <span className="mono" dir="ltr">support@mahwar.app</span>{' '}
          (Resend ثم تحويل Cloudflare إلى صندوقك)، وهي إشعار لمرة واحدة عند الإنشاء. ردك من هنا يصل المستخدم
          كإشعار داخل التطبيق ولا يُعيد إرسال بريد.
        </span>
      </div>
      <div className="toolbar">
        <Tabs value={status} onChange={(v) => { setStatus(v); setPage(1); }} options={[
          { value: 'open', label: 'مفتوحة' }, { value: 'replied', label: 'تم الرد' }, { value: 'closed', label: 'مغلقة' }, { value: 'all', label: 'الكل' },
        ]} />
        <div className="search-inline grow">
          <Icon name="search" size={15} />
          <input value={search} onChange={(e) => setSearch(e.target.value)} placeholder="موضوع، اسم، هاتف…" />
        </div>
        <Btn size="sm" variant="ghost" icon="refresh" busy={busy} onClick={() => void load()}>تحديث</Btn>
      </div>
      {err ? <ErrorBlock text={err} retry={() => void load()} /> : null}
      <Card style={{ padding: 0 }}>
        {busy && !rows.length ? <div style={{ padding: 16 }}><Skel h={110} /></div> : !rows.length ? (
          <Empty icon="headset" title="لا رسائل دعم" hint="صندوق الوارد فاضي في هذه القائمة." />
        ) : (
          <div className="list">
            {rows.map((t) => (
              <button key={t.id} className="row-item row-btn" onClick={() => setOpenId(t.id)}>
                <Badge tone={STATUS[t.status]?.tone ?? 'plain'}>{STATUS[t.status]?.label ?? t.status}</Badge>
                <Badge tone="plain">{KIND[t.kind] ?? t.kind}</Badge>
                <span className="grow">
                  <span className="t">{t.subject}</span>
                  <span className="s"> · {t.contact_name ?? '—'}{t.contact_phone ? ` · ${t.contact_phone}` : ''}{t.category ? ` · ${t.category}` : ''}</span>
                </span>
                {t.has_attachment ? <Icon name="layers" size={14} /> : null}
                {t.user_role ? <span className="tiny dim">{ROLE_LABEL[t.user_role] ?? t.user_role}</span> : null}
                <span className="tiny dim">{fmtAgo(t.created_at)}</span>
                <Icon name="chevronL" size={14} />
              </button>
            ))}
          </div>
        )}
      </Card>
      {rows.length > 0 ? <Pager page={page} pages={pages} total={total} onPrev={() => setPage((p) => Math.max(1, p - 1))} onNext={() => setPage((p) => Math.min(pages, p + 1))} /> : null}

      <TicketDrawer id={openId} onClose={() => setOpenId(null)} onChanged={() => void load()} go={go} />
    </>
  );
}

function TicketDrawer({ id, onClose, onChanged, go }: { id: string | null; onClose: () => void; onChanged: () => void; go: (p: string) => void }) {
  const toast = useToast();
  const [t, setT] = useState<any>(null);
  const [reply, setReply] = useState('');
  const [busy, setBusy] = useState('');
  const [url, setUrl] = useState('');

  useEffect(() => {
    if (!id) { setT(null); setReply(''); setUrl(''); return; }
    void rpc<any>('admin_get_support_ticket', { p_ticket_id: id }, { fresh: true }).then((d) => {
      setT(d); setReply(d?.reply_body ?? '');
      if (d?.attachment_path) {
        void supabase.storage.from('support-attachments').createSignedUrl(d.attachment_path, 3600).then(({ data }) => setUrl(data?.signedUrl ?? ''));
      }
    }).catch((e) => toast.push(rpcErrorText(e), 'err'));
  }, [id, toast]);

  if (!id) return <Drawer open={false} onClose={onClose} head={null} body={null} />;

  const setStatus = async (s: string) => {
    setBusy(s);
    try {
      await rpc('admin_set_support_status', { p_ticket_id: id, p_status: s });
      toast.push('تم تحديث الحالة', 'ok');
      onChanged();
      setT({ ...t, status: s });
    } catch (e) { toast.push(rpcErrorText(e), 'err'); } finally { setBusy(''); }
  };

  const send = async () => {
    if (!reply.trim()) return;
    setBusy('reply');
    try {
      await rpc('admin_reply_support_ticket', { p_ticket_id: id, p_reply_body: reply.trim() });
      toast.push('أُرسل الرد وأُشعر المستخدم', 'ok');
      onChanged();
      setT({ ...t, status: 'replied', replied_at: new Date().toISOString(), reply_body: reply.trim() });
    } catch (e) { toast.push(rpcErrorText(e), 'err'); } finally { setBusy(''); }
  };

  return (
    <Drawer
      open
      onClose={onClose}
      head={
        <>
          <h2>{t?.subject ?? '…'} {t?.status ? <Badge tone={STATUS[t.status]?.tone ?? 'plain'}>{STATUS[t.status]?.label ?? t.status}</Badge> : null}</h2>
          <div className="sub">
            {t?.contact_name ? <span>{t.contact_name}</span> : null}
            {t?.contact_phone ? <span dir="ltr">{t.contact_phone}</span> : null}
            {t?.created_at ? <span>{fmtDateTime(t.created_at)}</span> : null}
            {t?.user?.id ? <Btn size="sm" variant="link" onClick={() => { go(`users?u=${t.user.id}`); onClose(); }}>ملف المستخدم</Btn> : null}
          </div>
        </>
      }
      body={
        !t ? <LoadingBlock rows={6} /> : (
          <>
            <Card>
              <div className="kv">
                <dt>المصدر</dt><dd>شاشة «الدعم» داخل التطبيق{t?.user?.role ? ` — ${ROLE_LABEL[t.user.role] ?? t.user.role}` : ' — زائر'}</dd>
                <dt>النوع</dt><dd>{KIND[t.kind] ?? t.kind}</dd>
                <dt>التصنيف</dt><dd>{t.category ?? '—'}</dd>
                <dt>آخر تحديث</dt><dd>{fmtDateTime(t.updated_at)}</dd>
              </div>
              <p style={{ marginTop: 10, whiteSpace: 'pre-wrap' }}>{t.body ?? '—'}</p>
              {url ? (
                <a href={url} target="_blank" rel="noreferrer" className="btn ghost sm" style={{ marginTop: 8 }}>
                  <Icon name="external" size={14} /> فتح المرفق
                </a>
              ) : t.attachment_path ? <span className="small dim">جارٍ تجهيز رابط المرفق…</span> : null}
            </Card>

            <Card>
              <b className="small">الرد</b>
              <textarea
                className="input"
                rows={5}
                value={reply}
                onChange={(e) => setReply(e.target.value)}
                maxLength={4000}
                placeholder="اكتب ردك للمستخدم…"
                style={{ marginTop: 8, resize: 'vertical', fontFamily: 'inherit' }}
              />
              <div className="hstack" style={{ marginTop: 8 }}>
                <Btn size="sm" icon="send" busy={busy === 'reply'} disabled={!reply.trim() || reply.trim() === (t.reply_body ?? '')} onClick={() => void send()}>
                  {t.replied_at ? 'تحديث الرد' : 'إرسال الرد'}
                </Btn>
                {t.status !== 'closed' ? <Btn size="sm" variant="ghost" busy={busy === 'closed'} onClick={() => void setStatus('closed')}>إغلاق التذكرة</Btn> : null}
                {t.status === 'closed' ? <Btn size="sm" variant="ghost" busy={busy === 'open'} onClick={() => void setStatus('open')}>إعادة فتح</Btn> : null}
                <span className="spacer" />
                {t.replied_at ? <span className="tiny dim">آخر رد {fmtAgo(t.replied_at)}</span> : null}
              </div>
            </Card>

            {t.reply_body ? (
              <Card>
                <b className="small">آخر رد مُرسل</b>
                <p className="small" style={{ whiteSpace: 'pre-wrap', marginTop: 6 }}>{t.reply_body}</p>
              </Card>
            ) : null}
          </>
        )
      }
    />
  );
}
