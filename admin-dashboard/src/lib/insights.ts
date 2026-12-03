import { rpcOptional } from './rpc';
import {
  anomalies,
  funnel,
  healthScore,
  median,
  num,
  safeRate,
  trend,
  type Anomaly,
  type FunnelStep,
  type SeriesPoint,
} from './analytics';
import { screenLabel, CLIENT_EVENT_KIND } from './constants';

export type Counts = {
  users_total: number;
  users_owners: number;
  users_providers: number;
  providers_online: number;
  users_created_24h: number;
  users_created_7d: number;
  users_phone_verified: number;
  users_phone_unverified: number;
  orders_total: number;
  orders_created_24h: number;
  orders_created_7d: number;
  orders_by_status: Record<string, number>;
  notifications_total: number;
};

export type Analytics = {
  series: SeriesPoint[];
  funnel: {
    registered: number;
    phone_verified: number;
    active_last7d: number;
    made_order: number;
    completed_order: number;
    rated: number;
  };
  retention: {
    last_1d: number;
    last_7d: number;
    last_30d: number;
    banned: number;
    online_providers: number;
  };
};

export type EventsOverview = {
  days: number;
  stats: { events: number; errors: number; warns: number; users: number; auth_events: number; slow: number };
  top: { kind: string; name: string; severity: string; events: number; users: number; last_seen: string }[];
};

export type PagePaths = {
  roles: Record<string, {
    users: number;
    events: number;
    screens: { screen: string; visits: number; avg_sec: number; total_sec: number }[];
    paths: { from: string; to: string; count: number; avg_sec: number }[];
  }>;
  generated_at: string | null;
};

export type Finding = { tone: 'ok' | 'warn' | 'bad' | 'info'; title: string; detail: string };

export type Digest = {
  at: string;
  counts: Counts | null;
  analytics: Analytics | null;
  events: EventsOverview | null;
  paths: PagePaths | null;
  series: SeriesPoint[];
  funnelSteps: FunnelStep[];
  anomalies: Anomaly[];
  health: { score: number; grade: 'ok' | 'warn' | 'bad'; parts: { key: string; label: string; score: number; detail: string }[] } | null;
  errorRate: number;
  findings: Finding[];
  conversion: { orderFromVerified: number; completionFromOrder: number; rateFromCompleted: number };
  trends: { orders: ReturnType<typeof trend>; completed: ReturnType<typeof trend>; users: ReturnType<typeof trend> } | null;
};

/** All sources in parallel — no waterfalls. Any optional source failing is fine. */
export async function loadDigest(): Promise<Digest> {
  const [counts, analytics, events, paths] = await Promise.all([
    rpcOptional<Counts>('admin_dashboard_counts'),
    rpcOptional<Analytics>('admin_dashboard_analytics'),
    rpcOptional<EventsOverview>('admin_client_events_overview', { p_days: 7 }),
    rpcOptional<PagePaths>('admin_page_paths'),
  ]);

  const series = analytics?.series ?? [];
  const f = analytics?.funnel;
  const funnelSteps = f
    ? funnel([
        { label: 'حساب مسجّل', count: f.registered },
        { label: 'هاتف موثّق', count: f.phone_verified },
        { label: 'نشِط آخر 7 أيام', count: f.active_last7d },
        { label: 'أنشأ طلبًا', count: f.made_order },
        { label: 'أتمّ طلبًا', count: f.completed_order },
        { label: 'تلقّى تقييمًا', count: f.rated },
      ])
    : [];

  const activeOrders =
    num(counts?.orders_by_status?.pending) +
    num(counts?.orders_by_status?.priced) +
    num(counts?.orders_by_status?.confirmed) +
    num(counts?.orders_by_status?.awaiting_completion);

  const ordersTotal = num(counts?.orders_total);
  const completed = num(counts?.orders_by_status?.completed);
  const cancelled = num(counts?.orders_by_status?.cancelled);
  const cancellationRate = safeRate(cancelled, ordersTotal);
  const errorRate = events && events.stats.events > 0 ? safeRate(events.stats.errors, events.stats.events) : 0;

  // Stale orders cannot be measured without order ages on this payload; use
  // the confirmed+priced backlog as the flow pressure proxy.
  const backlog = num(counts?.orders_by_status?.priced) + num(counts?.orders_by_status?.confirmed);

  const health = counts
    ? healthScore({
        onlineProviders: num(counts.providers_online),
        totalProviders: num(counts.users_providers),
        activeOrders,
        staleOrders: backlog,
        cancellationRate,
        errorEvents: num(events?.stats.errors),
        totalEvents: num(events?.stats.events),
      })
    : null;

  const conversion = {
    orderFromVerified: safeRate(num(f?.made_order), num(f?.phone_verified)),
    completionFromOrder: safeRate(num(f?.completed_order), num(f?.made_order)),
    rateFromCompleted: safeRate(num(f?.rated), num(f?.completed_order)),
  };

  const trends = series.length
    ? {
        orders: trend(series, 'orders_created'),
        completed: trend(series, 'orders_completed'),
        users: trend(series, 'users_created'),
      }
    : null;

  const anomaliesFound = series.length
    ? [...anomalies(series, 'orders_created'), ...anomalies(series, 'users_created')]
    : [];

  const findings: Finding[] = [];
  if (counts) {
    const onlineRatio = safeRate(num(counts.providers_online), num(counts.users_providers));
    if (onlineRatio < 30) {
      findings.push({
        tone: 'bad',
        title: 'تغطية المقدمين ضعيفة',
        detail: `${num(counts.providers_online)} متصل من ${num(counts.users_providers)} (${onlineRatio.toFixed(0)}%). أي طلب جديد هيوصل لقائمة قصيرة جدًا.`,
      });
    } else if (onlineRatio < 60) {
      findings.push({
        tone: 'warn',
        title: 'التغطية تحت النصف',
        detail: `${onlineRatio.toFixed(0)}% من المقدمين متصلون الآن. راقب الساعات القادمة.`,
      });
    } else {
      findings.push({ tone: 'ok', title: 'تغطية جيدة الآن', detail: `${onlineRatio.toFixed(0)}% من المقدمين متصلون.` });
    }
  }
  if (funnelSteps.length) {
    const leaks = funnelSteps.slice(1).map((s, i) => ({ ...s, lost: s.droppedFromPrev, prevLabel: funnelSteps[i].label }));
    const worst = leaks.sort((a, b) => b.lost - a.lost)[0];
    if (worst && worst.lost > 0) {
      findings.push({
        tone: 'warn',
        title: `أكبر تسريب في المسار: بعد «${worst.prevLabel}»`,
        detail: `${worst.lost.toLocaleString('ar-EG-u-nu-latn')} حسابًا لم يكمل إلى «${worst.label}» (${worst.ofPrev}% استمرار). راجع المسارات لمعرفة أين يتوقفون.`,
      });
    }
  }
  if (events && num(events.stats.errors) > 0) {
    const top = events.top.find((t) => t.severity === 'error');
    findings.push({
      tone: errorRate > 10 ? 'bad' : 'warn',
      title: `أعلى خطأ: ${top?.name ?? 'غير معروف'}`,
      detail: `${num(events.stats.errors).toLocaleString('ar-EG-u-nu-latn')} خطأ من ${num(events.stats.events).toLocaleString('ar-EG-u-nu-latn')} حدث (${errorRate.toFixed(1)}%) في 7 أيام، أثّر على ${num(events.stats.users).toLocaleString('ar-EG-u-nu-latn')} مستخدم.`,
    });
  }
  if (analytics && num(analytics.retention.last_7d) > 0 && num(counts?.users_total) > 0) {
    const activeRatio = safeRate(num(analytics.retention.last_7d), num(counts?.users_total));
    if (activeRatio < 25) {
      findings.push({
        tone: 'info',
        title: 'قاعدة المستخدمين نائمة',
        detail: `${activeRatio.toFixed(0)}% فقط دخلوا آخر 7 أيام. المشكلة ليست في التسجيل بل في العودة — هذه أولوية تالية.`,
      });
    }
  }
  if (trends && trends.orders.changePct != null && trends.completed.changePct != null) {
    if (trends.orders.changePct > 10 && trends.completed.changePct < 0) {
      findings.push({
        tone: 'bad',
        title: 'طلبات تزيد وإتمام يقل',
        detail: `الطلبات ${trends.orders.changePct.toFixed(0)}% أعلى من الأسبوع السابق، والإتمام ${Math.abs(trends.completed.changePct).toFixed(0)}% أقل. راقب الرفض/الإلغاء.`,
      });
    }
  }
  if (anomaliesFound.length) {
    findings.push({
      tone: 'info',
      title: 'أيام خارج النمط',
      detail: anomaliesFound
        .slice(0, 3)
        .map((a) => `${a.day}: ${a.direction === 'spike' ? 'قفزة' : 'هبوط'} (${a.value})`)
        .join(' · '),
    });
  }

  return {
    at: new Date().toISOString(),
    counts,
    analytics,
    events,
    paths,
    series,
    funnelSteps,
    anomalies: anomaliesFound,
    health,
    errorRate,
    findings,
    conversion,
    trends,
  };
}

/** Median dwell across screens for one role — used to spot confusing screens. */
export function screenDwell(paths: PagePaths | null, role: string) {
  const r = paths?.roles?.[role];
  if (!r) return [];
  const avg = r.screens.map((s) => num(s.avg_sec));
  const med = median(avg);
  return r.screens
    .map((s) => ({ ...s, label: screenLabel(s.screen), vsMedian: med > 0 ? s.avg_sec / med : 1 }))
    .sort((a, b) => b.avg_sec - a.avg_sec);
}

/** Compact text digest handed to an LLM (or shown when copying for external use). */
export function digestPrompt(d: Digest): string {
  const lines: string[] = [];
  lines.push(`لقطة تشغيل محور — ${new Date(d.at).toLocaleString('ar-EG-u-nu-latn')}`);
  if (d.counts) {
    const c = d.counts;
    lines.push(
      `المستخدمون: ${c.users_total} (عملاء ${c.users_owners} / مقدمون ${c.users_providers}، متصلون ${c.providers_online})`,
      `جديد: ${c.users_created_24h} خلال 24س، ${c.users_created_7d} خلال 7أ`,
      `الطلبات: ${c.orders_total} إجمالًا، ${c.orders_created_24h} خلال 24س`,
      `الطلبات بالحالة: ${Object.entries(c.orders_by_status ?? {}).map(([k, v]) => `${k}=${v}`).join('، ')}`,
    );
  }
  if (d.funnelSteps.length) {
    lines.push('المسار: ' + d.funnelSteps.map((s) => `${s.label} ${s.count} (${s.ofFirst}%)`).join(' ← '));
  }
  if (d.events) {
    lines.push(`أحداث التطبيق 7 أيام: ${d.events.stats.events}، أخطاء ${d.events.stats.errors}، متأثرون ${d.events.stats.users}`);
    lines.push('أعلى المشاكل: ' + d.events.top.slice(0, 6).map((t) => `${CLIENT_EVENT_KIND[t.kind] ?? t.kind}/${t.name}×${t.events}`).join('، '));
  }
  if (d.health) lines.push(`صحة التشغيل: ${d.health.score}/100 (${d.health.grade})`);
  lines.push('ملاحظات محسوبة: ' + d.findings.map((f) => f.title).join(' · '));
  return lines.join('\n');
}

/** Rule-based answer used when no LLM key is configured. Honest, not magic. */
export function localAnswer(q: string, d: Digest): string {
  const s = q.trim();
  const has = (...words: string[]) => words.some((w) => s.includes(w));
  const n = (v: unknown) => num(v).toLocaleString('ar-EG-u-nu-latn');

  if (has('تحويل', 'كونفيرجن', 'مسار', 'funnel', 'تسريب')) {
    if (!d.funnelSteps.length) return 'بيانات المسار غير متاحة الآن.';
    return [
      'المسار الحالي:',
      ...d.funnelSteps.map((f) => `• ${f.label}: ${n(f.count)} (${f.ofFirst}% من البداية${f.droppedFromPrev ? `، توقف ${n(f.droppedFromPrev)}` : ''})`),
      '',
      `أكبر تسريب: ${d.findings.find((x) => x.title.includes('تسريب'))?.detail ?? 'غير محدد'}`,
    ].join('\n');
  }
  if (has('خطأ', 'أخطاء', 'باج', 'bug', 'crash', 'بطء', 'بطيء')) {
    if (!d.events) return 'لا توجد بيانات أحداث الآن.';
    const top = d.events.top.slice(0, 5);
    return [
      `معدل الخطأ ${d.errorRate.toFixed(1)}% خلال ${d.events.days} أيام (${n(d.events.stats.errors)} خطأ).`,
      'الأكثر تكرارًا:',
      ...top.map((t) => `• ${t.name} — ${n(t.events)} مرة، ${n(t.users)} مستخدم، آخرها ${new Date(t.last_seen).toLocaleString('ar-EG-u-nu-latn')}`),
      '',
      'افتح «الأخطاء والتتبع» لتفاصيل كل حدث والمستخدمين المتأثرين.',
    ].join('\n');
  }
  if (has('مقدم', 'مقدمين', 'عرض', 'عروض', 'تغطية', 'سعة')) {
    const c = d.counts;
    if (!c) return 'لا توجد بيانات مستخدمين الآن.';
    const ratio = safeRate(c.providers_online, c.users_providers);
    return [
      `المقدمون: ${n(c.users_providers)} إجمالًا، ${n(c.providers_online)} متصلون الآن (${ratio.toFixed(0)}%).`,
      ratio < 30 ? 'التغطية ضعيفة — الطلبات الجديدة قد لا تجد عروضًا كافية.' : 'التغطية في نطاق مقبول.',
      `طلبات قيد التشغيل الآن: ${n(num(c.orders_by_status?.pending) + num(c.orders_by_status?.priced) + num(c.orders_by_status?.confirmed))}.`,
    ].join('\n');
  }
  if (has('إلغاء', 'الغاء', 'رفض')) {
    const c = d.counts;
    if (!c) return 'لا توجد بيانات الآن.';
    const total = num(c.orders_total);
    return [
      `إلغاء: ${n(c.orders_by_status?.cancelled)} من ${n(total)} طلب (${safeRate(num(c.orders_by_status?.cancelled), total).toFixed(1)}%).`,
      `رفض مقدم: ${n(c.orders_by_status?.rejected_by_provider)} · رفض مالك: ${n(c.orders_by_status?.rejected_by_owner)}.`,
    ].join('\n');
  }
  if (has('صحة', 'الحالة', 'health', 'وضع')) {
    if (!d.health) return 'لا توجد بيانات كافية.';
    return [`صحة التشغيل ${d.health.score}/100.`, ...d.health.parts.map((p) => `• ${p.label}: ${p.score} — ${p.detail}`)].join('\n');
  }
  // default: factual briefing
  return [
    'خلاصة سريعة من البيانات الحية:',
    ...d.findings.slice(0, 5).map((f) => `• ${f.title}: ${f.detail}`),
    '',
    'جرّب أسئلة مباشرة: «مين أكبر تسريب في المسار؟» · «إيه أكتر خطأ؟» · «إيه وضع التغطية؟»',
  ].join('\n');
}
