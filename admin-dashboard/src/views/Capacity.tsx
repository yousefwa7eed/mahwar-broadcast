import { useCallback, useEffect, useState } from 'react';
import { Badge, Btn, Card, CardHead, ErrorBlock, Skel } from '../components/ui';
import { Icon } from '../components/Icon';
import { rpc } from '../lib/rpc';
import { fmtAgo, fmtBytes, fmtNum, fmtPct } from '../lib/format';
import { CAPACITY_BAND, CAPACITY_METRICS, type CapacityBand } from '../lib/constants';

type Layer = { metric: string; limit: number; pct: number | null; band: CapacityBand };

type Snap = {
  captured_at: string | null;
  layers: Layer[];
  limiting_layer: string | null;
  worst_pct: number;
  band: CapacityBand;
  estimated_max_users: number | null;
  trend_24h: {
    db_size_min?: number;
    db_size_max?: number;
    connections_max?: number;
    realtime_max?: number;
    rows?: number;
  };
  latest: Record<string, unknown> | null;
};

const metricLabel = (m: string) => CAPACITY_METRICS[m]?.label ?? m;
const bandOf = (b: CapacityBand | undefined) => CAPACITY_BAND[b ?? 'unknown'] ?? CAPACITY_BAND.unknown;

const fmtValue = (metric: string, v: number | null | undefined): string => {
  if (v == null) return '—';
  const unit = CAPACITY_METRICS[metric]?.unit ?? 'count';
  return unit === 'bytes' ? fmtBytes(v) : fmtNum(v);
};

export function Capacity() {
  const [snap, setSnap] = useState<Snap | null>(null);
  const [err, setErr] = useState('');

  const load = useCallback(async (fresh: boolean) => {
    try {
      const s = await rpc<Snap>('admin_capacity_snapshot', {}, { fresh });
      setSnap(s);
      setErr('');
    } catch (e) {
      setErr((e as Error)?.message ?? String(e));
    }
  }, []);

  useEffect(() => {
    void load(false);
    const t = window.setInterval(() => {
      if (document.visibilityState === 'visible') void load(true);
    }, 60_000);
    return () => window.clearInterval(t);
  }, [load]);

  if (!snap && !err) {
    return (
      <div className="grid k2">
        <Card><Skel h={150} /></Card>
        <Card><Skel h={150} /></Card>
        <Card><Skel h={110} /></Card>
        <Card><Skel h={110} /></Card>
      </div>
    );
  }

  const band = bandOf(snap?.band);
  const worst = Number(snap?.worst_pct ?? 0);
  const trend = snap?.trend_24h ?? {};
  const measured = (snap?.layers ?? []).filter((l) => l.pct != null);
  const unmeasured = (snap?.layers ?? []).filter((l) => l.pct == null);

  return (
    <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
      <div className="view-head">
        <div className="titles">
          <h2>سعة النظام</h2>
          <p>قياس حي كل دقيقة على القاعدة نفسها. آخر قياس {snap?.captured_at ? fmtAgo(snap.captured_at) : '—'}.</p>
        </div>
        <div className="view-actions">
          <Btn variant="ghost" icon="refresh" onClick={() => void load(true)}>تحديث</Btn>
        </div>
      </div>

      {err ? <ErrorBlock text={err} retry={() => void load(true)} /> : null}

      <div className="grid k2">
        <Card>
          <CardHead icon="gauge" title="الطبقة الأكثر ضغطًا" hint={snap?.limiting_layer ? metricLabel(snap.limiting_layer) : 'لا قياس بعد'} />
          <div className="hstack" style={{ gap: 18, alignItems: 'flex-end' }}>
            <div>
              <div style={{ fontSize: 40, fontWeight: 800, lineHeight: 1.1 }}>{fmtPct(worst)}</div>
              <div className="small muted">من الحد الأقصى</div>
            </div>
            <Badge tone={snap?.band === 'red' ? 'danger' : snap?.band === 'yellow' || snap?.band === 'orange' ? 'warn' : snap?.band === 'green' ? 'ok' : ''}>
              {band.label}
            </Badge>
          </div>
          <div className="bar-track" style={{ marginTop: 12, height: 8 }}>
            <div
              className="bar-fill"
              style={{ width: `${Math.min(100, Math.max(1, worst))}%`, background: band.color }}
            />
          </div>
          <div className="tiny muted" style={{ marginTop: 8 }}>
            تقدير الحد الأقصى من المستخدمين:{' '}
            {snap?.estimated_max_users != null ? fmtNum(snap.estimated_max_users) : 'غير معاير بعد — يحتاج اختبار حمل'}
          </div>
        </Card>

        <Card>
          <CardHead icon="clock" title="آخر 24 ساعة" hint={`${fmtNum(trend.rows)} قياس`} />
          <div className="bars">
            <div>
              <div className="hstack small" style={{ justifyContent: 'space-between' }}>
                <span style={{ fontWeight: 600 }}>حجم القاعدة</span>
                <span className="muted">
                  {trend.db_size_min != null ? fmtBytes(trend.db_size_min) : '—'} → {trend.db_size_max != null ? fmtBytes(trend.db_size_max) : '—'}
                </span>
              </div>
            </div>
            <div>
              <div className="hstack small" style={{ justifyContent: 'space-between' }}>
                <span style={{ fontWeight: 600 }}>أعلى اتصالات قاعدة البيانات</span>
                <span className="muted">{fmtNum(trend.connections_max)} / {fmtNum(snap?.latest?.db_max_connections)}</span>
              </div>
            </div>
            <div>
              <div className="hstack small" style={{ justifyContent: 'space-between' }}>
                <span style={{ fontWeight: 600 }}>أعلى اتصالات لحظية</span>
                <span className="muted">{fmtNum(trend.realtime_max)}</span>
              </div>
            </div>
          </div>
        </Card>
      </div>

      <Card>
        <CardHead icon="layers" title="الطبقات" hint="أخضر < 50% · أصفر 50–70 · برتقالي 70–85 · أحمر > 85" />
        <div className="bars">
          {measured.map((l) => {
            const b = bandOf(l.band);
            return (
              <div key={l.metric}>
                <div className="hstack small" style={{ justifyContent: 'space-between' }}>
                  <span style={{ fontWeight: 600 }}>{metricLabel(l.metric)}</span>
                  <span className="muted">
                    {fmtPct(l.pct)} من {fmtValue(l.metric, l.limit)}
                  </span>
                </div>
                <div className="bar-track" style={{ marginTop: 4 }}>
                  <div className="bar-fill" style={{ width: `${Math.min(100, Math.max(1, Number(l.pct)))}%`, background: b.color }} />
                </div>
              </div>
            );
          })}
          {measured.length === 0 ? <div className="empty">لا قياسات بعد — أول صف يدخل خلال دقيقة من تشغيل المجمّع</div> : null}
        </div>
        {unmeasured.length ? (
          <div style={{ marginTop: 12, display: 'flex', flexDirection: 'column', gap: 6 }}>
            {unmeasured.map((l) => (
              <div key={l.metric} className="hstack small" style={{ justifyContent: 'space-between', opacity: 0.75 }}>
                <span><Icon name="clock" size={12} style={{ opacity: 0.6 }} /> {metricLabel(l.metric)}</span>
                <span className="tiny muted">{CAPACITY_METRICS[l.metric]?.hint ?? 'غير مقيسة من القاعدة'}</span>
              </div>
            ))}
          </div>
        ) : null}
      </Card>
    </div>
  );
}
