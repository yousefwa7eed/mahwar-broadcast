import { useCallback, useEffect, useState } from 'react';
import type { ViewProps } from '../App';
import { Badge, Btn, Card, ConfirmDialog, Empty, ErrorBlock, Input, Pager, Select, Skel, Tabs, useToast } from '../components/ui';
import { Icon } from '../components/Icon';
import { rpc, rpcErrorText } from '../lib/rpc';
import { fmtAgo, fmtDateTime } from '../lib/format';
import { ROLE_LABEL } from '../lib/constants';

type Tab = 'orders' | 'reviews' | 'blocks';
const PAGE = 20;
const BLOCK_DAYS = [1, 3, 7, 14, 30];

export const CATEGORY: Record<string, string> = {
  no_show: 'عدم حضور', price_mismatch: 'سعر مخالف', wrong_service: 'خدمة خاطئة', rude: 'تعامل سيئ',
  safety: 'أمان', fraud: 'نصب', other: 'أخرى',
};

/** من أين جاء البلاغ؟ القيم تصل من الخادم في عمود context. */
const CONTEXT: Record<string, { label: string; source: string; tone: 'info' | 'warn' | 'purple' }> = {
  at_closure: {
    label: 'بعد إتمام الطلب',
    source: 'أرسله أحد الطرفين من شاشة إغلاق/تقييم الطلب بعد تأكيد الإنجاز.',
    tone: 'info',
  },
  closure_stall: {
    label: 'تلقائي — طلب معلّق',
    source: 'أنشأه النظام نفسه: طلب بقي مفتوحًا بعد الإنجاز ولم يغلقه أحد في المدة المحددة.',
    tone: 'warn',
  },
};

const contextOf = (c: string | null) => (c ? CONTEXT[c] : null) ?? {
  label: 'من داخل صفحة الطلب',
  source: 'بلاغ مباشر أثناء تشغيل الطلب من صفحة متابعة الطلب (الطرفان فقط).',
  tone: 'purple' as const,
};

export function ReportsView({ go, route }: ViewProps) {
  const [tab, setTab] = useState<Tab>('orders');
  // ?u=<uuid> يفتح الصفحة على بلاغات مستخدم واحد (من ملف المستخدم / تبويب المشاكل).
  const focusUser = route?.params?.get('u') ?? null;
  return (
    <>
      <Tabs value={tab} onChange={setTab} options={[
        { value: 'orders', label: 'بلاغات الطلبات' },
        { value: 'reviews', label: 'بلاغات التعليقات' },
        { value: 'blocks', label: 'حجب بين المستخدمين' },
      ]} />
      {tab === 'orders' ? <OrderReports key={focusUser ?? 'all'} go={go} userId={focusUser} /> : tab === 'reviews' ? <ReviewReports go={go} /> : <UserBlocks go={go} />}
    </>
  );
}

/* ───────────────────────── order reports ───────────────────────── */
type OrderReport = {
  id: string;
  status: string;
  category: string;
  context: string | null;
  body: string | null;
  order_id: string | null;
  order_status: string | null;
  service_name: string | null;
  reporter_id: string;
  reporter_name: string | null;
  reporter_role: string | null;
  accused_id: string | null;
  accused_name: string | null;
  accused_role: string | null;
  accused_banned: boolean | null;
  accused_confirmed_count: number | null;
  order_created_at: string | null;
  created_at: string;
  decided_at: string | null;
  total_count: number;
};

function OrderReports({ go, userId }: { go: (p: string) => void; userId: string | null }) {
  const toast = useToast();
  const [status, setStatus] = useState(userId ? 'all' : 'open');
  const [rows, setRows] = useState<OrderReport[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const [focusName, setFocusName] = useState<string | null>(null);
  const [decide, setDecide] = useState<{ row: OrderReport; decision: 'confirmed' | 'dismissed' } | null>(null);
  const [note, setNote] = useState('');
  const [blockDays, setBlockDays] = useState('');
  const [msgFor, setMsgFor] = useState<{ row: OrderReport; side: 'reporter' | 'accused' } | null>(null);
  const [msgTitle, setMsgTitle] = useState('');
  const [msgBody, setMsgBody] = useState('');
  const [sending, setSending] = useState(false);

  useEffect(() => {
    if (!userId) { setFocusName(null); return; }
    let alive = true;
    void rpc<{ profile?: { full_name?: string } }>('admin_get_user', { p_user_id: userId }).then(
      (d) => { if (alive) setFocusName(d?.profile?.full_name ?? null); },
      () => {},
    );
    return () => { alive = false; };
  }, [userId]);

  const load = useCallback(async () => {
    setBusy(true);
    try {
      const args: Record<string, unknown> = { p_status: status === 'all' ? null : status, p_page: page, p_page_size: PAGE };
      if (userId) args.p_user_id = userId;
      const data = await rpc<OrderReport[]>('admin_list_reports', args, { fresh: true });
      setRows(data);
      setTotal(Number(data[0]?.total_count ?? 0));
      setErr('');
    } catch (e) { setErr(rpcErrorText(e)); } finally { setBusy(false); }
  }, [status, page, userId]);
  useEffect(() => { void load(); }, [load]);

  const pages = Math.max(1, Math.ceil(total / PAGE));

  return (
    <>
      {userId ? (
        <div className="banner">
          <Icon name="flag" size={16} />
          <span className="grow">
            بلاغات مستخدم محدد: <b>{focusName ?? '…'}</b>{' '}
            <span className="mono tiny dim" dir="ltr">#{userId.slice(0, 8)}</span> — تشمل ما قدّمه وما قُدّم ضده،
            وبكل الحالات افتراضيًا.
          </span>
          <Btn size="sm" variant="ghost" icon="x" onClick={() => go('reports')}>إلغاء الفلتر</Btn>
        </div>
      ) : null}
      <div className="toolbar">
        <Tabs value={status} onChange={(v) => { setStatus(v); setPage(1); }} options={[
          { value: 'open', label: 'مفتوحة' }, { value: 'confirmed', label: 'مؤكدة' }, { value: 'dismissed', label: 'مرفوضة' }, { value: 'all', label: 'الكل' },
        ]} />
        <span className="spacer" />
        <Btn size="sm" variant="ghost" icon="refresh" busy={busy} onClick={() => void load()}>تحديث</Btn>
      </div>
      {err ? <ErrorBlock text={err} retry={() => void load()} /> : null}
      {busy && !rows.length ? <Card><Skel h={140} /></Card> : !rows.length ? (
        <Card><Empty icon="flag" title="لا بلاغات" hint="لا أحد اشتكى في هذه القائمة." /></Card>
      ) : (
        <div className="list-cards">
          {rows.map((r) => (
            <Card key={r.id}>
              <div className="card-head" style={{ marginBottom: 6 }}>
                <Badge tone={r.status === 'open' ? 'warn' : r.status === 'confirmed' ? 'danger' : 'plain'}>
                  {r.status === 'open' ? 'مفتوح' : r.status === 'confirmed' ? 'مؤكد' : 'مرفوض'}
                </Badge>
                <b>{CATEGORY[r.category] ?? r.category}</b>
                {r.service_name ? <span className="hint">{r.service_name}</span> : null}
                <span className="spacer" />
                <span className="tiny dim">{fmtAgo(r.created_at)}</span>
                {r.order_id ? <Btn size="sm" variant="link" icon="external" onClick={() => go(`orders?o=${r.order_id}`)}>الطلب</Btn> : null}
              </div>
              {(() => {
                const ctx = contextOf(r.context);
                return (
                  <div className="hstack small muted" style={{ margin: '0 0 8px', flexWrap: 'wrap', gap: 8 }}>
                    <Badge tone={ctx.tone}>مصدر البلاغ: {ctx.label}</Badge>
                    <span className="tiny dim">{ctx.source}</span>
                    {r.order_id ? <span className="tiny dim mono" dir="ltr">#{r.order_id.slice(0, 8)}</span> : null}
                  </div>
                );
              })()}
              {r.body ? <p className="small" style={{ margin: '0 0 8px' }}>{r.body}</p> : null}
              <div className="hstack small muted" style={{ flexWrap: 'wrap', gap: 12 }}>
                <span>المبلّغ: <button className="btn link sm" onClick={() => go(`users?u=${r.reporter_id}`)}>{r.reporter_name ?? '—'}</button> ({ROLE_LABEL[r.reporter_role ?? ''] ?? '—'})</span>
                {r.accused_id ? (
                  <span>ضد: <button className="btn link sm" onClick={() => go(`users?u=${r.accused_id}`)}>{r.accused_name ?? '—'}</button> ({ROLE_LABEL[r.accused_role ?? ''] ?? '—'})
                    {r.accused_confirmed_count ? <span className="badge danger" style={{ marginInlineStart: 6 }}>{r.accused_confirmed_count} بلاغ مؤكد سابق</span> : null}
                    {r.accused_banned ? <span className="badge danger" style={{ marginInlineStart: 6 }}>محظور</span> : null}
                  </span>
                ) : null}
                {r.order_status ? <span>حالة الطلب: {r.order_status}</span> : null}
              </div>
              <div className="hstack" style={{ marginTop: 10, flexWrap: 'wrap' }}>
                {r.status === 'open' ? (
                  <>
                    <Btn size="sm" variant="soft-danger" icon="check" onClick={() => { setDecide({ row: r, decision: 'confirmed' }); setNote(''); setBlockDays(''); }}>تأكيد المخالفة وتحذير</Btn>
                    <Btn size="sm" variant="ghost" icon="x" onClick={() => { setDecide({ row: r, decision: 'dismissed' }); setNote(''); setBlockDays(''); }}>رفض البلاغ</Btn>
                  </>
                ) : null}
                <Btn size="sm" variant="ghost" icon="send" onClick={() => { setMsgFor({ row: r, side: 'reporter' }); setMsgTitle(''); setMsgBody(''); }}>
                  {r.status === 'open' ? 'مراسلة طرف' : 'مراسلة بعد القرار'}
                </Btn>
                {r.status !== 'open' && r.decided_at ? <span className="tiny dim">قُتل في {fmtDateTime(r.decided_at)}</span> : null}
              </div>
            </Card>
          ))}
        </div>
      )}
      {rows.length > 0 ? <Pager page={page} pages={pages} total={total} onPrev={() => setPage((p) => Math.max(1, p - 1))} onNext={() => setPage((p) => Math.min(pages, p + 1))} /> : null}

      <ConfirmDialog
        open={Boolean(decide)}
        title={decide?.decision === 'confirmed' ? 'تأكيد المخالفة' : 'رفض البلاغ'}
        text={decide?.decision === 'confirmed'
          ? `سيُسجَّل تحذير على ${decide.row.accused_name ?? 'الطرف الآخر'} ويُرسل إشعارًا. يمكن إضافة حظر مؤقت.`
          : 'سيُغلق البلاغ بدون أثر على أي طرف.'}
        confirmLabel={decide?.decision === 'confirmed' ? 'تأكيد' : 'رفض'}
        danger={decide?.decision === 'confirmed'}
        onClose={() => setDecide(null)}
        onConfirm={async () => {
          if (!decide) return;
          try {
            await rpc('admin_decide_report', {
              p_report_id: decide.row.id,
              p_decision: decide.decision,
              p_note: note.trim() || null,
              p_block_days: blockDays ? Number(blockDays) : null,
            });
            toast.push('تم اتخاذ القرار', 'ok');
            setDecide(null);
            void load();
          } catch (e) { toast.push(rpcErrorText(e), 'err'); }
        }}
      >
        <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
          <Input value={note} onChange={(e) => setNote(e.target.value)} placeholder="ملاحظة (تظهر للمذنب)" maxLength={500} />
          {decide?.decision === 'confirmed' ? (
            <Select value={blockDays} onChange={(e) => setBlockDays(e.target.value)}>
              <option value="">بدون حظر — تحذير فقط</option>
              {BLOCK_DAYS.map((d) => <option key={d} value={String(d)}>حظر {d} يوم</option>)}
            </Select>
          ) : null}
        </div>
      </ConfirmDialog>

      <ConfirmDialog
        open={Boolean(msgFor)}
        title="رسالة مباشرة لطرف البلاغ"
        text={msgFor
          ? `أنت تراسل الآن: ${msgFor.side === 'reporter' ? 'المبلّغ' : 'الطرف المشكو فيه'} — ${(msgFor.side === 'reporter' ? msgFor.row.reporter_name : msgFor.row.accused_name) ?? 'بدون اسم'}. الرسالة تصل كإشعار داخل التطبيق باسم محور.`
          : ''}
        confirmLabel={sending ? '…' : 'إرسال'}
        onClose={() => setMsgFor(null)}
        onConfirm={async () => {
          if (!msgFor || !msgTitle.trim() || !msgBody.trim()) return;
          const partyId = msgFor.side === 'reporter' ? msgFor.row.reporter_id : msgFor.row.accused_id;
          const partyName = (msgFor.side === 'reporter' ? msgFor.row.reporter_name : msgFor.row.accused_name) ?? 'الطرف';
          if (!partyId) { toast.push('لا يوجد حساب لهذا الطرف في البلاغ', 'err'); return; }
          setSending(true);
          try {
            await rpc('admin_send_targeted_messages', { p_user_ids: [partyId], p_title: msgTitle.trim(), p_body: msgBody.trim() });
            toast.push(`أُرسلت الرسالة إلى ${partyName}`, 'ok');
            setMsgFor(null);
          } catch (e) {
            toast.push(rpcErrorText(e), 'err');
          } finally { setSending(false); }
        }}
      >
        <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
          <Select
            value={msgFor?.side ?? 'reporter'}
            onChange={(e) => setMsgFor((m) => (m ? { ...m, side: e.target.value as 'reporter' | 'accused' } : m))}
          >
            <option value="reporter">المبلّغ: {msgFor?.row.reporter_name ?? '—'} ({ROLE_LABEL[msgFor?.row.reporter_role ?? ''] ?? '—'})</option>
            <option value="accused" disabled={!msgFor?.row.accused_id}>
              المشكو فيه: {msgFor?.row.accused_name ?? '—'} ({ROLE_LABEL[msgFor?.row.accused_role ?? ''] ?? '—'})
            </option>
          </Select>
          <Input value={msgTitle} onChange={(e) => setMsgTitle(e.target.value)} placeholder="عنوان الرسالة" maxLength={100} />
          <Input value={msgBody} onChange={(e) => setMsgBody(e.target.value)} placeholder="نص الرسالة…" maxLength={400} />
          <span className="tiny dim">نفس نموذج «رسالة مباشرة» في ملف المستخدم — تصل كإشعار بريدي داخل التطبيق.</span>
        </div>
      </ConfirmDialog>
    </>
  );
}

/* ───────────────────────── review reports ───────────────────────── */
type ReviewReport = {
  report_id: string;
  status: string;
  reason: string;
  report_body: string | null;
  admin_note: string | null;
  reported_at: string;
  decided_at: string | null;
  rating_id: string;
  rating: number;
  comment: string | null;
  review_status: string;
  order_id: string | null;
  service_name_ar: string | null;
  reporter_id: string;
  reporter_name: string | null;
  reporter_phone: string | null;
  owner_id: string;
  owner_name: string | null;
  owner_warnings: number | null;
  owner_banned: boolean | null;
  provider_id: string;
  provider_name: string | null;
  provider_warnings: number | null;
  provider_banned: boolean | null;
  total_count: number;
};

const RREASON: Record<string, string> = {
  fake: 'تقييم مزيف', insult: 'إساءة', spam: 'سبام', wrong_person: 'شخص خطأ', unfair: 'غير عادل', other: 'أخرى',
};

function ReviewReports({ go }: { go: (p: string) => void }) {
  const toast = useToast();
  const [status, setStatus] = useState('open');
  const [rows, setRows] = useState<ReviewReport[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const [act, setAct] = useState<{ row: ReviewReport; action: string; label: string } | null>(null);
  const [note, setNote] = useState('');
  const [blockDays, setBlockDays] = useState('');

  const load = useCallback(async () => {
    setBusy(true);
    try {
      const data = await rpc<ReviewReport[]>('admin_list_review_reports', { p_status: status, p_page: page, p_page_size: PAGE }, { fresh: true });
      setRows(data);
      setTotal(Number(data[0]?.total_count ?? 0));
      setErr('');
    } catch (e) { setErr(rpcErrorText(e)); } finally { setBusy(false); }
  }, [status, page]);
  useEffect(() => { void load(); }, [load]);

  const pages = Math.max(1, Math.ceil(total / PAGE));
  const needsDays = act?.action.startsWith('ban');

  return (
    <>
      <div className="toolbar">
        <Tabs value={status} onChange={(v) => { setStatus(v); setPage(1); }} options={[
          { value: 'open', label: 'مفتوحة' }, { value: 'actioned', label: 'تم التصرف' }, { value: 'dismissed', label: 'مرفوضة' }, { value: 'all', label: 'الكل' },
        ]} />
        <span className="spacer" />
        <Btn size="sm" variant="ghost" icon="refresh" busy={busy} onClick={() => void load()}>تحديث</Btn>
      </div>
      {err ? <ErrorBlock text={err} retry={() => void load()} /> : null}
      {busy && !rows.length ? <Card><Skel h={140} /></Card> : !rows.length ? (
        <Card><Empty icon="flag" title="لا بلاغات تعليقات" hint="لا أحد أبلغ عن تعليق في هذه القائمة." /></Card>
      ) : (
        <div className="list-cards">
          {rows.map((r) => (
            <Card key={r.report_id}>
              <div className="card-head" style={{ marginBottom: 6 }}>
                <Badge tone={r.status === 'open' ? 'warn' : r.status === 'dismissed' ? 'plain' : 'ok'}>{r.status}</Badge>
                <b>{RREASON[r.reason] ?? r.reason}</b>
                <span className="hint">{r.service_name_ar ?? '—'} · {fmtAgo(r.reported_at)}</span>
                <span className="spacer" />
                <span className="stars small">{'★'.repeat(Number(r.rating) || 0)}<span className="dim">{'★'.repeat(5 - (Number(r.rating) || 0))}</span></span>
              </div>
              <blockquote className="quote small">{r.comment ?? 'بدون تعليق'}</blockquote>
              {r.report_body ? <p className="small muted" style={{ margin: '4px 0 8px' }}>سبب البلاغ: {r.report_body}</p> : null}
              <div className="hstack small muted" style={{ flexWrap: 'wrap', gap: 12 }}>
                <span>المبلّغ: <button className="btn link sm" onClick={() => go(`users?u=${r.reporter_id}`)}>{r.reporter_name ?? '—'}</button></span>
                <span>الكاتب: <button className="btn link sm" onClick={() => go(`users?u=${r.owner_id}`)}>{r.owner_name ?? '—'}</button>
                  {r.owner_warnings ? <span className="badge warn" style={{ marginInlineStart: 6 }}>{r.owner_warnings} تحذير</span> : null}
                  {r.owner_banned ? <span className="badge danger" style={{ marginInlineStart: 6 }}>محظور</span> : null}
                </span>
                <span>المقدم: <button className="btn link sm" onClick={() => go(`users?u=${r.provider_id}`)}>{r.provider_name ?? '—'}</button>
                  {r.provider_warnings ? <span className="badge warn" style={{ marginInlineStart: 6 }}>{r.provider_warnings} تحذير</span> : null}
                </span>
              </div>
              {r.status === 'open' ? (
                <div className="hstack" style={{ marginTop: 10, flexWrap: 'wrap' }}>
                  <Btn size="sm" variant="soft-danger" icon="eyeOff" onClick={() => { setAct({ row: r, action: 'hide_review', label: 'إخفاء التعليق من العرض والمتوسط' }); setNote(''); setBlockDays(''); }}>إخفاء التعليق</Btn>
                  <Btn size="sm" variant="ghost" onClick={() => { setAct({ row: r, action: 'warn_commenter', label: 'تحذير كاتب التعليق' }); setNote(''); setBlockDays(''); }}>تحذير الكاتب</Btn>
                  <Btn size="sm" variant="ghost" onClick={() => { setAct({ row: r, action: 'warn_reporter', label: 'تحذير المبلّغ' }); setNote(''); setBlockDays(''); }}>تحذير المبلّغ</Btn>
                  <Btn size="sm" variant="ghost" icon="block" onClick={() => { setAct({ row: r, action: 'ban_commenter', label: 'حظر كاتب التعليق' }); setNote(''); setBlockDays('7'); }}>حظر الكاتب</Btn>
                  <Btn size="sm" variant="ghost" onClick={() => { setAct({ row: r, action: 'dismiss', label: 'تجاهل البلاغ' }); setNote(''); setBlockDays(''); }}>تجاهل</Btn>
                </div>
              ) : null}
            </Card>
          ))}
        </div>
      )}
      {rows.length > 0 ? <Pager page={page} pages={pages} total={total} onPrev={() => setPage((p) => Math.max(1, p - 1))} onNext={() => setPage((p) => Math.min(pages, p + 1))} /> : null}

      <ConfirmDialog
        open={Boolean(act)}
        title={act?.label ?? ''}
        text="القرار يُسجَّل ويُرسل إشعارًا للطرف المعني عند التحذير أو الحظر."
        confirmLabel="تنفيذ"
        danger={Boolean(act && (act.action.startsWith('ban')))}
        onClose={() => setAct(null)}
        onConfirm={async () => {
          if (!act) return;
          try {
            await rpc('admin_handle_review_report', {
              p_report_id: act.row.report_id,
              p_action: act.action,
              p_note: note.trim() || null,
              p_block_days: needsDays && blockDays ? Number(blockDays) : null,
            });
            toast.push('تم التنفيذ', 'ok');
            setAct(null);
            void load();
          } catch (e) { toast.push(rpcErrorText(e), 'err'); }
        }}
      >
        <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
          <Input value={note} onChange={(e) => setNote(e.target.value)} placeholder="ملاحظة (اختياري)" maxLength={500} />
          {needsDays ? (
            <Select value={blockDays} onChange={(e) => setBlockDays(e.target.value)}>
              {BLOCK_DAYS.map((d) => <option key={d} value={String(d)}>{d} يوم</option>)}
            </Select>
          ) : null}
        </div>
      </ConfirmDialog>
    </>
  );
}

/* ───────────────────────── user blocks ───────────────────────── */
type BlockRow = {
  blocker_id: string;
  blocker_name: string | null;
  blocker_phone: string | null;
  blocked_id: string;
  blocked_name: string | null;
  blocked_phone: string | null;
  workshop_name: string | null;
  created_at: string;
  total_count: number;
};

function UserBlocks({ go }: { go: (p: string) => void }) {
  const [rows, setRows] = useState<BlockRow[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');

  const load = useCallback(async () => {
    setBusy(true);
    try {
      const data = await rpc<BlockRow[]>('admin_list_user_blocks', { p_page: page, p_page_size: 30 }, { fresh: true });
      setRows(data);
      setTotal(Number(data[0]?.total_count ?? 0));
      setErr('');
    } catch (e) { setErr(rpcErrorText(e)); } finally { setBusy(false); }
  }, [page]);
  useEffect(() => { void load(); }, [load]);

  const pages = Math.max(1, Math.ceil(total / 30));

  return (
    <>
      <div className="banner">
        <Icon name="eye" size={16} />
        <span className="grow">
          الحجب بين المستخدمين هو إجراء المستخدم الحر في تطبيق الطلبات — هنا ترى الأنماط (من يحجب من)، وليس للتدخل.
          إذا رأيت نمط حجب كثيف ضد مقدم معيّن فقد يكون دليلًا على مشكلة سلوك.
        </span>
      </div>
      <div className="toolbar">
        <span className="muted small">آخر 30 صف — قابلة للتصفح.</span>
        <span className="spacer" />
        <Btn size="sm" variant="ghost" icon="refresh" busy={busy} onClick={() => void load()}>تحديث</Btn>
      </div>
      {err ? <ErrorBlock text={err} retry={() => void load()} /> : null}
      <Card style={{ padding: 0 }}>
        {busy && !rows.length ? <div style={{ padding: 16 }}><Skel h={100} /></div> : !rows.length ? (
          <Empty icon="eye" title="لا حجب مسجّل" />
        ) : (
          <div className="list">
            {rows.map((r, i) => (
              <div key={r.blocker_id + r.blocked_id + i} className="row-item">
                <button className="btn link sm" onClick={() => go(`users?u=${r.blocker_id}`)}>{r.blocker_name ?? '—'}</button>
                <Icon name="block" size={13} />
                <button className="btn link sm" onClick={() => go(`users?u=${r.blocked_id}`)}>{r.blocked_name ?? '—'}</button>
                {r.workshop_name ? <span className="small muted">· {r.workshop_name}</span> : null}
                <span className="spacer" />
                <span className="tiny dim">{fmtAgo(r.created_at)}</span>
              </div>
            ))}
          </div>
        )}
      </Card>
      {rows.length > 0 ? <Pager page={page} pages={pages} total={total} onPrev={() => setPage((p) => Math.max(1, p - 1))} onNext={() => setPage((p) => Math.min(pages, p + 1))} /> : null}
    </>
  );
}
