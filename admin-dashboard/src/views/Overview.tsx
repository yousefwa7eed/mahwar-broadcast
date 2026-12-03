import { useEffect, useState } from 'react';
import type { ViewProps } from '../App';
import { Card, CardHead, ErrorBlock, Sparkline, Skel, Btn, Badge } from '../components/ui';
import { Icon } from '../components/Icon';
import { rpcOptional } from '../lib/rpc';
import { fmtAgo, fmtMoney, fmtNum, fmtPct } from '../lib/format';
import { ORDER_ACTIVE, ORDER_STATUS } from '../lib/constants';
import { num, safeRate } from '../lib/analytics';

type Recent = {
  latest_users: { id: string; full_name: string | null; role: string; phone: string; created_at: string }[];
  latest_orders: {
    id: string; status: string; service: string | null; offered_price: number | null;
    owner_name: string | null; provider_name: string | null; created_at: string;
  }[];
};

export function Overview({ digest, go, reloadDigest }: ViewProps) {
  const [recent, setRecent] = useState<Recent | null>(null);
  const [err, setErr] = useState('');

  useEffect(() => {
    void rpcOptional<Recent>('admin_recent_activity').then((r) => setRecent(r));
  }, []);

  if (!digest) {
    return (
      <div className="grid k4">
        {Array.from({ length: 8 }).map((_, i) => (
          <Card key={i}><Skel h={58} /></Card>
        ))}
      </div>
    );
  }

  const c = digest.counts;
  const s = digest.series;
  const activeOrders =
    num(c?.orders_by_status?.pending) + num(c?.orders_by_status?.priced) +
    num(c?.orders_by_status?.confirmed) + num(c?.orders_by_status?.awaiting_completion);

  const kpis = [
    {
      key: 'users', label: 'إجمالي المستخدمين', value: fmtNum(c?.users_total), icon: 'users',
      sub: `عملاء ${fmtNum(c?.users_owners)} · مقدمون ${fmtNum(c?.users_providers)}`,
      spark: s.map((p) => num(p.users_created)), color: 'var(--info)',
      go: 'users',
    },
    {
      key: 'online', label: 'مقدمون متصلون الآن', value: fmtNum(c?.providers_online), icon: 'pin',
      sub: `من ${fmtNum(c?.users_providers)} (${safeRate(num(c?.providers_online), num(c?.users_providers)).toFixed(0)}%)`,
      spark: s.map((p) => num(p.orders_created)), color: 'var(--ok)',
      go: 'users?status=online',
    },
    {
      key: 'orders24', label: 'طلبات آخر 24 ساعة', value: fmtNum(c?.orders_created_24h), icon: 'clipboard',
      sub: `${fmtNum(c?.orders_created_7d)} خلال 7 أيام`,
      spark: s.map((p) => num(p.orders_created)), color: 'var(--accent)',
      go: 'orders',
    },
    {
      key: 'active', label: 'طلبات قيد التشغيل', value: fmtNum(activeOrders), icon: 'pulse',
      sub: `منها ${fmtNum(c?.orders_by_status?.confirmed)} مؤكدة`,
      spark: s.map((p) => num(p.orders_completed)), color: 'var(--warn)',
      go: 'orders?status=confirmed',
    },
    {
      key: 'errors', label: 'معدل أخطاء التطبيق (7أ)', value: fmtPct(digest.errorRate), icon: 'bug',
      sub: `${fmtNum(digest.events?.stats.errors)} خطأ · ${fmtNum(digest.events?.stats.users)} مستخدم متأثر`,
      spark: [], color: 'var(--danger)',
      go: 'telemetry',
    },
    {
      key: 'health', label: 'صحة التشغيل', value: `${digest.health?.score ?? '—'}/100`, icon: 'shieldCheck',
      sub: digest.health?.grade === 'ok' ? 'مستقرة' : digest.health?.grade === 'warn' ? 'تحتاج انتباه' : 'تحتاج تدخل',
      spark: [], color: 'var(--teal)',
      go: 'analytics',
    },
  ];

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
      <div className="view-head">
        <div className="titles">
          <h2>لوحة القيادة</h2>
          <p>كل رقم هنا قابل للنقر — يوصل لتفاصيله في صفحته. آخر تحديث {fmtAgo(digest.at)}.</p>
        </div>
        <div className="view-actions">
          <Btn variant="ghost" icon="refresh" onClick={reloadDigest}>تحديث</Btn>
        </div>
      </div>

      <div className="grid k3">
        {kpis.map((k) => (
          <Card key={k.key} className="kpi clickable" onClick={() => go(k.go)}>
            <div className="top">
              <span className="ico" style={{ color: k.color }}><Icon name={k.icon} size={16} /></span>
              <span className="t">{k.label}</span>
              <Icon name="chevronL" size={14} style={{ opacity: 0.35 }} />
            </div>
            <div className="foot">
              <div>
                <div className="value" style={{ fontSize: 26, fontWeight: 700 }}>{k.value}</div>
                <div className="small muted">{k.sub}</div>
              </div>
              {k.spark.length > 1 ? <Sparkline values={k.spark} color={k.color} /> : null}
            </div>
          </Card>
        ))}
      </div>

      <div className="grid side">
        <div style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
          <Card>
            <CardHead icon="spark" title="قراءة محور للوضع الحالي" hint="محسوبة من البيانات، بدون تخمين" />
            <div style={{ display: 'flex', flexDirection: 'column', gap: 9 }}>
              {digest.findings.slice(0, 5).map((f, i) => (
                <div key={i} className={`banner ${f.tone === 'bad' ? 'danger' : f.tone === 'warn' ? 'warn' : f.tone === 'ok' ? '' : 'info'}`}>
                  <Icon name={f.tone === 'ok' ? 'check' : f.tone === 'info' ? 'spark' : 'alert'} size={15} />
                  <span className="grow">
                    <b>{f.title}</b>
                    <div className="small" style={{ opacity: 0.85, fontWeight: 400 }}>{f.detail}</div>
                  </span>
                </div>
              ))}
              <button className="btn link sm" style={{ alignSelf: 'flex-start' }} onClick={() => go('ai')}>اسأل مساعد محور عن أعمق ←</button>
            </div>
          </Card>

          <Card>
            <CardHead icon="clipboard" title="الطلبات بالحالة" hint="اضغط أي حالة لعرض طلباتها" />
            <div className="grid k4" style={{ gap: 8 }}>
              {Object.entries(ORDER_STATUS).map(([k, meta]) => (
                <button
                  key={k}
                  className="card"
                  style={{ padding: '10px 12px', textAlign: 'start', cursor: 'pointer', background: 'var(--surface-2)' }}
                  onClick={() => go(`orders?status=${k}`)}
                >
                  <div className="small muted">{meta.label}</div>
                  <div style={{ fontSize: 20, fontWeight: 700 }}>{fmtNum(c?.orders_by_status?.[k])}</div>
                </button>
              ))}
            </div>
          </Card>

          <Card>
            <CardHead icon="clock" title="أحدث الطلبات" hint="آخر 5" right={<Btn size="sm" variant="ghost" onClick={() => go('orders')}>الكل</Btn>} />
            {err ? <ErrorBlock text={err} /> : null}
            <div className="list">
              {(recent?.latest_orders ?? []).map((o) => (
                <div key={o.id} className="row-item">
                  <Badge tone={ORDER_STATUS[o.status]?.tone ?? ''}>{ORDER_STATUS[o.status]?.label ?? o.status}</Badge>
                  <span className="grow">
                    <span className="t">{o.service ?? 'خدمة'}</span>
                    <span className="s"> · {o.owner_name ?? '—'} ← {o.provider_name ?? 'بانتظار'} · {fmtAgo(o.created_at)}</span>
                  </span>
                  {o.offered_price != null ? <b className="small">{fmtMoney(o.offered_price)}</b> : null}
                  <Icon name="chevronL" size={13} style={{ opacity: 0.3 }} />
                </div>
              ))}
              {!recent ? <Skel h={60} /> : null}
              {recent && recent.latest_orders.length === 0 ? <div className="empty">لا طلبات بعد</div> : null}
            </div>
          </Card>
        </div>

        <div style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
          <Card>
            <CardHead icon="shieldCheck" title="صحة التشغيل" hint={`${digest.health?.score ?? 0}/100`} />
            <div className="bars">
              {(digest.health?.parts ?? []).map((p) => (
                <div key={p.key}>
                  <div className="hstack small" style={{ justifyContent: 'space-between' }}>
                    <span style={{ fontWeight: 600 }}>{p.label}</span>
                    <span className="muted">{p.score}/{p.key === 'supply' || p.key === 'flow' ? 30 : 20}</span>
                  </div>
                  <div className="bar-track" style={{ marginTop: 4 }}>
                    <div className="bar-fill" style={{ width: `${(p.score / (p.key === 'supply' || p.key === 'flow' ? 30 : 20)) * 100}%`, background: p.score >= 20 || (p.key !== 'supply' && p.key !== 'flow' && p.score >= 14) ? 'var(--ok)' : p.score >= 10 ? 'var(--warn)' : 'var(--danger)' }} />
                  </div>
                  <div className="tiny muted" style={{ marginTop: 2 }}>{p.detail}</div>
                </div>
              ))}
            </div>
          </Card>

          <Card>
            <CardHead icon="users" title="أحدث المنضمين" right={<Btn size="sm" variant="ghost" onClick={() => go('users')}>الكل</Btn>} />
            <div className="list">
              {(recent?.latest_users ?? []).map((u) => (
                <button key={u.id} className="row-item" style={{ background: 'none', border: 0, width: '100%', textAlign: 'start', cursor: 'pointer', color: 'inherit', font: 'inherit' }} onClick={() => go(`users?search=${encodeURIComponent(u.phone)}`)}>
                  <span className="grow">
                    <span className="t">{u.full_name ?? '—'}</span>
                    <span className="s" dir="ltr"> · {u.phone}</span>
                  </span>
                  <Badge tone={u.role === 'provider' ? 'teal' : 'info'}>{u.role === 'provider' ? 'مقدم' : 'مالك'}</Badge>
                  <span className="tiny muted">{fmtAgo(u.created_at)}</span>
                </button>
              ))}
              {!recent ? <Skel h={60} /> : null}
            </div>
          </Card>

          <Card>
            <CardHead icon="activity" title="اتجاه 14 يومًا" hint="مستخدمون جدد / طلبات" />
            {s.length > 1 ? (
              <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
                <div className="hstack small" style={{ justifyContent: 'space-between' }}>
                  <span><span style={{ color: 'var(--info)' }}>●</span> مستخدمون</span>
                  <span><span style={{ color: 'var(--accent)' }}>●</span> طلبات</span>
                </div>
                <Sparkline values={s.map((p) => num(p.users_created))} color="var(--info)" width={300} height={44} />
                <Sparkline values={s.map((p) => num(p.orders_created))} color="var(--accent)" width={300} height={44} />
              </div>
            ) : <div className="empty">لا سلسلة زمنية بعد</div>}
          </Card>
        </div>
      </div>

      {digest.events && digest.events.top.length ? (
        <Card>
          <CardHead icon="bug" title="أكثر المشاكل تكرارًا" hint="آخر 7 أيام" right={<Btn size="sm" variant="ghost" onClick={() => go('telemetry')}>المستكشف</Btn>} />
          <div className="list">
            {digest.events.top.slice(0, 5).map((t, i) => (
              <div key={i} className="row-item">
                <Badge tone={t.severity === 'error' ? 'danger' : t.severity === 'warn' ? 'warn' : 'info'}>{t.severity === 'error' ? 'خطأ' : t.severity === 'warn' ? 'تحذير' : 'معلومة'}</Badge>
                <code className="grow truncate" dir="ltr">{t.name}</code>
                <span className="small muted">{fmtNum(t.events)} مرة · {fmtNum(t.users)} مستخدم</span>
              </div>
            ))}
          </div>
        </Card>
      ) : null}
    </div>
  );
}
