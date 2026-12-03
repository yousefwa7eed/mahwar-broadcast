export type SeriesPoint = {
  day: string;
  users_created: number;
  orders_created: number;
  orders_completed: number;
  notifications_sent: number;
};

export const num = (v: unknown): number => {
  const n = Number(v);
  return Number.isFinite(n) ? n : 0;
};

export const safeRate = (part: number, whole: number): number =>
  whole > 0 ? (part / whole) * 100 : 0;

export function pctChange(current: number, previous: number): number | null {
  if (previous === 0) return current === 0 ? 0 : null;
  return ((current - previous) / previous) * 100;
}

export type Trend = {
  current: number;
  previous: number;
  changePct: number | null;
  direction: 'up' | 'down' | 'flat';
};

/** Compare the last `window` days of a series against the `window` before it. */
export function trend(series: SeriesPoint[], key: keyof Omit<SeriesPoint, 'day'>, window = 7): Trend {
  const vals = series.map((p) => num(p[key]));
  const current = vals.slice(-window).reduce((a, b) => a + b, 0);
  const previous = vals.slice(-window * 2, -window).reduce((a, b) => a + b, 0);
  const changePct = pctChange(current, previous);
  const direction =
    changePct == null || Math.abs(changePct) < 1 ? 'flat' : changePct > 0 ? 'up' : 'down';
  return { current, previous, changePct, direction };
}

/** Today vs yesterday, using the last two points of a daily series. */
export function todayVsYesterday(series: SeriesPoint[], key: keyof Omit<SeriesPoint, 'day'>) {
  const vals = series.map((p) => num(p[key]));
  const current = vals.at(-1) ?? 0;
  const previous = vals.at(-2) ?? 0;
  return { current, previous, changePct: pctChange(current, previous) };
}

export function median(values: number[]): number {
  if (!values.length) return 0;
  const s = [...values].sort((a, b) => a - b);
  const mid = Math.floor(s.length / 2);
  return s.length % 2 ? s[mid] : (s[mid - 1] + s[mid]) / 2;
}

export function percentile(values: number[], p: number): number {
  if (!values.length) return 0;
  const s = [...values].sort((a, b) => a - b);
  const idx = Math.min(s.length - 1, Math.max(0, Math.ceil((p / 100) * s.length) - 1));
  return s[idx];
}

export type Anomaly = { day: string; value: number; z: number; direction: 'spike' | 'drop' };

/** Flag days whose value is > 2 standard deviations from the series mean. */
export function anomalies(series: SeriesPoint[], key: keyof Omit<SeriesPoint, 'day'>): Anomaly[] {
  const vals = series.map((p) => num(p[key]));
  if (vals.length < 5) return [];
  const mean = vals.reduce((a, b) => a + b, 0) / vals.length;
  const sd = Math.sqrt(vals.reduce((a, b) => a + (b - mean) ** 2, 0) / vals.length) || 1;
  const out: Anomaly[] = [];
  series.forEach((p, i) => {
    const z = (num(p[key]) - mean) / sd;
    if (Math.abs(z) >= 2) {
      out.push({ day: p.day, value: vals[i], z: Math.round(z * 10) / 10, direction: z > 0 ? 'spike' : 'drop' });
    }
  });
  return out;
}

export type FunnelInput = { label: string; count: number; hint?: string };
export type FunnelStep = FunnelInput & {
  ofFirst: number; // % of first step
  ofPrev: number; // % of previous step
  droppedFromPrev: number; // people lost vs previous step
};

export function funnel(steps: FunnelInput[]): FunnelStep[] {
  const first = steps[0]?.count ?? 0;
  return steps.map((s, i) => {
    const prev = i === 0 ? s.count : steps[i - 1].count;
    return {
      ...s,
      ofFirst: Math.round(safeRate(s.count, first) * 10) / 10,
      ofPrev: Math.round(safeRate(s.count, prev) * 10) / 10,
      droppedFromPrev: Math.max(0, prev - s.count),
    };
  });
}

export function groupCount<T>(rows: T[], keyFn: (r: T) => string | null | undefined): { key: string; count: number }[] {
  const m = new Map<string, number>();
  for (const r of rows) {
    const k = keyFn(r);
    if (!k) continue;
    m.set(k, (m.get(k) ?? 0) + 1);
  }
  return [...m.entries()].map(([key, count]) => ({ key, count })).sort((a, b) => b.count - a.count);
}

export type HealthInput = {
  onlineProviders: number;
  totalProviders: number;
  activeOrders: number;
  staleOrders: number; // active orders older than a threshold
  cancellationRate: number; // %
  errorEvents: number; // sum of error severity
  totalEvents: number;
};

export type HealthComponent = { key: string; label: string; score: number; detail: string };

/**
 * 0–100 operational health. Each pillar is capped at its weight; the score is
 * the sum, so a single bad pillar cannot be hidden by good ones.
 *   supply 30 · order flow 30 · errors 20 · cancellations 20
 */
export function healthScore(i: HealthInput): { score: number; grade: 'ok' | 'warn' | 'bad'; parts: HealthComponent[] } {
  const supplyRatio = i.totalProviders > 0 ? i.onlineProviders / i.totalProviders : 0;
  const supply = Math.round(Math.min(1, supplyRatio / 0.5) * 30); // 50% online = full marks

  const staleRatio = i.activeOrders > 0 ? i.staleOrders / i.activeOrders : 0;
  const flow = Math.round((1 - Math.min(1, staleRatio)) * 30);

  const errRatio = i.totalEvents > 0 ? i.errorEvents / i.totalEvents : 0;
  const errors = Math.round((1 - Math.min(1, errRatio / 0.15)) * 20); // 15% errors = zero

  const cancels = Math.round((1 - Math.min(1, i.cancellationRate / 40)) * 20); // 40% cancels = zero

  const parts: HealthComponent[] = [
    { key: 'supply', label: 'تغطية المقدمين', score: supply, detail: `${i.onlineProviders} متصل من ${i.totalProviders}` },
    { key: 'flow', label: 'انسياب الطلبات', score: flow, detail: `${i.staleOrders} طلب متعطل من ${i.activeOrders} نشط` },
    { key: 'errors', label: 'استقرار التطبيق', score: errors, detail: `${i.errorEvents} خطأ من ${i.totalEvents} حدث` },
    { key: 'cancels', label: 'جودة الإتمام', score: cancels, detail: `إلغاء ${i.cancellationRate.toFixed(1)}%` },
  ];
  const score = supply + flow + errors + cancels;
  return { score, grade: score >= 80 ? 'ok' : score >= 55 ? 'warn' : 'bad', parts };
}

/** Hours between two timestamps, null-safe. */
export function hoursBetween(a: unknown, b: unknown): number | null {
  if (!a || !b) return null;
  const t1 = new Date(String(a)).getTime();
  const t2 = new Date(String(b)).getTime();
  if (Number.isNaN(t1) || Number.isNaN(t2)) return null;
  return Math.abs(t2 - t1) / 36e5;
}

export function isoDaysAgo(days: number): string {
  const d = new Date();
  d.setDate(d.getDate() - days);
  return d.toISOString().slice(0, 10);
}
