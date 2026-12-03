import { useEffect, useMemo, useState } from 'react';
import type { ViewProps } from '../App';
import { Btn, Badge, Card, Chip, Empty, ErrorBlock, Input, LoadingBlock, Select, Skel, useToast } from '../components/ui';
import { DataTable, type Column } from '../components/DataTable';
import { Icon } from '../components/Icon';
import { VerifiedSeal } from '../components/VerifiedSeal';
import { rpc } from '../lib/rpc';
import { supabase } from '../lib/supabase';
import { fmtAgo, fmtNum, fmtPct } from '../lib/format';
import { ROLE_LABEL } from '../lib/constants';
import { download, stamp, toCsv } from '../lib/exporter';
import { UserDrawer } from './UserDrawer';

export type UserRow = {
  user_id: string;
  full_name: string | null;
  phone_number: string | null;
  role: string;
  workshop_name: string | null;
  is_online: boolean | null;
  banned: boolean;

  views: number;
  minutes: number;
  active_days: number;
  orders_owner: number;
  orders_provider: number;
  completed: number;
  cancelled: number;
  reports_filed: number;
  reports_against: number;
  warnings_count: number;
  tickets_count: number;
  sms_count: number;
  last_activity_at: string | null;
  activity_score: number;
  total_count: number;

  created_at?: string;
  provider_created_at?: string;
  phone_verified?: boolean;
  has_national_id?: boolean;
  national_id_last4?: string;
};

const DAY = 86_400_000;

type StatusFilter = 'all' | 'online' | 'banned' | 'verified' | 'unverified' | 'new7' | 'active24' | 'dormant' | 'no_orders' | 'risk';

const RUST = 12;

async function loadAllUsers(onProgress: (n: number, total: number) => void): Promise<UserRow[]> {
  const first = await rpc<UserRow[]>('admin_activity_overview', { p_page: 1, p_page_size: 100 });
  const total = Number(first[0]?.total_count ?? first.length);
  let rows = first;
  if (total > first.length) {
    const pages = Math.min(Math.ceil(total / 100), RUST);
    const rest = await Promise.all(
      Array.from({ length: pages - 1 }).map((_, i) =>
        rpc<UserRow[]>('admin_activity_overview', { p_page: i + 2, p_page_size: 100 }),
      ),
    );
    rows = [...first, ...rest.flat()];
  }
  onProgress(rows.length, total);

  // Identity flags live in admin_list_users; merge by user_id so the table can
  // show real verification (phone + national id) and join dates.
  try {
    const lf = await rpc<{ user_id: string; phone_verified: boolean; has_national_id: boolean; national_id_last4: string | null; created_at: string }[]>(
      'admin_list_users',
      { p_page: 1, p_page_size: 100 },
    );
    const lTotal = Number((lf as unknown as { total_count?: number }[])[0]?.total_count ?? lf.length);
    let lRows = lf;
    if (lTotal > lf.length) {
      const pg = Math.min(Math.ceil(lTotal / 100), RUST);
      const rest = await Promise.all(
        Array.from({ length: pg - 1 }).map((_, i) =>
          rpc<typeof lf>('admin_list_users', { p_page: i + 2, p_page_size: 100 }),
        ),
      );
      lRows = [lf, ...rest].flat();
    }
    const byId = new Map(lRows.map((r) => [r.user_id, r]));
    rows = rows.map((r) => {
      const x = byId.get(r.user_id);
      return x ? { ...r, phone_verified: x.phone_verified, has_national_id: x.has_national_id, national_id_last4: x.national_id_last4 ?? undefined, created_at: x.created_at } : r;
    });
  } catch {
    /* flags are optional — the table still works */
  }

  // The app's blue seal is a provider-only badge awarded 2 days after the
  // providers row is created (ProviderVerificationService). Mirror that rule,
  // not "phone + national id", so the dashboard matches what users see.
  try {
    const ids = rows.filter((r) => r.role === 'provider').map((r) => r.user_id);
    const chunks: string[][] = [];
    for (let i = 0; i < ids.length; i += 100) chunks.push(ids.slice(i, i + 100));
    const res = await Promise.all(
      chunks.map((c) => supabase.from('public_provider_profiles').select('provider_id, created_at').in('provider_id', c)),
    );
    const since = new Map<string, string>();
    for (const r of res) {
      for (const x of (r.data ?? []) as { provider_id: string; created_at: string }[]) since.set(x.provider_id, x.created_at);
    }
    rows = rows.map((r) => (since.has(r.user_id) ? { ...r, provider_created_at: since.get(r.user_id) } : r));
  } catch {
    /* badge is optional — list renders without it */
  }
  return rows;
}

const VERIFY_AFTER_MS = 2 * DAY;
const isVerified = (u: UserRow) => Boolean(
  u.provider_created_at && Date.now() - new Date(u.provider_created_at).getTime() >= VERIFY_AFTER_MS,
);
const isNew = (u: UserRow) => Boolean(u.created_at && Date.now() - new Date(u.created_at).getTime() < 7 * DAY);
const lastSeenMs = (u: UserRow) => (u.last_activity_at ? new Date(u.last_activity_at).getTime() : 0);

export function Users({ route, go }: ViewProps) {
  const toast = useToast();
  const [rows, setRows] = useState<UserRow[] | null>(null);
  const [total, setTotal] = useState(0);
  const [err, setErr] = useState('');
  const [search, setSearch] = useState(route.params.get('search') ?? '');
  const [role, setRole] = useState('');
  const [status, setStatus] = useState<StatusFilter>((route.params.get('status') as StatusFilter) ?? 'all');
  const [sort, setSort] = useState('activity');
  const [openUser, setOpenUser] = useState<string | null>(route.params.get('u'));

  const load = async () => {
    setErr('');
    setRows(null);
    try {
      const r = await loadAllUsers((n, t) => setTotal(t));
      setRows(r);
    } catch (e) {
      setErr((e as Error)?.message ?? String(e));
    }
  };

  useEffect(() => { void load(); }, []);

  const filtered = useMemo(() => {
    if (!rows) return [];
    const q = search.trim().toLowerCase();
    const now = Date.now();
    const out = rows.filter((u) => {
      if (role && u.role !== role) return false;
      if (q) {
        const hay = `${u.full_name ?? ''} ${u.phone_number ?? ''} ${u.workshop_name ?? ''} ${u.national_id_last4 ?? ''}`.toLowerCase();
        if (!hay.includes(q)) return false;
      }
      switch (status) {
        case 'online': return Boolean(u.is_online);
        case 'banned': return u.banned;
        case 'verified': return isVerified(u);
        case 'unverified': return !u.phone_verified;
        case 'new7': return isNew(u);
        case 'active24': return now - lastSeenMs(u) < DAY;
        case 'dormant': return now - lastSeenMs(u) > 30 * DAY;
        case 'no_orders': return u.orders_owner + u.orders_provider === 0;
        case 'risk': return u.warnings_count > 0 || u.reports_against > 0;
        default: return true;
      }
    });
    const cmp: Record<string, (a: UserRow, b: UserRow) => number> = {
      activity: (a, b) => b.activity_score - a.activity_score,
      recent: (a, b) => lastSeenMs(b) - lastSeenMs(a),
      orders: (a, b) => b.orders_owner + b.orders_provider - (a.orders_owner + a.orders_provider),
      risk: (a, b) => (b.warnings_count * 5 + b.reports_against) - (a.warnings_count * 5 + a.reports_against),
      newest: (a, b) => new Date(b.created_at ?? 0).getTime() - new Date(a.created_at ?? 0).getTime(),
      name: (a, b) => (a.full_name ?? '').localeCompare(b.full_name ?? '', 'ar'),
    };
    return out.sort(cmp[sort] ?? cmp.activity);
  }, [rows, search, role, status, sort]);

  const counts = useMemo(() => {
    const base = { all: rows?.length ?? 0, online: 0, banned: 0, verified: 0, risk: 0, no_orders: 0, new7: 0 };
    for (const u of rows ?? []) {
      if (u.is_online) base.online++;
      if (u.banned) base.banned++;
      if (isVerified(u)) base.verified++;
      if (u.warnings_count > 0 || u.reports_against > 0) base.risk++;
      if (u.orders_owner + u.orders_provider === 0) base.no_orders++;
      if (isNew(u)) base.new7++;
    }
    return base;
  }, [rows]);

  const exportCsv = () => {
    const cols = [
      { key: 'full_name', label: 'الاسم' },
      { key: 'phone_number', label: 'الهاتف' },
      { key: 'role', label: 'الدور' },
      { key: 'workshop_name', label: 'الورشة' },
      { key: 'created_at', label: 'تاريخ الانضمام' },
      { key: 'phone_verified', label: 'هاتف موثّق' },
      { key: 'has_national_id', label: 'رقم قومي' },
      { key: 'orders_owner', label: 'طلبات كمالك' },
      { key: 'orders_provider', label: 'طلبات كمقدم' },
      { key: 'completed', label: 'مكتملة' },
      { key: 'cancelled', label: 'ملغاة' },
      { key: 'warnings_count', label: 'تحذيرات' },
      { key: 'reports_against', label: 'بلاغات ضده' },
      { key: 'last_activity_at', label: 'آخر نشاط' },
      { key: 'banned', label: 'محظور' },
      { key: 'user_id', label: 'المعرّف' },
    ];
    download(`mahwar-users-${stamp()}.csv`, toCsv(filtered as unknown as Record<string, unknown>[], cols));
    toast.push(`تم تصدير ${filtered.length} مستخدمًا`, 'ok');
  };

  const cols: Column<UserRow>[] = [
    {
      key: 'user', label: 'المستخدم', sort: (a, b) => (a.full_name ?? '').localeCompare(b.full_name ?? '', 'ar'),
      render: (u) => (
        <div>
          <div className="cell-main hstack" style={{ gap: 6 }}>
            {u.full_name ?? 'بدون اسم'}
            {isVerified(u) ? <VerifiedSeal size={15} /> : null}
            {u.banned ? <Badge tone="danger">محظور</Badge> : null}
          </div>
          <span className="sub">
            {ROLE_LABEL[u.role] ?? u.role}
            {u.workshop_name ? ` · ${u.workshop_name}` : ''}
            {u.created_at ? ` · انضم ${fmtAgo(u.created_at)}` : ''}
          </span>
        </div>
      ),
    },
    {
      key: 'phone', label: 'الهاتف',
      render: (u) => (
        <div>
          <span dir="ltr" className="mono">{u.phone_number ?? '—'}</span>
          <span className="sub">{u.phone_verified ? 'هاتف موثّق' : 'هاتف غير موثّق'}{u.has_national_id ? ' · رقم قومي' : ''}</span>
        </div>
      ),
    },
    {
      key: 'state', label: 'الحالة',
      render: (u) => (
        <div className="hstack" style={{ gap: 4 }}>
          {u.is_online ? <Badge tone="ok">متصل</Badge> : <Badge>غير متصل</Badge>}
          {isNew(u) ? <Badge tone="purple">جديد</Badge> : null}
          {u.banned ? <Badge tone="danger">محظور</Badge> : null}
        </div>
      ),
    },
    {
      key: 'activity', label: 'استخدام التطبيق', sort: (a, b) => b.activity_score - a.activity_score,
      render: (u) => (
        <div>
          <span className="cell-main">{fmtNum(u.views)} زيارة</span>
          <span className="sub">{fmtNum(u.minutes)} دقيقة · {fmtNum(u.active_days)} يوم نشاط</span>
        </div>
      ),
    },
    {
      key: 'orders', label: 'الطلبات', sort: (a, b) => b.orders_owner + b.orders_provider - (a.orders_owner + a.orders_provider),
      render: (u) => (
        <div>
          <span className="cell-main">{fmtNum(u.orders_owner + u.orders_provider)}</span>
          <span className="sub">{u.role === 'provider' ? `${fmtNum(u.orders_provider)} كمقدم · ` : `${fmtNum(u.orders_owner)} كمالك · `}{fmtNum(u.completed)} مكتمل</span>
        </div>
      ),
    },
    {
      key: 'risk', label: 'الخطورة', sort: (a, b) => (b.warnings_count * 5 + b.reports_against) - (a.warnings_count * 5 + a.reports_against),
      render: (u) =>
        u.warnings_count || u.reports_against ? (
          <div className="hstack" style={{ gap: 4 }}>
            {u.warnings_count > 0 ? <Badge tone="warn">{fmtNum(u.warnings_count)} تحذير</Badge> : null}
            {u.reports_against > 0 ? <Badge tone="danger">{fmtNum(u.reports_against)} بلاغ</Badge> : null}
          </div>
        ) : (
          <span className="muted small">—</span>
        ),
    },
    {
      key: 'seen', label: 'آخر ظهور', sort: (a, b) => lastSeenMs(b) - lastSeenMs(a),
      render: (u) => <span className="small muted">{fmtAgo(u.last_activity_at)}</span>,
    },
    {
      key: 'act', label: '',
      render: (u) => <Btn size="sm" variant="ghost" onClick={(e) => { e.stopPropagation(); setOpenUser(u.user_id); }}>تفاصيل</Btn>,
    },
  ];

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
      <div className="view-head">
        <div className="titles">
          <h2>المستخدمون</h2>
          <p>
            {rows ? `${fmtNum(rows.length)} حساب${total > rows.length ? ` (من ${fmtNum(total)} — حُدّ التحميل)` : ''}` : 'جارٍ تحميل الحسابات…'}
            {' · '}فلترة فورية على كل الأعمدة دون انتظار الخادم.
          </p>
        </div>
        <div className="view-actions">
          <Btn variant="ghost" icon="download" onClick={exportCsv} disabled={!rows}>تصدير المعروض</Btn>
          <Btn variant="ghost" icon="refresh" onClick={() => void load()}>تحديث</Btn>
        </div>
      </div>

      <Card style={{ padding: 12 }}>
        <div className="toolbar" style={{ marginBottom: 8 }}>
          <div className="search-input grow">
            <span className="ico"><Icon name="search" size={15} /></span>
            <Input placeholder="اسم، هاتف، ورشة، أو آخر 4 أرقام من الرقم القومي…" value={search} onChange={(e) => setSearch(e.target.value)} />
          </div>
          <Select value={role} onChange={(e) => setRole(e.target.value)} style={{ width: 150 }}>
            <option value="">كل الأدوار</option>
            <option value="car_owner">أصحاب سيارات</option>
            <option value="provider">مقدمو خدمة</option>
          </Select>
          <Select value={sort} onChange={(e) => setSort(e.target.value)} style={{ width: 170 }}>
            <option value="activity">ترتيب: النشاط</option>
            <option value="recent">الأحدث ظهورًا</option>
            <option value="orders">الأكثر طلبات</option>
            <option value="risk">الأعلى خطورة</option>
            <option value="newest">الأحدث انضمامًا</option>
            <option value="name">الاسم (أ–ي)</option>
          </Select>
        </div>
        <div className="hstack" style={{ gap: 6 }}>
          <Chip on={status === 'all'} onClick={() => setStatus('all')}>الكل <span className="tiny">{counts.all}</span></Chip>
          <Chip on={status === 'online'} onClick={() => setStatus('online')}>متصل الآن <span className="tiny">{counts.online}</span></Chip>
          <Chip on={status === 'verified'} onClick={() => setStatus('verified')}>موثّقون <span className="tiny">{counts.verified}</span></Chip>
          <Chip on={status === 'unverified'} onClick={() => setStatus('unverified')}>هاتف غير موثّق</Chip>
          <Chip on={status === 'new7'} onClick={() => setStatus('new7')}>جديد 7 أيام <span className="tiny">{counts.new7}</span></Chip>
          <Chip on={status === 'active24'} onClick={() => setStatus('active24')}>نشِط 24 ساعة</Chip>
          <Chip on={status === 'dormant'} onClick={() => setStatus('dormant')}>خامل 30 يومًا+</Chip>
          <Chip on={status === 'no_orders'} onClick={() => setStatus('no_orders')}>بلا طلبات <span className="tiny">{counts.no_orders}</span></Chip>
          <Chip on={status === 'risk'} onClick={() => setStatus('risk')}>خطورة <span className="tiny">{counts.risk}</span></Chip>
          <Chip on={status === 'banned'} onClick={() => setStatus('banned')}>محظور <span className="tiny">{counts.banned}</span></Chip>
        </div>
      </Card>

      {err ? <ErrorBlock text={err} retry={() => void load()} /> : null}

      {!rows ? (
        <Card><LoadingBlock rows={7} /><div className="small muted" style={{ marginTop: 10 }}>جارٍ تحميل {total || ''} حساب…</div></Card>
      ) : filtered.length === 0 ? (
        <Card><Empty icon="users" title="لا حسابات مطابقة" hint="جرّب توسيع الفلتر أو مسح البحث." /></Card>
      ) : (
        <DataTable rows={filtered} cols={cols} rowKey={(r) => r.user_id} onRow={(r) => setOpenUser(r.user_id)} defaultSort="activity" />
      )}

      <UserDrawer userId={openUser} onClose={() => setOpenUser(null)} onChanged={() => void load()} go={go} />
    </div>
  );
}
