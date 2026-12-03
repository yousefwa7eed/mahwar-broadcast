import { useCallback, useEffect, useMemo, useState } from 'react';
import type { ViewProps } from '../App';
import { Badge, Btn, Card, ConfirmDialog, Drawer, Empty, ErrorBlock, Field, Input, LoadingBlock, Pager, Skel, useToast } from '../components/ui';
import { DataTable, type Column } from '../components/DataTable';
import { Icon } from '../components/Icon';
import { isMissingFunctionError, rpc, rpcErrorText } from '../lib/rpc';
import { ensureAll } from '../lib/capabilities';
import { fmtAgo, fmtDateTime, fmtMoney, fmtNum } from '../lib/format';
import { ORDER_STATUS, ROLE_LABEL } from '../lib/constants';
import { download, stamp, toCsv } from '../lib/exporter';

type OrderRow = {
  id: string;
  service: string | null;
  status: string;
  offered_price: number | null;
  currency: string | null;
  owner_name: string | null;
  provider_name: string | null;
  owner_phone: string | null;
  car_title: string | null;
  address_text: string | null;
  eta_minutes: number | null;
  notes: string | null;
  provider_notes: string | null;
  attachments_count: number;
  provider_attachments_count: number;
  share_phone: boolean;
  created_at: string;
  updated_at: string;
  total_count: number;
};

const PAGE_SIZE = 25;
const FILTERS = ['all', 'pending', 'priced', 'confirmed', 'awaiting_completion', 'completed', 'cancelled'] as const;

export function Orders({ route, go }: ViewProps) {
  const toast = useToast();
  const [rows, setRows] = useState<OrderRow[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const [status, setStatus] = useState<string>(route.params.get('status') ?? 'all');
  const [search, setSearch] = useState('');
  const [q, setQ] = useState('');
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const [openId, setOpenId] = useState<string | null>(null);
  const [exporting, setExporting] = useState(false);

  const load = useCallback(async () => {
    setBusy(true);
    try {
      const data = await rpc<OrderRow[]>(
        'admin_list_orders',
        { p_page: page, p_page_size: PAGE_SIZE, p_status: status === 'all' ? null : status, p_search: q || null },
        { fresh: true },
      );
      setRows(data);
      setTotal(Number(data[0]?.total_count ?? 0));
      setErr('');
    } catch (e) {
      setErr(rpcErrorText(e));
    } finally {
      setBusy(false);
    }
  }, [page, status, q]);

  useEffect(() => { void load(); }, [load]);
  useEffect(() => {
    const t = window.setTimeout(() => { setPage(1); setQ(search.trim()); }, 350);
    return () => window.clearTimeout(t);
  }, [search]);
  useEffect(() => {
    const oid = route.params.get('o');
    if (oid) setOpenId(oid);
  }, [route]);

  const pages = Math.max(1, Math.ceil(total / PAGE_SIZE));

  const columns: Column<OrderRow>[] = useMemo(() => [
    {
      key: 'id', label: 'الطلب', sort: (a, b) => a.created_at.localeCompare(b.created_at),
      render: (r) => (
        <span className="cell-stack">
          <b>{r.service ?? 'خدمة'}</b>
          <span className="mono dim tiny" dir="ltr">#{r.id.slice(0, 8)}</span>
        </span>
      ),
    },
    {
      key: 'status', label: 'الحالة', sort: (a, b) => a.status.localeCompare(b.status),
      render: (r) => <Badge tone={ORDER_STATUS[r.status]?.tone ?? ''}>{ORDER_STATUS[r.status]?.label ?? r.status}</Badge>,
    },
    { key: 'owner', label: 'المالك', render: (r) => <span className="cell-stack"><b>{r.owner_name ?? '—'}</b><span className="tiny dim" dir="ltr">{r.owner_phone ?? ''}</span></span> },
    { key: 'provider', label: 'المقدم', render: (r) => r.provider_name ?? <span className="dim">—</span> },
    {
      key: 'price', label: 'السعر', align: 'end',
      sort: (a, b) => (a.offered_price ?? 0) - (b.offered_price ?? 0),
      render: (r) => r.offered_price != null ? <b>{fmtMoney(r.offered_price, r.currency ?? 'ج.م')}</b> : <span className="dim">—</span>,
    },
    { key: 'car', label: 'السيارة', render: (r) => <span className="small">{r.car_title ?? '—'}</span> },
    {
      key: 'att', label: 'مرفقات', align: 'end',
      sort: (a, b) => a.attachments_count - b.attachments_count,
      render: (r) => <span className="small">{r.attachments_count + r.provider_attachments_count || '—'}</span>,
    },
    {
      key: 'created', label: 'التوقيت', align: 'end',
      sort: (a, b) => a.created_at.localeCompare(b.created_at),
      render: (r) => <span className="cell-stack" style={{ alignItems: 'flex-end' }}><b>{fmtAgo(r.created_at)}</b><span className="tiny dim">{fmtDateTime(r.created_at)}</span></span>,
    },
  ], []);

  const open = rows.find((r) => r.id === openId) ?? null;

  const exportCsv = async () => {
    setExporting(true);
    try {
      const all = await rpc<OrderRow[]>('admin_export_orders', { p_status: status === 'all' ? null : status, p_search: q || null }, { fresh: true });
      download(`mahwar-orders-${stamp()}.csv`, toCsv(all as unknown as Record<string, unknown>[]));
      toast.push(`تم تصدير ${all.length} طلبًا`, 'ok');
    } catch (e) {
      download(`mahwar-orders-page-${stamp()}.csv`, toCsv(rows as unknown as Record<string, unknown>[]));
      toast.push(`تعذّر التصدير الكامل (${rpcErrorText(e)}) — صدّرت الصفحة الحالية`, 'info');
    } finally {
      setExporting(false);
    }
  };

  return (
    <>
      <div className="toolbar">
        <div className="search-inline">
          <Icon name="search" size={15} />
          <input value={search} onChange={(e) => setSearch(e.target.value)} placeholder="رقم الطلب، المالك، العنوان…" />
        </div>
        <div className="chips-row">
          {FILTERS.map((f) => (
            <button key={f} className={`chip ${status === f ? 'on' : ''}`} onClick={() => { setStatus(f); setPage(1); }}>
              {f === 'all' ? 'الكل' : ORDER_STATUS[f]?.label ?? f}
            </button>
          ))}
        </div>
        <span className="spacer" />
        <Btn size="sm" variant="ghost" icon="refresh" busy={busy} onClick={() => void load()}>تحديث</Btn>
        <Btn size="sm" variant="ghost" icon="download" busy={exporting} onClick={() => void exportCsv()}>CSV</Btn>
      </div>

      {err ? <ErrorBlock text={err} retry={() => void load()} /> : null}

      <Card style={{ padding: 0 }}>
        {busy && rows.length === 0 ? (
          <div style={{ padding: 16, display: 'flex', flexDirection: 'column', gap: 10 }}>
            {Array.from({ length: 8 }).map((_, i) => <Skel key={i} h={18} />)}
          </div>
        ) : rows.length === 0 ? (
          <Empty icon="clipboard" title="لا طلبات مطابقة" hint="جرّب فلترًا آخر أو امسح البحث." />
        ) : (
          <DataTable rows={rows} cols={columns} rowKey={(r) => r.id} onRow={(r) => setOpenId(r.id)} />
        )}
      </Card>

      {rows.length > 0 ? (
        <Pager page={page} pages={pages} total={total} onPrev={() => setPage((p) => Math.max(1, p - 1))} onNext={() => setPage((p) => Math.min(pages, p + 1))} />
      ) : null}

      <OrderDrawer orderId={openId} order={open} onClose={() => setOpenId(null)} onChanged={() => void load()} go={go} />
    </>
  );
}

const EVENT_LABEL: Record<string, string> = {
  notified: 'أُرسل الطلب للمقدم',
  viewed: 'اطّلاع المقدم',
  priced: 'عرض سعر',
  confirmed: 'تأكيد الطلب',
  completed: 'إتمام',
  rejected_provider: 'رفض المقدم',
  rejected_owner: 'رفض المالك',
  cancelled: 'إلغاء',
  completion_requested: 'المقدم طلب الإتمام',
};

const REVISION_STATUS: Record<string, string> = {
  pending: 'بانتظار قرار المالك',
  approved: 'اعتُمد — السعر النهائي هو الجديد',
  rejected: 'رُفض',
};

type OrderDetail = {
  order: {
    id: string;
    status: string;
    service: string | null;
    offered_price: number | null;
    currency: string | null;
    car_make: string | null;
    car_model: string | null;
    car_year: number | null;
    car_title: string | null;
    address_text: string | null;
    notes: string | null;
    provider_notes: string | null;
    eta_minutes: number | null;
    share_phone: boolean;
    auto_cancel: boolean;
    respond_deadline: string | null;
    dispatch_mode: string | null;
    pricing_mode: string | null;
    created_at: string;
    updated_at: string;
    completion_requested_at: string | null;
    completion_confirmed_at: string | null;
    attachments: string[];
    provider_attachments: string[];
  };
  owner: { id: string; name: string | null; phone: string | null; role: string | null };
  provider: { id: string; name: string | null; phone: string | null; workshop_name: string | null } | null;
  unit: { id: string; label: string | null; make: string | null; model: string | null; year: number | null; plate_number: string | null; status: string } | null;
  events: { event: string; actor_id: string | null; actor_name: string | null; created_at: string }[];
  price_revision: {
    old_price: number;
    new_price: number;
    reason: string;
    status: string;
    provider_choice: string | null;
    decided_at: string | null;
    created_at: string;
    attachments: string[];
  } | null;
  rating: { rating: number; comment: string | null; review_status: string; created_at: string } | null;
};

function AttachmentLinks({ title, urls }: { title: string; urls: string[] | null | undefined }) {
  if (!urls?.length) return null;
  return (
    <div style={{ marginTop: 8 }}>
      <b className="small">{title}</b>
      <div className="hstack" style={{ flexWrap: 'wrap', marginTop: 6, gap: 8 }}>
        {urls.map((u, i) => (
          <a key={u + i} className="btn ghost sm" href={u} target="_blank" rel="noreferrer">
            <Icon name="external" size={13} /> صورة {i + 1}
          </a>
        ))}
      </div>
    </div>
  );
}

function OrderDrawer({ orderId, order, onClose, onChanged, go }: {
  orderId: string | null;
  order: OrderRow | null;
  onClose: () => void;
  onChanged: () => void;
  go: (p: string) => void;
}) {
  const toast = useToast();
  const [detail, setDetail] = useState<OrderDetail | null>(null);
  const [loadErr, setLoadErr] = useState('');
  const [missing, setMissing] = useState(false);
  const [caps, setCaps] = useState<Record<string, boolean>>({});
  const [note, setNote] = useState('');
  const [busy, setBusy] = useState('');
  const [confirmClose, setConfirmClose] = useState(false);
  const [confirmCancel, setConfirmCancel] = useState(false);
  const [cancelReason, setCancelReason] = useState('');
  const [msg, setMsg] = useState<{ to: 'owner' | 'provider'; id: string; name: string; title: string; body: string } | null>(null);

  useEffect(() => {
    if (!orderId) { setDetail(null); setLoadErr(''); setMissing(false); return; }
    setDetail(null); setLoadErr(''); setMissing(false); setNote(''); setMsg(null);
    setConfirmCancel(false); setCancelReason('');
    void rpc<OrderDetail>('admin_order_detail', { p_order_id: orderId }, { fresh: true })
      .then(setDetail)
      .catch((e) => {
        if (isMissingFunctionError(e)) setMissing(true);
        setLoadErr(rpcErrorText(e));
      });
    void ensureAll(['admin_force_close_order', 'admin_force_cancel_order']).then(setCaps);
  }, [orderId]);

  if (!orderId) return <Drawer open={false} onClose={onClose} head={null} body={null} />;

  const o = detail?.order ?? null;
  const status = o?.status ?? order?.status ?? '';
  const active = ['pending', 'priced', 'confirmed', 'awaiting_completion'].includes(status);

  const send = async () => {
    if (!msg || !msg.title.trim() || !msg.body.trim()) return;
    setBusy('msg');
    try {
      await rpc('admin_send_targeted_messages', { p_user_ids: [msg.id], p_title: msg.title.trim(), p_body: msg.body.trim() });
      toast.push(`أُرسلت الرسالة إلى ${msg.name}`, 'ok');
      setMsg(null);
    } catch (e) {
      toast.push(rpcErrorText(e), 'err');
    } finally { setBusy(''); }
  };

  return (
    <Drawer
      open
      onClose={onClose}
      head={
        <>
          <h2>
            {o?.service ?? order?.service ?? 'طلب'}{' '}
            {status ? <Badge tone={ORDER_STATUS[status]?.tone ?? ''}>{ORDER_STATUS[status]?.label ?? status}</Badge> : null}
          </h2>
          <div className="sub">
            <span className="mono dim" dir="ltr">#{orderId}</span>
            <span>أُنشئ {fmtAgo(o?.created_at ?? order?.created_at)}</span>
            <span>آخر تحديث {fmtAgo(o?.updated_at ?? order?.updated_at)}</span>
          </div>
        </>
      }
      body={
        <>
          {missing ? (
            <div className="banner danger">
              <Icon name="alert" size={16} />
              <span className="grow">
                تفاصيل الطلب الكاملة (السجل الزمني، مراجعة السعر، المرفقات، معرّفات الطرفين) تحتاج تطبيق
                ملف <span className="mono" dir="ltr">supabase/pending/admin_fixes_2026-11-30.sql</span>{' '}
                من SQL Editor مرة واحدة، ثم إعادة فتح الطلب.
              </span>
            </div>
          ) : loadErr ? (
            <ErrorBlock text={loadErr} retry={() => { setLoadErr(''); setMissing(false); void rpc<OrderDetail>('admin_order_detail', { p_order_id: orderId }, { fresh: true }).then(setDetail).catch((e) => { if (isMissingFunctionError(e)) setMissing(true); setLoadErr(rpcErrorText(e)); }); }} />
          ) : null}

          {!detail ? (
            loadErr || missing ? (
              order ? (
                <Card>
                  <div className="kv">
                    <dt>المالك</dt><dd>{order.owner_name ?? '—'}{order.owner_phone ? <span className="tiny dim" dir="ltr"> · {order.owner_phone}</span> : null}</dd>
                    <dt>المقدم</dt><dd>{order.provider_name ?? '—'}</dd>
                    <dt>السعر</dt><dd>{order.offered_price != null ? fmtMoney(order.offered_price, order.currency ?? 'ج.م') : '—'}</dd>
                    <dt>العنوان</dt><dd>{order.address_text ?? '—'}</dd>
                  </div>
                </Card>
              ) : null
            ) : (
              <LoadingBlock rows={6} />
            )
          ) : (
            <>
              <div className="grid k2" style={{ gap: 10 }}>
                <Card>
                  <b className="small">المالك</b>
                  <div className="kv" style={{ marginTop: 6 }}>
                    <dt>الاسم</dt><dd>{detail.owner.name ?? '—'}</dd>
                    <dt>الهاتف</dt><dd className="mono" dir="ltr">{detail.owner.phone ?? '—'}</dd>
                    <dt>الدور</dt><dd>{ROLE_LABEL[detail.owner.role ?? ''] ?? detail.owner.role ?? '—'}</dd>
                  </div>
                  <div className="hstack" style={{ marginTop: 8, flexWrap: 'wrap' }}>
                    <Btn size="sm" variant="link" onClick={() => { go(`users?u=${detail.owner.id}`); onClose(); }}>ملف المستخدم</Btn>
                    <Btn size="sm" variant="ghost" icon="send" onClick={() => setMsg({ to: 'owner', id: detail.owner.id, name: detail.owner.name ?? 'المالك', title: '', body: '' })}>رسالة للمالك</Btn>
                  </div>
                </Card>
                <Card>
                  <b className="small">المقدم</b>
                  {detail.provider ? (
                    <>
                      <div className="kv" style={{ marginTop: 6 }}>
                        <dt>الاسم</dt><dd>{detail.provider.name ?? '—'}</dd>
                        {detail.provider.workshop_name ? <><dt>الورشة</dt><dd>{detail.provider.workshop_name}</dd></> : null}
                        <dt>الهاتف</dt><dd className="mono" dir="ltr">{detail.provider.phone ?? '—'}</dd>
                      </div>
                      <div className="hstack" style={{ marginTop: 8, flexWrap: 'wrap' }}>
                        <Btn size="sm" variant="link" onClick={() => { go(`users?u=${detail.provider!.id}`); onClose(); }}>ملف المستخدم</Btn>
                        <Btn size="sm" variant="ghost" icon="send" onClick={() => setMsg({ to: 'provider', id: detail.provider!.id, name: detail.provider!.name ?? 'المقدم', title: '', body: '' })}>رسالة للمقدم</Btn>
                      </div>
                    </>
                  ) : (
                    <p className="small dim" style={{ marginTop: 6 }}>لم يُسند مقدم لهذا الطلب بعد.</p>
                  )}
                </Card>
              </div>

              {detail.unit ? (
                <Card>
                  <b className="small">الوحدة المرسلة</b>
                  <div className="kv" style={{ marginTop: 6 }}>
                    <dt>الوصف</dt><dd>{[detail.unit.label, detail.unit.make, detail.unit.model, detail.unit.year].filter(Boolean).join(' · ') || '—'}</dd>
                    <dt>اللوحة</dt><dd className="mono" dir="ltr">{detail.unit.plate_number ?? '—'}</dd>
                    <dt>الحالة</dt><dd>{detail.unit.status}</dd>
                  </div>
                </Card>
              ) : null}

              <Card>
                <b className="small">السعر والاتفاق</b>
                <div className="kv" style={{ marginTop: 6 }}>
                  <dt>السعر النهائي على الطلب</dt><dd><b>{o?.offered_price != null ? fmtMoney(o.offered_price, o.currency ?? 'ج.م') : '—'}</b></dd>
                  <dt>الوصول المتوقع</dt><dd>{o?.eta_minutes != null ? `${fmtNum(o.eta_minutes)} دقيقة` : '—'}</dd>
                  <dt>وضع التوزيع</dt><dd>{o?.dispatch_mode === 'manual' ? 'يدوي' : o?.dispatch_mode === 'broadcast' ? 'بث للقريبين' : '—'}</dd>
                  <dt>من يسعّر</dt><dd>{o?.pricing_mode === 'org' ? 'المؤسسة' : o?.pricing_mode === 'driver' ? 'السائق' : '—'}</dd>
                  <dt>مشاركة الهاتف</dt><dd>{o?.share_phone ? 'مفعّلة' : 'لا'}</dd>
                </div>
                {detail.price_revision ? (
                  <div className="banner" style={{ marginTop: 10 }}>
                    <Icon name="zap" size={16} />
                    <span className="grow">
                      <b>مراجعة سعر بعد الكشف:</b>{' '}
                      <span className="mono" dir="ltr">{fmtMoney(detail.price_revision.old_price, o?.currency ?? 'ج.م')} ← {fmtMoney(detail.price_revision.new_price, o?.currency ?? 'ج.م')}</span>{' '}
                      — {REVISION_STATUS[detail.price_revision.status] ?? detail.price_revision.status}
                      {detail.price_revision.provider_choice === 'withdraw' ? ' · المقدم اختار الانسحاب' : detail.price_revision.provider_choice === 'continue' ? ' · المقدم أكمل بالسعر القديم' : ''}
                      {' · '}طلبها {fmtAgo(detail.price_revision.created_at)}
                      {detail.price_revision.decided_at ? ` · حُسمت ${fmtAgo(detail.price_revision.decided_at)}` : ''}
                      <span style={{ display: 'block', marginTop: 4 }}>السبب: {detail.price_revision.reason}</span>
                      <AttachmentLinks title="صور المراجعة" urls={detail.price_revision.attachments} />
                    </span>
                  </div>
                ) : null}
                <AttachmentLinks title="مرفقات المالك" urls={o?.attachments} />
                <AttachmentLinks title="مرفقات المقدم" urls={o?.provider_attachments} />
              </Card>

              <Card>
                <b className="small">مسار الطلب</b>
                {detail.events.length ? (
                  <div className="list" style={{ marginTop: 6 }}>
                    {detail.events.map((e, i) => (
                      <div key={`${e.event}-${i}`} className="row-item">
                        <Badge tone={e.event === 'cancelled' || e.event.startsWith('rejected') ? 'danger' : e.event === 'completed' ? 'ok' : 'plain'}>
                          {EVENT_LABEL[e.event] ?? e.event}
                        </Badge>
                        <span className="small muted">{e.actor_name ?? (e.actor_id ? 'مستخدم' : 'النظام')}</span>
                        <span className="spacer" />
                        <span className="tiny dim">{fmtDateTime(e.created_at)}</span>
                      </div>
                    ))}
                  </div>
                ) : (
                  <p className="small dim" style={{ marginTop: 6 }}>لا أحداث مسجلة على هذا الطلب.</p>
                )}
              </Card>

              <div className="grid k2" style={{ gap: 10 }}>
                <Card>
                  <div className="kv">
                    <dt>السيارة</dt><dd>{o?.car_title ?? '—'}</dd>
                    <dt>العنوان</dt><dd>{o?.address_text ?? '—'}</dd>
                  </div>
                </Card>
                <Card>
                  <div className="kv">
                    <dt>طلب الإتمام</dt><dd>{o?.completion_requested_at ? fmtDateTime(o.completion_requested_at) : '—'}</dd>
                    <dt>تأكيد الإتمام</dt><dd>{o?.completion_confirmed_at ? fmtDateTime(o.completion_confirmed_at) : '—'}</dd>
                    <dt>مهلة الرد</dt><dd>{o?.respond_deadline ? fmtDateTime(o.respond_deadline) : '—'}</dd>
                    <dt>إلغاء تلقائي</dt><dd>{o?.auto_cancel ? 'مفعّل' : 'لا'}</dd>
                  </div>
                </Card>
              </div>

              {o?.notes ? <Card><b className="small">ملاحظات المالك</b><p className="small" style={{ margin: '6px 0 0', whiteSpace: 'pre-wrap' }}>{o.notes}</p></Card> : null}
              {o?.provider_notes ? <Card><b className="small">ملاحظات المقدم</b><p className="small" style={{ margin: '6px 0 0', whiteSpace: 'pre-wrap' }}>{o.provider_notes}</p></Card> : null}

              {detail.rating ? (
                <Card>
                  <b className="small">تقييم الطلب</b>
                  <div className="kv" style={{ marginTop: 6 }}>
                    <dt>النجوم</dt><dd><span className="stars">{'★'.repeat(detail.rating.rating)}<span className="dim">{'★'.repeat(5 - detail.rating.rating)}</span></span></dd>
                    <dt>التعليق</dt><dd>{detail.rating.comment ?? 'بدون تعليق'}</dd>
                    <dt>حالة المراجعة</dt><dd>{detail.rating.review_status === 'approved' ? 'معتمد' : detail.rating.review_status === 'pending' ? 'بانتظار المراجعة' : 'مرفوض'}</dd>
                    <dt>التوقيت</dt><dd>{fmtDateTime(detail.rating.created_at)}</dd>
                  </div>
                </Card>
              ) : null}

              <Card>
                <div className="hstack" style={{ flexWrap: 'wrap' }}>
                  <Btn size="sm" variant="ghost" icon="send" onClick={() => setMsg({ to: 'owner', id: detail.owner.id, name: detail.owner.name ?? 'المالك', title: '', body: '' })}>رسالة للمالك</Btn>
                  {detail.provider ? (
                    <Btn size="sm" variant="ghost" icon="send" onClick={() => setMsg({ to: 'provider', id: detail.provider!.id, name: detail.provider!.name ?? 'المقدم', title: '', body: '' })}>رسالة للمقدم</Btn>
                  ) : null}
                  {caps.admin_force_close_order && active ? (
                    <Btn size="sm" variant="soft-danger" icon="lock" onClick={() => setConfirmClose(true)}>إغلاق إداري</Btn>
                  ) : null}
                  {caps.admin_force_cancel_order && active ? (
                    <Btn size="sm" variant="soft-danger" icon="x" onClick={() => { setCancelReason(''); setConfirmCancel(true); }}>إلغاء إجباري</Btn>
                  ) : null}
                </div>
                {caps.admin_force_close_order ? (
                  <div style={{ marginTop: 10 }}>
                    <Field label="سبب الإغلاق الإداري (اختياري)"><Input value={note} onChange={(e) => setNote(e.target.value)} /></Field>
                  </div>
                ) : null}
              </Card>
            </>
          )}

          <ConfirmDialog
            open={Boolean(msg)}
            title={`رسالة مباشرة — ${msg?.to === 'owner' ? 'المالك' : 'المقدم'}`}
            text={msg ? `${msg.name} يستلم الرسالة كإشعار داخل التطبيق باسم محور.` : ''}
            confirmLabel={busy === 'msg' ? '…' : 'إرسال'}
            onClose={() => setMsg(null)}
            onConfirm={send}
          >
            <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
              <Input value={msg?.title ?? ''} onChange={(e) => setMsg((m) => (m ? { ...m, title: e.target.value } : m))} placeholder="عنوان الرسالة" maxLength={100} />
              <Input value={msg?.body ?? ''} onChange={(e) => setMsg((m) => (m ? { ...m, body: e.target.value } : m))} placeholder="نص الرسالة…" maxLength={400} />
            </div>
          </ConfirmDialog>

          <ConfirmDialog
            open={confirmClose}
            title="إغلاق إداري للطلب"
            text="سيُغلق الطلب فورًا وتُبلَّغ الأطراف. لا يمكن التراجع."
            confirmLabel="أغلق الطلب"
            danger
            onClose={() => setConfirmClose(false)}
            onConfirm={async () => {
              setConfirmClose(false);
              setBusy('close');
              try {
                await rpc('admin_force_close_order', { p_order_id: orderId, p_note: note || null });
                toast.push('تم إغلاق الطلب', 'ok');
                onChanged(); onClose();
              } catch (e) {
                toast.push(rpcErrorText(e), 'err');
              } finally { setBusy(''); }
            }}
          />

          <ConfirmDialog
            open={confirmCancel}
            title="إلغاء إجباري للطلب"
            text="سيُلغى الطلب للطرفين فورًا ويوصلهم إشعار بنص السبب. لا يمكن التراجع."
            confirmLabel={busy === 'cancel' ? '…' : 'ألغِ الطلب'}
            danger
            onClose={() => setConfirmCancel(false)}
            onConfirm={async () => {
              const reason = cancelReason.trim();
              if (reason.length < 3) {
                toast.push('اكتب سبب الإلغاء (٣ أحرف على الأقل) — هو اللي هيوصل للطرفين', 'err');
                return;
              }
              setBusy('cancel');
              try {
                await rpc('admin_force_cancel_order', { p_order_id: orderId, p_reason: reason });
                setConfirmCancel(false);
                toast.push('أُلغي الطلب وأُرسل الإشعار للطرفين', 'ok');
                onChanged(); onClose();
              } catch (e) {
                toast.push(rpcErrorText(e), 'err');
              } finally { setBusy(''); }
            }}
          >
            <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
              <Input value={cancelReason} onChange={(e) => setCancelReason(e.target.value)} placeholder="سبب الإلغاء — سيظهر للعميل والمزود" maxLength={300} />
            </div>
          </ConfirmDialog>
        </>
      }
    />
  );
}
