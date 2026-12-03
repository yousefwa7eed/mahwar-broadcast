import { useMemo, useState } from 'react';
import type { ViewProps } from '../App';
import { Badge, BarList, Btn, Card, CardHead, Empty, FunnelView, Skel } from '../components/ui';
import { Icon } from '../components/Icon';
import { fmtNum, fmtPct, fmtDuration } from '../lib/format';
import { ORDER_STATUS, screenLabel } from '../lib/constants';
import { groupCount, median, safeRate, type SeriesPoint } from '../lib/analytics';

const COLORS = { orders: '#5B8DEF', completed: '#3FBF8F', users: '#F5B544' };

export function AnalyticsView({ digest, go }: ViewProps) {
  const [range, setRange] = useState<'7' | '14' | 'all'>('14');
  const series = useMemo(() => {
    const all = digest?.series ?? [];
    return range === 'all' ? all : all.slice(-Number(range));
  }, [digest, range]);

  if (!digest) return <div className="grid k3" style={{ gap: 12 }}>{Array.from({ length: 6 }).map((_, i) => <Card key={i}><Skel h={90} /></Card>)}</div>;

  const a = digest.analytics;
  const c = digest.counts;
  const health = digest.health;
  const t = digest.trends;
  const conv = digest.conversion;

  return (
    <>
      <div className="grid k4" style={{ gap: 12 }}>
        <TrendCard label="طلبات جديدة" trend={t?.orders} window="7 أيام" />
        <TrendCard label="طلبات مكتملة" trend={t?.completed} window="7 أيام" />
        <TrendCard label="حسابات جديدة" trend={t?.users} window="7 أيام" />
        <Card className={`kpi ${health?.grade === 'ok' ? 'ok' : health?.grade === 'bad' ? 'bad' : 'warn'}`}>
          <div className="kpi-top"><span className="kpi-ico"><Icon name="pulse" size={16} /></span>صحة التشغيل</div>
          <b className="kpi-value">{health ? `${health.score}` : '—'}<small style={{ fontSize: 13 }}>/100</small></b>
          <span className="kpi-hint">{health ? health.parts.map((p) => p.label).join(' · ') : '—'}</span>
        </Card>
      </div>

      <Card>
        <CardHead
          icon="chart"
          title="الحركة اليومية"
          hint="طلبات، إتمام، حسابات — يوم بيوم"
          right={
            <div className="chips-row">
              {(['7', '14', 'all'] as const).map((r) => (
                <button key={r} className={`chip ${range === r ? 'on' : ''}`} onClick={() => setRange(r)}>
                  {r === 'all' ? 'الكل' : `${r} يوم`}
                </button>
              ))}
            </div>
          }
        />
        {series.length >= 2 ? <DayChart series={series} /> : <Empty icon="chart" title="لا سلسلة زمنية" hint="تحتاج بيانات 14 يومًا كاملة." />}
        <div className="legend">
          <span><i style={{ background: COLORS.orders }} /> طلبات</span>
          <span><i style={{ background: COLORS.completed }} /> مكتملة</span>
          <span><i style={{ background: COLORS.users }} /> مستخدمون</span>
        </div>
      </Card>

      <div className="grid cols-2" style={{ gap: 12 }}>
        <Card>
          <CardHead icon="layers" title="قمع التحويل" hint="من التسجيل إلى التقييم" />
          {digest.funnelSteps.length ? <FunnelView steps={digest.funnelSteps} /> : <Empty icon="layers" title="لا بيانات قمع" />}
          <div className="grid k3" style={{ gap: 8, marginTop: 10 }}>
            <MiniStat label="تأكيد هاتف → طلب" value={fmtPct(conv.orderFromVerified)} />
            <MiniStat label="طلب → إتمام" value={fmtPct(conv.completionFromOrder)} />
            <MiniStat label="إتمام → تقييم" value={fmtPct(conv.rateFromCompleted)} />
          </div>
        </Card>

        <Card>
          <CardHead icon="clipboard" title="توزيع حالات الطلبات" hint="لقطة الآن" />
          {c ? (
            <BarList
              color={COLORS.orders}
              onClick={(label) => {
                const key = Object.keys(ORDER_STATUS).find((k) => ORDER_STATUS[k].label === label);
                if (key) go(`orders?status=${key}`);
              }}
              rows={Object.entries(c.orders_by_status ?? {})
                .sort((x, y) => Number(y[1]) - Number(x[1]))
                .map(([k, v]) => ({ label: ORDER_STATUS[k]?.label ?? k, value: Number(v) }))}
            />
          ) : <Empty icon="clipboard" title="لا بيانات" />}
        </Card>
      </div>

      <div className="grid cols-2" style={{ gap: 12 }}>
        <Card>
          <CardHead icon="users" title="الاحتفاظ والاستخدام" hint="نشِطون مؤخرًا" />
          {a ? (
            <div className="grid k2" style={{ gap: 10 }}>
              <MiniStat label="دخلوا آخر 24 ساعة" value={fmtNum(a.retention.last_1d)} />
              <MiniStat label="دخلوا آخر 7 أيام" value={fmtNum(a.retention.last_7d)} />
              <MiniStat label="دخلوا آخر 30 يومًا" value={fmtNum(a.retention.last_30d)} />
              <MiniStat label="مقدمون متصلون" value={fmtNum(a.retention.online_providers)} />
            </div>
          ) : <Empty icon="users" title="لا بيانات احتفاظ" />}
          {digest.anomalies.length ? (
            <div className="anomalies">
              <b className="small">أيام خارج النمط</b>
              {digest.anomalies.slice(0, 6).map((x) => (
                <div key={x.day + x.value} className="row-item">
                  <Badge tone={x.direction === 'spike' ? 'ok' : 'warn'}>{x.direction === 'spike' ? 'قفزة' : 'هبوط'}</Badge>
                  <span className="grow small">{x.day}</span>
                  <b>{fmtNum(x.value)}</b>
                  <span className="tiny dim">z={x.z}</span>
                </div>
              ))}
            </div>
          ) : null}
        </Card>

        <Card>
          <CardHead icon="pulse" title="تفصيل صحة التشغيل" hint={health ? `${health.score}/100` : '—'} />
          {health ? (
            <div className="list">
              {health.parts.map((p) => (
                <div key={p.key} className="row-item">
                  <span className="grow">
                    <span className="t">{p.label}</span>
                    <span className="s"> · {p.detail}</span>
                  </span>
                  <span className="mini-bar"><span style={{ width: `${Math.min(100, (p.score / (p.key === 'errors' || p.key === 'cancels' ? 20 : 30)) * 100)}%` }} /></span>
                  <b>{p.score}</b>
                </div>
              ))}
            </div>
          ) : <Empty icon="pulse" title="لا بيانات" />}
        </Card>
      </div>

      <ScreensAndPaths digest={digest} go={go} />
    </>
  );
}

function TrendCard({ label, trend, window }: { label: string; trend?: { current: number; previous: number; changePct: number | null; direction: string } | null; window: string }) {
  const dir = trend?.direction;
  const tone = dir === 'up' ? 'ok' : dir === 'down' ? 'bad' : 'warn';
  return (
    <Card className={`kpi ${tone}`}>
      <div className="kpi-top"><span className="kpi-ico"><Icon name={dir === 'up' ? 'chevronU' : dir === 'down' ? 'chevronD' : 'activity'} size={16} /></span>{label}</div>
      <b className="kpi-value">{trend ? fmtNum(trend.current) : '—'}</b>
      <span className="kpi-hint">
        {trend?.changePct == null
          ? `مقارنة بـ ${window}`
          : `${trend.changePct > 0 ? '+' : ''}${trend.changePct.toFixed(0)}% عن ${window} السابقة (${fmtNum(trend.previous)})`}
      </span>
    </Card>
  );
}

function MiniStat({ label, value }: { label: string; value: string }) {
  return (
    <div className="mini-stat">
      <span className="small muted">{label}</span>
      <b>{value}</b>
    </div>
  );
}

function DayChart({ series }: { series: SeriesPoint[] }) {
  const W = 720;
  const H = 210;
  const pad = { l: 34, r: 10, t: 14, b: 26 };
  const max = Math.max(...series.flatMap((p) => [p.orders_created, p.orders_completed, p.users_created]), 1);
  const step = (W - pad.l - pad.r) / Math.max(1, series.length - 1);
  const y = (v: number) => H - pad.b - (v / max) * (H - pad.t - pad.b);
  const x = (i: number) => pad.l + i * step;
  const line = (key: keyof Omit<SeriesPoint, 'day'>) => series.map((p, i) => `${i ? 'L' : 'M'}${x(i).toFixed(1)} ${y(Number(p[key])).toFixed(1)}`).join(' ');
  const gridVals = [0, 0.25, 0.5, 0.75, 1].map((f) => Math.round(max * f));
  return (
    <svg viewBox={`0 0 ${W} ${H}`} className="daychart" role="img" aria-label="حركة يومية">
      {gridVals.map((v) => (
        <g key={v}>
          <line x1={pad.l} x2={W - pad.r} y1={y(v)} y2={y(v)} className="grid" />
          <text x={pad.l - 8} y={y(v) + 4} className="axis" textAnchor="end">{v}</text>
        </g>
      ))}
      {series.map((p, i) => (
        (series.length <= 16 || i % Math.ceil(series.length / 10) === 0) ? (
          <text key={p.day} x={x(i)} y={H - 8} className="axis" textAnchor="middle">{p.day.slice(5)}</text>
        ) : null
      ))}
      <path d={line('orders_created')} fill="none" stroke={COLORS.orders} strokeWidth="2" strokeLinejoin="round" />
      <path d={line('orders_completed')} fill="none" stroke={COLORS.completed} strokeWidth="2" strokeLinejoin="round" />
      <path d={line('users_created')} fill="none" stroke={COLORS.users} strokeWidth="1.6" strokeDasharray="4 3" strokeLinejoin="round" />
      {series.map((p, i) => (
        <g key={p.day}>
          <title>{`${p.day}\nطلبات ${p.orders_created} · مكتملة ${p.orders_completed} · مستخدمون ${p.users_created}`}</title>
          <circle cx={x(i)} cy={y(p.orders_created)} r="2.4" fill={COLORS.orders} />
        </g>
      ))}
    </svg>
  );
}

function ScreensAndPaths({ digest, go }: { digest: NonNullable<ViewProps['digest']>; go: (p: string) => void }) {
  const paths = digest.paths;
  const role = 'provider';
  const r = paths?.roles?.[role];
  if (!r) {
    return (
      <Card>
        <CardHead icon="route" title="أين يتوقف المستخدمون؟" hint="مسارات الشاشات" />
        <Empty icon="route" title="تتبع الشاشات غير مسجّل بعد" hint="بعد تشغيل SQL التتبع سيُعرض هنا مكوث كل شاشة وانتقالات المستخدمين." />
      </Card>
    );
  }
  const dwell = r.screens.map((s) => s.avg_sec);
  const med = median(dwell);
  const worst = [...r.screens].sort((a, b) => b.avg_sec - a.avg_sec).slice(0, 6);
  const transitions = [...r.paths].sort((a, b) => b.count - a.count).slice(0, 8);
  return (
    <div className="grid cols-2" style={{ gap: 12 }}>
      <Card>
        <CardHead icon="hourglass" title="شاشات بمكوث طويل" hint={`وسيط ${fmtDuration(med)}`} />
        <div className="list">
          {worst.map((s) => (
            <div key={s.screen} className="row-item">
              <span className="grow">{screenLabel(s.screen)}</span>
              <span className="mini-bar"><span style={{ width: `${Math.min(100, (s.avg_sec / (worst[0]?.avg_sec || 1)) * 100)}%` }} /></span>
              <b className="small">{fmtDuration(s.avg_sec)}</b>
            </div>
          ))}
        </div>
        <Btn size="sm" variant="link" onClick={() => go('journeys')}>تفصيل المسارات ←</Btn>
      </Card>
      <Card>
        <CardHead icon="route" title="أكثر الانتقالات" hint="من شاشة إلى شاشة" />
        <div className="list">
          {transitions.map((p) => (
            <div key={p.from + p.to} className="row-item">
              <span className="grow small">{screenLabel(p.from)} ← <b>{screenLabel(p.to)}</b></span>
              <span className="tiny dim">{safeRate(p.count, r.events).toFixed(1)}%</span>
              <b>{fmtNum(p.count)}</b>
            </div>
          ))}
        </div>
      </Card>
    </div>
  );
}
