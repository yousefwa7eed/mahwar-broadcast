import { useCallback, useEffect, useState } from 'react';
import type { ViewProps } from '../App';
import { Badge, Btn, Card, CardHead, Empty, ErrorBlock, Field, Input, Pager, Select, Skel, useToast } from '../components/ui';
import { Icon } from '../components/Icon';
import { rpc, rpcErrorText } from '../lib/rpc';
import { supabase } from '../lib/supabase';
import { download, stamp, toCsv } from '../lib/exporter';
import { fmtAgo, fmtDateTime, fmtNum } from '../lib/format';

const ROLE_OPTS = [{ v: '', l: 'كل الأدوار' }, { v: 'car_owner', l: 'أصحاب السيارات' }, { v: 'provider', l: 'المقدمون' }];
const STATUS_OPTS = ['', 'pending', 'priced', 'confirmed', 'awaiting_completion', 'completed', 'cancelled', 'rejected_by_provider', 'rejected_by_owner'];

export function Exports(_: ViewProps) {
  const toast = useToast();
  const [userRole, setUserRole] = useState('');
  const [userSearch, setUserSearch] = useState('');
  const [orderStatus, setOrderStatus] = useState('');
  const [orderSearch, setOrderSearch] = useState('');
  const [busy, setBusy] = useState('');
  const [from, setFrom] = useState('');
  const [to, setTo] = useState('');

  const exportUsers = async () => {
    setBusy('users');
    try {
      const rows = await rpc<Record<string, unknown>[]>('admin_export_users', { p_search: userSearch.trim() || null, p_role: userRole || null }, { fresh: true });
      download(`mahwar-users-${stamp()}.csv`, toCsv(rows));
      toast.push(`صُدّر ${fmtNum(rows.length)} مستخدمًا`, 'ok');
    } catch (e) { toast.push(rpcErrorText(e), 'err'); } finally { setBusy(''); }
  };

  const exportOrders = async () => {
    setBusy('orders');
    try {
      const rows = await rpc<Record<string, unknown>[]>('admin_export_orders', { p_status: orderStatus || null, p_search: orderSearch.trim() || null }, { fresh: true });
      download(`mahwar-orders-${stamp()}.csv`, toCsv(rows));
      toast.push(`صُدّر ${fmtNum(rows.length)} طلبًا`, 'ok');
    } catch (e) { toast.push(rpcErrorText(e), 'err'); } finally { setBusy(''); }
  };

  const exportActivity = async () => {
    setBusy('activity');
    try {
      const data = await rpc<Record<string, unknown>[]>('admin_activity_export', {
        p_from: from ? new Date(from).toISOString() : null,
        p_to: to ? new Date(`${to}T23:59:59`).toISOString() : null,
      }, { fresh: true });
      const arr = Array.isArray(data) ? data : Array.isArray((data as any)?.rows) ? (data as any).rows : null;
      if (!arr) throw new Error('NO_ROWS');
      download(`mahwar-activity-${stamp()}.csv`, toCsv(arr));
      toast.push(`صُدّر ${fmtNum(arr.length)} صفًا`, 'ok');
    } catch (e) { toast.push(rpcErrorText(e), 'err'); } finally { setBusy(''); }
  };

  return (
    <>
      <div className="grid k3" style={{ gap: 12 }}>
        <Card>
          <CardHead icon="users" title="تصدير المستخدمين" hint="CSV بترميز Excel" />
          <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
            <Field label="الدور"><Select value={userRole} onChange={(e) => setUserRole(e.target.value)}>{ROLE_OPTS.map((o) => <option key={o.v} value={o.v}>{o.l}</option>)}</Select></Field>
            <Field label="بحث (اسم/هاتف)"><Input value={userSearch} onChange={(e) => setUserSearch(e.target.value)} /></Field>
            <Btn size="sm" icon="download" busy={busy === 'users'} onClick={() => void exportUsers()}>تنزيل CSV</Btn>
          </div>
        </Card>

        <Card>
          <CardHead icon="clipboard" title="تصدير الطلبات" hint="CSV بكل الأعمدة" />
          <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
            <Field label="الحالة">
              <Select value={orderStatus} onChange={(e) => setOrderStatus(e.target.value)}>
                {STATUS_OPTS.map((s) => <option key={s || 'any'} value={s}>{s || 'كل الحالات'}</option>)}
              </Select>
            </Field>
            <Field label="بحث"><Input value={orderSearch} onChange={(e) => setOrderSearch(e.target.value)} /></Field>
            <Btn size="sm" icon="download" busy={busy === 'orders'} onClick={() => void exportOrders()}>تنزيل CSV</Btn>
          </div>
        </Card>

        <Card>
          <CardHead icon="activity" title="تصدير النشاط" hint="زيارات ودقائق لكل مستخدم" />
          <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
            <Field label="من"><Input type="date" value={from} onChange={(e) => setFrom(e.target.value)} /></Field>
            <Field label="إلى"><Input type="date" value={to} onChange={(e) => setTo(e.target.value)} /></Field>
            <Btn size="sm" icon="download" busy={busy === 'activity'} onClick={() => void exportActivity()}>تنزيل CSV</Btn>
          </div>
        </Card>
      </div>

      <AiReports />
    </>
  );
}

type AiReport = {
  id: string;
  period_from: string;
  period_to: string;
  status: string;
  model: string | null;
  files: unknown;
  summary: string | null;
  users_count: number | null;
  complaints_count: number | null;
  orders_count: number | null;
  created_at: string;
  finished_at: string | null;
  total_count: number;
};

function AiReports() {
  const toast = useToast();
  const [rows, setRows] = useState<AiReport[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const [open, setOpen] = useState<AiReport | null>(null);
  const [detail, setDetail] = useState<any>(null);

  const load = useCallback(async () => {
    setBusy(true);
    try {
      const data = await rpc<AiReport[]>('admin_list_ai_reports', { p_page: page, p_page_size: 10 }, { fresh: true });
      setRows(data);
      setTotal(Number(data[0]?.total_count ?? 0));
      setErr('');
    } catch (e) { setErr(rpcErrorText(e)); } finally { setBusy(false); }
  }, [page]);
  useEffect(() => { void load(); }, [load]);

  const pages = Math.max(1, Math.ceil(total / 10));

  const openReport = async (r: AiReport) => {
    setOpen(r); setDetail(null);
    try {
      const d = await rpc<any>('admin_get_ai_report', { p_id: r.id }, { fresh: true });
      setDetail(d);
    } catch (e) { toast.push(rpcErrorText(e), 'err'); }
  };

  const files = (f: unknown): string[] => {
    if (!f) return [];
    if (Array.isArray(f)) return f.map((x) => typeof x === 'string' ? x : (x?.path ?? x?.name ?? '')).filter(Boolean);
    if (typeof f === 'object') return Object.values(f as Record<string, unknown>).map(String);
    return [String(f)];
  };

  const openFile = async (path: string) => {
    const { data, error } = await supabase.storage.from('weekly-reports').createSignedUrl(path, 3600);
    if (error || !data?.signedUrl) { toast.push('تعذّر إنشاء رابط للملف', 'err'); return; }
    window.open(data.signedUrl, '_blank');
  };

  return (
    <Card>
      <CardHead icon="spark" title="تقارير الذكاء الأسبوعية" hint="ملفات PDF/HTML محفوظة في الخزنة" right={<Btn size="sm" variant="ghost" icon="refresh" busy={busy} onClick={() => void load()}>تحديث</Btn>} />
      {err ? <ErrorBlock text={err} retry={() => void load()} /> : null}
      {busy && !rows.length ? <Skel h={80} /> : !rows.length ? (
        <Empty icon="spark" title="لا تقارير بعد" hint="تُنشأ تلقائيًا أسبوعيًا وتظهر هنا." />
      ) : (
        <div className="list">
          {rows.map((r) => (
            <button key={r.id} className="row-item row-btn" onClick={() => void openReport(r)}>
              <Badge tone={r.status === 'ready' || r.status === 'done' ? 'ok' : r.status === 'failed' ? 'danger' : 'warn'}>{r.status}</Badge>
              <span className="grow">
                <span className="t">{fmtDateTime(r.period_from)} → {fmtDateTime(r.period_to)}</span>
                <span className="s"> · {r.model ?? '—'} · {fmtNum(r.users_count)} مستخدم · {fmtNum(r.orders_count)} طلب · {fmtNum(r.complaints_count)} شكوى</span>
              </span>
              <span className="tiny dim">{fmtAgo(r.created_at)}</span>
            </button>
          ))}
        </div>
      )}
      {rows.length > 0 ? <Pager page={page} pages={pages} total={total} onPrev={() => setPage((p) => Math.max(1, p - 1))} onNext={() => setPage((p) => Math.min(pages, p + 1))} /> : null}

      {open ? (
        <div className="overlay" onMouseDown={(e) => { if (e.target === e.currentTarget) setOpen(null); }}>
          <aside className="drawer" style={{ maxWidth: 720 }}>
            <div className="drawer-head">
              <div className="titles">
                <h2>تقرير {fmtDateTime(open.period_from)}</h2>
                <div className="sub"><span>{open.model ?? '—'}</span><span>{open.status}</span></div>
              </div>
              <Btn size="sm" variant="ghost" icon="x" onClick={() => setOpen(null)} />
            </div>
            <div className="drawer-body">
              {!detail ? <Skel h={120} /> : (
                <>
                  {files(detail.files ?? open.files).length ? (
                    <Card>
                      <b className="small">الملفات</b>
                      <div className="list" style={{ marginTop: 6 }}>
                        {files(detail.files ?? open.files).map((f) => (
                          <div key={f} className="row-item">
                            <Icon name="clipboard" size={14} />
                            <span className="grow mono small" dir="ltr">{f}</span>
                            <Btn size="sm" variant="ghost" icon="external" onClick={() => void openFile(f)}>فتح</Btn>
                          </div>
                        ))}
                      </div>
                    </Card>
                  ) : null}
                  <Card>
                    <b className="small">الملخص</b>
                    <p className="small" style={{ whiteSpace: 'pre-wrap', marginTop: 6 }}>{detail.summary ?? open.summary ?? 'لا ملخص.'}</p>
                  </Card>
                </>
              )}
            </div>
          </aside>
        </div>
      ) : null}
    </Card>
  );
}
