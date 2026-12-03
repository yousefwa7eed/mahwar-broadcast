import { useCallback, useEffect, useState } from 'react';
import type { ViewProps } from '../App';
import { Badge, Btn, Card, CardHead, Chip, Empty, ErrorBlock, Input, Pager, Skel, Tabs, useToast } from '../components/ui';
import { Icon } from '../components/Icon';
import { rpc, rpcErrorText } from '../lib/rpc';
import { fmtAgo, fmtDateTime, fmtDuration, fmtNum, fmtPct } from '../lib/format';
import { CLIENT_EVENT_KIND, CLIENT_EVENT_SEVERITY, screenLabel } from '../lib/constants';

type EventRow = {
  id: string;
  created_at: string;
  user_id: string | null;
  user_name: string | null;
  user_phone: string | null;
  user_role: string | null;
  kind: string;
  name: string;
  severity: string;
  occurrences: number;
  duration_ms: number | null;
  http_status: number | null;
  detail: Record<string, unknown> | null;
  app_version: string | null;
  platform: string | null;
  mode: string | null;
  total_count: number;
};

const PAGE = 30;
const KINDS = ['all', 'error', 'request', 'page', 'auth'] as const;

export function Telemetry({ digest, go }: ViewProps) {
  const toast = useToast();
  const [rows, setRows] = useState<EventRow[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const [kind, setKind] = useState<string>('all');
  const [severity, setSeverity] = useState('');
  const [days, setDays] = useState<'1' | '7' | '30'>('7');
  const [search, setSearch] = useState('');
  const [q, setQ] = useState('');
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const [open, setOpen] = useState<string | null>(null);

  const events = digest?.events ?? null;

  const load = useCallback(async () => {
    setBusy(true);
    try {
      const data = await rpc<EventRow[]>(
        'admin_client_events',
        {
          p_days: Number(days),
          p_kind: kind === 'all' ? null : kind,
          p_severity: severity || null,
          p_search: q || null,
          p_page: page,
          p_page_size: PAGE,
        },
        { fresh: true },
      );
      setRows(data);
      setTotal(Number(data[0]?.total_count ?? 0));
      setErr('');
    } catch (e) {
      setErr(rpcErrorText(e));
      setRows([]);
    } finally {
      setBusy(false);
    }
  }, [days, kind, severity, q, page]);

  useEffect(() => { void load(); }, [load]);
  useEffect(() => {
    const t = window.setTimeout(() => { setPage(1); setQ(search.trim()); }, 350);
    return () => window.clearTimeout(t);
  }, [search]);

  const pages = Math.max(1, Math.ceil(total / PAGE));
  const rate = events && events.stats.events > 0 ? (events.stats.errors / events.stats.events) * 100 : 0;
  const topErrors = (events?.top ?? []).filter((t) => t.severity === 'error').slice(0, 6);
  const topNotices = (events?.top ?? []).filter((t) => t.severity !== 'error').slice(0, 6);
  const filterBy = (name: string) => { setPage(1); setQ(name); setSearch(name); };

  return (
    <>
      {ensureBanner(events)}

      <div className="grid k4" style={{ gap: 12 }}>
        <Kpi label="أحداث مسجّلة" value={events ? fmtNum(events.stats.events) : '—'} hint="آخر 7 أيام" icon="activity" />
        <Kpi label="أخطاء" value={events ? fmtNum(events.stats.errors) : '—'} hint={events ? `${fmtPct(rate)} من الأحداث` : '—'} icon="bug" tone={rate > 10 ? 'bad' : rate > 2 ? 'warn' : 'ok'} />
        <Kpi label="مستخدمون متأثرون" value={events ? fmtNum(events.stats.users) : '—'} hint="فريدون" icon="users" />
        <Kpi label="بطء مرصود" value={events ? fmtNum(events.stats.slow) : '—'} hint="أحداث لها زمن استجابة" icon="hourglass" />
      </div>

      <div className="grid cols-2" style={{ gap: 12 }}>
        <Card>
          <CardHead icon="alert" title="أعلى التوقيعات" hint="انقر لتصفية السجل تحتها" />
          {!events ? <Skel h={90} /> : events.top.length === 0 ? (
            <Empty icon="check" title="لا تعثّرات مسجّلة" hint="لا شيء يستدعي التدخل في هذه النافذة." />
          ) : (
            <div className="list">
              <div className="tiny dim" style={{ padding: '6px 2px 2px' }}>أخطاء فعلية (severity = error)</div>
              {topErrors.length
                ? topErrors.map((t) => <SignatureRow key={t.kind + t.name} t={t} onClick={() => filterBy(t.name)} />)
                : <div className="small muted" style={{ padding: '2px 2px 8px' }}>لا أخطاء — الباقي كله بطء أو تحذيرات.</div>}
              {topNotices.length ? (
                <>
                  <div className="tiny dim" style={{ padding: '8px 2px 2px' }}>بطء وتحذيرات (warn)</div>
                  {topNotices.map((t) => <SignatureRow key={t.kind + t.name} t={t} onClick={() => filterBy(t.name)} />)}
                </>
              ) : null}
            </div>
          )}
        </Card>

        <Card>
          <CardHead icon="route" title="أين يتوه المستخدمون؟" hint="شاشات بأطول مكوث" />
          {!digest?.paths ? <Empty icon="route" title="تتبع المسارات غير مسجّل بعد" hint="حتاج تشغيل SQL الخاص بالمسارات من الإعدادات." /> : (
            <TopScreens paths={digest.paths} onGo={() => go('journeys')} />
          )}
        </Card>
      </div>

      <Card>
        <CardHead icon="info" title="على أي أساس تُحسب الأخطاء والبطء؟" hint="كل رقم هنا له مصدر تقني قابل للتتبع" />
        <div className="small" style={{ lineHeight: 1.9 }}>
          <div><b>داخل التطبيق نفسه:</b> كل طلب يمرّ عبر عميل HTTP مراقب (<code dir="ltr">TelemetryHttpClient</code> في <code dir="ltr">client_telemetry.dart</code>) يقيس مسار الطلب وزمنه وحالته، ويرسل الأحداث إلى جدول <code dir="ltr">client_events</code> عبر <code dir="ltr">log_client_events</code> — تجميع داخلي كل 60 ثانية، وأول ما تُفتح هنا تقرأ دالة <code dir="ltr">admin_client_events_overview</code>.</div>
          <div><b>القواعد الثابتة:</b> 5xx = خطأ · 408/429 = تحذير · 401 = تحذير (جلسة) · RPC/DB/Functions أبطأ من 4 ثوانٍ = تحذير، وأبطأ من 12 ثانية = خطأ · شاشة تُبنى في أكثر من 2.5 ثانية = تحذير · خروج جلسة بدون طلب المستخدم = خطأ.</div>
          <div><b>العدّ:</b> «أحداث مسجّلة» آخر 7 أيام، «أخطاء» منها severity=error فقط، «مستخدمون متأثرون» فريدون، «بطء مرصود» أحداث تحمل زمنًا. السجل أسفل الصفحة يفتح نافذة 24 ساعة/7/30 يومًا.</div>
          <div><b>من أين تأتي النصيحة؟</b> كل توقيع يُترجم لاقتراح حسب نوعه — افتح أي حدث لترى المستخدم والوضع، ثم اربطه بسجلات الخادم من صفحة الإعدادات.</div>
        </div>
      </Card>

      <div className="toolbar">
        <Tabs value={days} onChange={(v) => { setDays(v); setPage(1); }} options={[{ value: '1', label: '24 ساعة' }, { value: '7', label: '7 أيام' }, { value: '30', label: '30 يومًا' }]} />
        <div className="chips-row">
          {KINDS.map((k) => <Chip key={k} on={kind === k} onClick={() => { setKind(k); setPage(1); }}>{k === 'all' ? 'الكل' : CLIENT_EVENT_KIND[k] ?? k}</Chip>)}
        </div>
        <div className="chips-row">
          {['', 'error', 'warn', 'info'].map((s) => (
            <Chip key={s || 'any'} on={severity === s} onClick={() => { setSeverity(s); setPage(1); }}>
              {s === '' ? 'أي خطورة' : CLIENT_EVENT_SEVERITY[s]?.label ?? s}
            </Chip>
          ))}
        </div>
        <div className="search-inline grow">
          <Icon name="search" size={15} />
          <input value={search} onChange={(e) => setSearch(e.target.value)} placeholder="اسم الحدث، مستخدم، هاتف…" />
        </div>
        <Btn size="sm" variant="ghost" icon="refresh" busy={busy} onClick={() => void load()}>تحديث</Btn>
      </div>

      {err ? <ErrorBlock text={err} retry={() => void load()} /> : null}

      <Card style={{ padding: 0 }}>
        {busy && rows.length === 0 ? (
          <div style={{ padding: 16, display: 'flex', flexDirection: 'column', gap: 10 }}>{Array.from({ length: 8 }).map((_, i) => <Skel key={i} h={18} />)}</div>
        ) : rows.length === 0 ? (
          <Empty icon="activity" title="لا أحداث في هذه النافذة" hint={events ? 'جرّب توسيع المدة أو إزالة الفلاتر.' : 'السجل الخادم لم يُفعَّل بعد.'} />
        ) : (
          <div className="list">
            {rows.map((r) => {
              const sev = CLIENT_EVENT_SEVERITY[r.severity] ?? CLIENT_EVENT_SEVERITY.info;
              const isOpen = open === r.id;
              return (
                <div key={r.id} className={`row-item ${r.severity === 'error' ? 'row-error' : ''}`}>
                  <button className="row-main" onClick={() => setOpen(isOpen ? null : r.id)}>
                    <Badge tone={sev.tone}>{sev.label}</Badge>
                    <span className="grow">
                      <span className="t">{r.name}</span>
                      <span className="s">
                        {' '}· {CLIENT_EVENT_KIND[r.kind] ?? r.kind}
                        {r.user_name ? ` · ${r.user_name}` : ''}
                        {r.user_phone ? ` · ${r.user_phone}` : ''}
                        {r.http_status ? ` · HTTP ${r.http_status}` : ''}
                        {r.duration_ms != null ? ` · ${fmtDuration(r.duration_ms / 1000)}` : ''}
                        {r.occurrences > 1 ? ` · ×${fmtNum(r.occurrences)}` : ''}
                      </span>
                    </span>
                    <span className="tiny dim">{r.app_version ?? ''} {r.platform ? `· ${r.platform}` : ''}</span>
                    <span className="tiny dim">{fmtAgo(r.created_at)}</span>
                    <Icon name={isOpen ? 'chevronU' : 'chevronD'} size={14} />
                  </button>
                  {isOpen ? (
                    <div className="row-detail">
                      <div className="banner" style={{ marginBottom: 8 }}>
                        <Icon name="spark" size={15} />
                        <span className="grow small">{suggestFor(r)}</span>
                      </div>
                      <div className="kv" style={{ marginBottom: 8 }}>
                        <dt>التوقيت</dt><dd>{fmtDateTime(r.created_at)}</dd>
                        <dt>المستخدم</dt><dd>{r.user_name ?? '—'}{r.user_phone ? ` · ${r.user_phone}` : ''}{r.user_role ? ` (${r.user_role})` : ''}</dd>
                        <dt>الوضع</dt><dd>{r.mode ?? '—'} {r.platform ? `· ${r.platform}` : ''}</dd>
                        <dt>المعرّف</dt><dd className="mono" dir="ltr">{r.id}</dd>
                      </div>
                      <pre className="codeblock" dir="ltr">{JSON.stringify(r.detail ?? {}, null, 2)}</pre>
                      <div className="hstack">
                        <Btn size="sm" variant="ghost" icon="copy" onClick={() => {
                          const payload = JSON.stringify({ ...r, total_count: undefined }, null, 2);
                          void navigator.clipboard.writeText(payload).then(() => toast.push('نُسخ الحدث كاملًا', 'ok'));
                        }}>نسخ الحدث</Btn>
                        {r.user_id ? <Btn size="sm" variant="ghost" icon="users" onClick={() => go(`users?u=${r.user_id}`)}>افتح ملف المستخدم</Btn> : null}
                      </div>
                    </div>
                  ) : null}
                </div>
              );
            })}
          </div>
        )}
      </Card>

      {rows.length > 0 ? (
        <Pager page={page} pages={pages} total={total} onPrev={() => setPage((p) => Math.max(1, p - 1))} onNext={() => setPage((p) => Math.min(pages, p + 1))} />
      ) : null}
    </>
  );
}

function SignatureRow({ t, onClick }: { t: { kind: string; name: string; severity: string; events: number; users: number; last_seen: string }; onClick: () => void }) {
  const sev = CLIENT_EVENT_SEVERITY[t.severity] ?? CLIENT_EVENT_SEVERITY.info;
  return (
    <button className="row-item row-btn" onClick={onClick}>
      <Badge tone={sev.tone}>{sev.label}</Badge>
      <span className="grow">
        <span className="t">{t.name}</span>
        <span className="s"> · {CLIENT_EVENT_KIND[t.kind] ?? t.kind} · {fmtNum(t.users)} مستخدم · آخرها {fmtAgo(t.last_seen)}</span>
      </span>
      <b>{fmtNum(t.events)}</b>
    </button>
  );
}

function suggestFor(r: EventRow): string {
  const src = `المصدر: ${CLIENT_EVENT_KIND[r.kind] ?? r.kind} مرسل من التطبيق (${r.name}). `;
  if (r.name.endsWith('/network')) return src + 'الطلب لم يصل للخادم أصلًا — شبكة المستخدم انقطعت أو الطلب انتهت مهلته. راجع الاتصال قبل أي شيء آخر.';
  if (r.name.endsWith('/401')) return src + 'الخادم رفض الجلسة — التوكن انتهى أو رُفض تجديده. راجع زمن الجلسة وسجل تجديد التوكن لهذا المستخدم.';
  if (r.name.endsWith('/429')) return src + 'المزوّد يحدّ الطلبات (rate limit) — لو تكرر مع many users فالمطلوب تقليل عدد الطلبات لا إصلاح الخادم.';
  if (/\/5\d\d$/.test(r.name)) return src + 'خطأ من الخادم/الدالة نفسها — افتح سجلات Edge Functions في نفس الدقيقة لهذه الدالة.';
  if (r.name.endsWith('/slow')) return src + 'الطلب استغرق أكثر من 4 ثوانٍ (أكثر من 12 = خطأ) — ابحث عن استعلام بلا فهرس أو نداءات متتالية يمكن دمجها.';
  if (r.name.startsWith('page/')) return src + 'بناء الشاشة أبطأ من 2.5 ثانية — عدد استعلامات الشاشة أو قائمة طويلة تُبنى دفعة واحدة.';
  if (r.name.startsWith('error/')) return src + 'خطأ إطار غير معالج داخل التطبيق — التفاصيل تحمل أول سطر من مكان الخطأ، وانظر Crashlytics لنفس التوقيت.';
  if (r.name.startsWith('auth/signout-unexpected')) return src + 'الجلسة انتهت بدون طلب المستخدم — راجع آخر حالة تجديد توكن في التفاصيل (last_refresh_status).';
  return src + 'افتح التفاصيل لترى المستخدم والوضع، ثم أعد إنتاج الحدث في نفس الشاشة.';
}

function ensureBanner(events: unknown) {
  if (events) return null;
  return (
    <div className="banner warn">
      <Icon name="alert" size={16} />
      <span className="grow">
        سجل أحداث التطبيق غير مفعّل على الخادم بعد. شغّل ملف <code dir="ltr">admin_control_center.sql</code> من صفحة الإعدادات
        ليبدأ التطبيق بإرسال كل حدث (شاشة، طلب شبكة، خطأ) ويظهر هنا تلقائيًا.
      </span>
    </div>
  );
}

function Kpi({ label, value, hint, icon, tone }: { label: string; value: string; hint: string; icon: string; tone?: 'ok' | 'warn' | 'bad' }) {
  return (
    <Card className={`kpi ${tone ?? ''}`}>
      <div className="kpi-top"><span className="kpi-ico"><Icon name={icon} size={16} /></span>{label}</div>
      <b className="kpi-value">{value}</b>
      <span className="kpi-hint">{hint}</span>
    </Card>
  );
}

function TopScreens({ paths, onGo }: { paths: NonNullable<ViewProps['digest']>['paths']; onGo: () => void }) {
  const rows = (paths?.roles?.provider?.screens ?? []).slice(0, 4).concat((paths?.roles?.car_owner?.screens ?? []).slice(0, 4));
  if (!rows.length) return <Empty icon="route" title="لا مكوث مسجّل" hint="سيظهر بعد تفعيل تتبع الشاشات." />;
  const max = Math.max(...rows.map((r) => r.avg_sec), 1);
  return (
    <>
      <div className="list">
        {rows.map((r, i) => (
          <div key={r.screen + i} className="row-item">
            <span className="grow">{screenLabel(r.screen)}</span>
            <span className="mini-bar"><span style={{ width: `${(r.avg_sec / max) * 100}%` }} /></span>
            <span className="small muted">{fmtDuration(r.avg_sec)}</span>
          </div>
        ))}
      </div>
      <Btn size="sm" variant="link" onClick={onGo}>تحليل المسارات الكامل ←</Btn>
    </>
  );
}
