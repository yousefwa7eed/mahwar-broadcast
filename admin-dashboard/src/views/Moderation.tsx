import { useCallback, useEffect, useState } from 'react';
import type { ViewProps } from '../App';
import { Badge, Btn, Card, ConfirmDialog, Empty, ErrorBlock, Input, Pager, Skel, Tabs, useToast } from '../components/ui';
import { Icon } from '../components/Icon';
import { rpc, rpcErrorText } from '../lib/rpc';
import { fmtAgo, fmtDateTime, fmtDuration, fmtMeters, fmtNum } from '../lib/format';
import { ROLE_LABEL } from '../lib/constants';

type Tab = 'bans' | 'ratings' | 'frozen';
const PAGE = 25;

/** jsonb من الخادم قد يصل مصفوفة أو نصًا — نطبّعه لعرض موحّد. */
function asStringList(v: unknown): string[] {
  const norm = (x: unknown) => (typeof x === 'string' ? x : x == null ? '' : String(x));
  if (Array.isArray(v)) return v.map(norm).filter(Boolean);
  if (typeof v === 'string' && v.trim()) {
    try {
      const parsed = JSON.parse(v);
      return Array.isArray(parsed) ? parsed.map(norm).filter(Boolean) : [v];
    } catch { return [v]; }
  }
  return [];
}

export function Moderation({ go }: ViewProps) {
  const [tab, setTab] = useState<Tab>('bans');
  return (
    <>
      <Tabs
        value={tab}
        onChange={setTab}
        options={[{ value: 'bans', label: 'سجل الحظر' }, { value: 'ratings', label: 'تقييمات مشكوك فيها' }, { value: 'frozen', label: 'حسابات مجمّدة' }]}
      />
      {tab === 'bans' ? <BanHistory go={go} /> : tab === 'ratings' ? <RatingReviews go={go} /> : <FrozenAccounts />}
    </>
  );
}

/* ───────────────────────── bans ───────────────────────── */
type BanRow = {
  action: string;
  created_at: string;
  target_id: string;
  target_name: string | null;
  target_email: string | null;
  reason: string | null;
  ban_days: number | null;
  banned_until: string | null;
  currently_banned: boolean;
  total_count: number;
};

function BanHistory({ go }: { go: (p: string) => void }) {
  const toast = useToast();
  const [rows, setRows] = useState<BanRow[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const [unban, setUnban] = useState<BanRow | null>(null);

  const load = useCallback(async () => {
    setBusy(true);
    try {
      const data = await rpc<BanRow[]>('admin_ban_history', { p_page: page, p_page_size: PAGE }, { fresh: true });
      setRows(data);
      setTotal(Number(data[0]?.total_count ?? 0));
      setErr('');
    } catch (e) { setErr(rpcErrorText(e)); } finally { setBusy(false); }
  }, [page]);
  useEffect(() => { void load(); }, [load]);

  const pages = Math.max(1, Math.ceil(total / PAGE));

  return (
    <>
      <div className="toolbar">
        <span className="muted small">كل عمليات الحظر ورفع الحظر بتوقيتها وسببها — سجل لا يُحذف.</span>
        <span className="spacer" />
        <Btn size="sm" variant="ghost" icon="refresh" busy={busy} onClick={() => void load()}>تحديث</Btn>
      </div>
      {err ? <ErrorBlock text={err} retry={() => void load()} /> : null}
      <Card style={{ padding: 0 }}>
        {busy && !rows.length ? <div style={{ padding: 16 }}><Skel h={120} /></div> : !rows.length ? (
          <Empty icon="shieldCheck" title="لا عمليات حظر" hint="سجل نظيف." />
        ) : (
          <div className="list">
            {rows.map((r) => (
              <div key={r.target_id + r.created_at + r.action} className="row-item">
                <Badge tone={r.action === 'ban' ? 'danger' : 'ok'}>{r.action === 'ban' ? 'حظر' : 'رفع حظر'}</Badge>
                <button className="grow text-start linklike" onClick={() => go(`users?u=${r.target_id}`)}>
                  <span className="t">{r.target_name ?? '—'}</span>
                  <span className="s"> · {new Date(r.created_at).toLocaleString('ar-EG-u-nu-latn')}{r.ban_days ? ` · ${r.ban_days} يوم` : r.action === 'ban' ? ' · دائم' : ''}</span>
                  {r.reason ? <span className="s"> · {r.reason}</span> : null}
                </button>
                {r.currently_banned ? (
                  <>
                    <Badge tone="danger">محظور الآن</Badge>
                    <Btn size="sm" variant="soft-ok" onClick={() => setUnban(r)}>رفع الحظر</Btn>
                  </>
                ) : r.banned_until ? <span className="tiny dim">انتهى {fmtAgo(r.banned_until)}</span> : null}
              </div>
            ))}
          </div>
        )}
      </Card>
      {rows.length > 0 ? <Pager page={page} pages={pages} total={total} onPrev={() => setPage((p) => Math.max(1, p - 1))} onNext={() => setPage((p) => Math.min(pages, p + 1))} /> : null}

      <ConfirmDialog
        open={Boolean(unban)}
        title="رفع الحظر"
        text={unban ? `سيُرفع الحظر عن ${unban.target_name ?? 'الحساب'} فورًا ويستطيع الدخول من جديد.` : ''}
        confirmLabel="رفع الحظر"
        onClose={() => setUnban(null)}
        onConfirm={async () => {
          if (!unban) return;
          try {
            await rpc('admin_unban_user', { p_user_id: unban.target_id });
            toast.push('تم رفع الحظر', 'ok');
            setUnban(null);
            void load();
          } catch (e) { toast.push(rpcErrorText(e), 'err'); }
        }}
      />
    </>
  );
}

/* ───────────────────────── rating reviews ───────────────────────── */
type RatingRow = {
  rating_id: string;
  order_id: string;
  provider_id: string;
  provider_name: string | null;
  owner_id: string;
  owner_name: string | null;
  rating: number;
  comment: string | null;
  review_status: string;
  review_reasons: unknown;
  order_duration_seconds: number | null;
  tracking_points: number | null;
  moved_meters: number | null;
  service_name_ar: string | null;
  rating_created_at: string;
  total_count: number;
};

function RatingReviews({ go }: { go: (p: string) => void }) {
  const toast = useToast();
  const [status, setStatus] = useState('pending');
  const [rows, setRows] = useState<RatingRow[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const [noteFor, setNoteFor] = useState<{ row: RatingRow; decision: 'approve' | 'reject' } | null>(null);
  const [note, setNote] = useState('');

  const load = useCallback(async () => {
    setBusy(true);
    try {
      const data = await rpc<RatingRow[]>('admin_list_rating_reviews', { p_status: status, p_page: page, p_page_size: 20 }, { fresh: true });
      setRows(data);
      setTotal(Number(data[0]?.total_count ?? 0));
      setErr('');
    } catch (e) { setErr(rpcErrorText(e)); } finally { setBusy(false); }
  }, [status, page]);
  useEffect(() => { void load(); }, [load]);

  const pages = Math.max(1, Math.ceil(total / 20));

  const decide = async () => {
    if (!noteFor) return;
    try {
      await rpc('admin_decide_rating', { p_rating_id: noteFor.row.rating_id, p_decision: noteFor.decision, p_note: note.trim() || null });
      toast.push(noteFor.decision === 'approve' ? 'اعتُمد التقييم' : 'رُفض التقييم', 'ok');
      setNoteFor(null); setNote('');
      void load();
    } catch (e) { toast.push(rpcErrorText(e), 'err'); }
  };

  const REASON: Record<string, string> = {
    fast: 'تقييم سريع جدًا', short_duration: 'مدة الطلب قصيرة', no_tracking: 'لا تتبّع حركة', no_movement: 'لم يتحرك المقدم', no_photos: 'لا صور',
    suspicious: 'أنماط مشبوهة',
  };

  return (
    <>
      <div className="toolbar">
        <Tabs value={status} onChange={(v) => { setStatus(v); setPage(1); }} options={[
          { value: 'pending', label: 'بانتظار المراجعة' },
          { value: 'approved', label: 'معتمدة' },
          { value: 'rejected', label: 'مرفوضة' },
          { value: 'all', label: 'الكل' },
        ]} />
        <span className="spacer" />
        <Btn size="sm" variant="ghost" icon="refresh" busy={busy} onClick={() => void load()}>تحديث</Btn>
      </div>
      {err ? <ErrorBlock text={err} retry={() => void load()} /> : null}
      {busy && !rows.length ? <Card><Skel h={140} /></Card> : !rows.length ? (
        <Card><Empty icon="star" title="لا تقييمات في هذه القائمة" hint="التقييمات تُصعد تلقائيًا عند مؤشرات تحايل (سرعة، عدم حركة، عدم حضور)." /></Card>
      ) : (
        <div className="list-cards">
          {rows.map((r) => (
            <Card key={r.rating_id}>
              <div className="card-head" style={{ marginBottom: 8 }}>
                <span className="stars" aria-label={`${r.rating} من 5`}>{'★'.repeat(r.rating)}<span className="dim">{'★'.repeat(5 - r.rating)}</span></span>
                <Badge tone={r.review_status === 'pending' ? 'warn' : r.review_status === 'approved' ? 'ok' : 'danger'}>
                  {r.review_status === 'pending' ? 'بانتظار' : r.review_status === 'approved' ? 'معتمد' : 'مرفوض'}
                </Badge>
                <span className="hint">{r.service_name_ar ?? '—'} · {fmtAgo(r.rating_created_at)}</span>
                <span className="spacer" />
                <button className="btn link sm" onClick={() => go(`users?u=${r.provider_id}`)}>{r.provider_name ?? 'المقدم'}</button>
                <span className="dim">←</span>
                <button className="btn link sm" onClick={() => go(`users?u=${r.owner_id}`)}>{r.owner_name ?? 'المالك'}</button>
              </div>
              {r.comment ? <p className="small" style={{ margin: '2px 0 8px' }}>{r.comment}</p> : <p className="small dim" style={{ margin: '2px 0 8px' }}>بدون تعليق</p>}
              <div className="hstack small muted" style={{ flexWrap: 'wrap', gap: 12 }}>
                <span title="مدة الطلب">⏱ {r.order_duration_seconds != null ? fmtDuration(r.order_duration_seconds) : '—'}</span>
                <span title="نقاط التتبّع">📍 {fmtNum(r.tracking_points)} نقطة</span>
                <span title="المسافة">🚗 {fmtMeters(r.moved_meters)}</span>
                <span>طلب {fmtDateTime(r.rating_created_at)}</span>
              </div>
              {(() => {
                const reasons = asStringList(r.review_reasons);
                return reasons.length ? (
                  <div className="chips-row" style={{ marginTop: 8 }}>
                    {reasons.map((x) => <span key={x} className="badge warn">{REASON[x] ?? x}</span>)}
                  </div>
                ) : null;
              })()}
              {r.review_status === 'pending' ? (
                <div className="hstack" style={{ marginTop: 10 }}>
                  <Btn size="sm" variant="soft-ok" icon="check" onClick={() => { setNoteFor({ row: r, decision: 'approve' }); setNote(''); }}>اعتماد</Btn>
                  <Btn size="sm" variant="soft-danger" icon="x" onClick={() => { setNoteFor({ row: r, decision: 'reject' }); setNote(''); }}>رفض (يُخفى من المتوسط)</Btn>
                </div>
              ) : null}
            </Card>
          ))}
        </div>
      )}
      {rows.length > 0 ? <Pager page={page} pages={pages} total={total} onPrev={() => setPage((p) => Math.max(1, p - 1))} onNext={() => setPage((p) => Math.min(pages, p + 1))} /> : null}

      <ConfirmDialog
        open={Boolean(noteFor)}
        title={noteFor?.decision === 'approve' ? 'اعتماد التقييم' : 'رفض التقييم'}
        text={noteFor?.decision === 'approve' ? 'سيُحتسب التقييم في متوسط المقدم ويظهر للجميع.' : 'سيُخفى التقييم ولا يُحتسب في المتوسط.'}
        confirmLabel={noteFor?.decision === 'approve' ? 'اعتماد' : 'رفض'}
        danger={noteFor?.decision === 'reject'}
        onClose={() => setNoteFor(null)}
        onConfirm={decide}
      >
        <Input value={note} onChange={(e) => setNote(e.target.value)} placeholder="ملاحظة داخلية (اختياري)" maxLength={500} />
      </ConfirmDialog>
    </>
  );
}

/* ───────────────────────── frozen accounts ───────────────────────── */
type FrozenRow = {
  user_id: string;
  full_name: string | null;
  phone_number: string | null;
  role: string;
  workshop_name: string | null;
  address: string | null;
  frozen_at: string;
  reason_code: string | null;
  reason_text: string | null;
  total_count: number;
};

function FrozenAccounts() {
  const toast = useToast();
  const [rows, setRows] = useState<FrozenRow[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const [search, setSearch] = useState('');
  const [q, setQ] = useState('');
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const [del, setDel] = useState<FrozenRow | null>(null);

  const load = useCallback(async () => {
    setBusy(true);
    try {
      const data = await rpc<FrozenRow[]>('admin_list_frozen_accounts', { p_page: page, p_page_size: PAGE, p_search: q || null }, { fresh: true });
      setRows(data);
      setTotal(Number(data[0]?.total_count ?? 0));
      setErr('');
    } catch (e) { setErr(rpcErrorText(e)); } finally { setBusy(false); }
  }, [page, q]);
  useEffect(() => { void load(); }, [load]);
  useEffect(() => {
    const t = window.setTimeout(() => { setPage(1); setQ(search.trim()); }, 350);
    return () => window.clearTimeout(t);
  }, [search]);

  const pages = Math.max(1, Math.ceil(total / PAGE));

  return (
    <>
      <div className="banner warn">
        <Icon name="lock" size={16} />
        <span className="grow">التجميد إجراء المستخدم نفسه (خروج آمن). الحذف النهائي هنا لا يمكن التراجع عنه ويشمل بياناته كاملة.</span>
      </div>
      <div className="toolbar">
        <div className="search-inline">
          <Icon name="search" size={15} />
          <input value={search} onChange={(e) => setSearch(e.target.value)} placeholder="اسم، هاتف…" />
        </div>
        <span className="spacer" />
        <Btn size="sm" variant="ghost" icon="refresh" busy={busy} onClick={() => void load()}>تحديث</Btn>
      </div>
      {err ? <ErrorBlock text={err} retry={() => void load()} /> : null}
      <Card style={{ padding: 0 }}>
        {busy && !rows.length ? <div style={{ padding: 16 }}><Skel h={100} /></div> : !rows.length ? (
          <Empty icon="shieldCheck" title="لا حسابات مجمّدة" hint="الجيد أن لا أحد قرر الرحيل." />
        ) : (
          <div className="list">
            {rows.map((r) => (
              <div key={r.user_id + r.frozen_at} className="row-item">
                <Badge tone={r.role === 'provider' ? 'teal' : 'info'}>{ROLE_LABEL[r.role] ?? r.role}</Badge>
                <span className="grow">
                  <span className="t">{r.full_name ?? '—'} {r.workshop_name ? `· ${r.workshop_name}` : ''}</span>
                  <span className="s"> · <span dir="ltr">{r.phone_number ?? ''}</span> · جُمّد {fmtAgo(r.frozen_at)} · {r.reason_code ?? 'بدون سبب'}{r.reason_text ? ` — ${r.reason_text}` : ''}</span>
                </span>
                <Btn size="sm" variant="soft-danger" icon="trash" onClick={() => setDel(r)}>حذف نهائي</Btn>
              </div>
            ))}
          </div>
        )}
      </Card>
      {rows.length > 0 ? <Pager page={page} pages={pages} total={total} onPrev={() => setPage((p) => Math.max(1, p - 1))} onNext={() => setPage((p) => Math.min(pages, p + 1))} /> : null}

      <ConfirmDialog
        open={Boolean(del)}
        title="حذف نهائي"
        text={del ? `سيُحذف حساب ${del.full_name ?? del.phone_number ?? ''} وبياناته نهائيًا. لا يمكن التراجع.` : ''}
        confirmLabel="احذف نهائيًا"
        danger
        onClose={() => setDel(null)}
        onConfirm={async () => {
          if (!del) return;
          try {
            await rpc('admin_delete_frozen_account', { p_user_id: del.user_id });
            toast.push('حُذف الحساب نهائيًا', 'ok');
            setDel(null);
            void load();
          } catch (e) { toast.push(rpcErrorText(e), 'err'); }
        }}
      />
    </>
  );
}
