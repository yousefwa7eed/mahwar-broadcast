import { useCallback, useEffect, useMemo, useState } from 'react';
import { supabase } from './lib/supabase';
import { AuthGate } from './auth/AuthGate';
import { Icon } from './components/Icon';
import { Brand } from './components/Brand';
import { ToastHost, useToast, ErrorBlock } from './components/ui';
import { CommandPalette } from './components/CommandPalette';
import { AiPanel } from './components/AiPanel';
import { NAV, navByKey } from './lib/constants';
import { loadDigest, type Digest } from './lib/insights';
import { getSettings, setSettings, onSettings, getAiKey } from './lib/settings';
import { listModels, pickModel } from './lib/ai';
import { missingFns, onMissingChange } from './lib/rpc';
import { Overview } from './views/Overview';
import { Capacity } from './views/Capacity';
import { Users } from './views/Users';
import { Orders } from './views/Orders';
import { AnalyticsView } from './views/AnalyticsView';
import { Journeys } from './views/Journeys';
import { Telemetry } from './views/Telemetry';
import { Moderation } from './views/Moderation';
import { ReportsView } from './views/ReportsView';
import { Support } from './views/Support';
import { Messages } from './views/Messages';
import { Exports } from './views/Exports';
import { AiView } from './views/AiView';
import { Settings } from './views/Settings';

export type Route = { view: string; params: URLSearchParams };
export type ViewProps = {
  route: Route;
  go: (path: string) => void;
  digest: Digest | null;
  reloadDigest: () => void;
};

const VIEWS: Record<string, (p: ViewProps) => JSX.Element> = {
  overview: Overview,
  capacity: Capacity,
  users: Users,
  orders: Orders,
  analytics: AnalyticsView,
  journeys: Journeys,
  telemetry: Telemetry,
  moderation: Moderation,
  reports: ReportsView,
  support: Support,
  messages: Messages,
  exports: Exports,
  ai: AiView,
  settings: Settings,
};

function parseHash(): Route {
  const raw = location.hash.replace(/^#\/?/, '');
  const [path, qs] = raw.split('?');
  const view = VIEWS[path] ? path : 'overview';
  return { view, params: new URLSearchParams(qs ?? '') };
}

export function App() {
  return (
    <ToastHost>
      <AuthGate>{() => <Shell />}</AuthGate>
    </ToastHost>
  );
}

function Shell() {
  const toast = useToast();
  const [route, setRoute] = useState<Route>(parseHash);
  const [digest, setDigest] = useState<Digest | null>(null);
  const [digestErr, setDigestErr] = useState('');
  const [paletteOpen, setPaletteOpen] = useState(false);
  const [mini, setMini] = useState(false);
  const [tick, setTick] = useState(0);
  const [missing, setMissing] = useState(missingFns.size);
  const [email, setEmail] = useState('');

  const go = useCallback((path: string) => {
    location.hash = '#/' + path;
  }, []);

  useEffect(() => {
    const onHash = () => setRoute(parseHash());
    window.addEventListener('hashchange', onHash);
    if (!location.hash) location.hash = '#/overview';
    return () => window.removeEventListener('hashchange', onHash);
  }, []);

  useEffect(() => {
    const h = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k') {
        e.preventDefault();
        setPaletteOpen((v) => !v);
      }
    };
    window.addEventListener('keydown', h);
    return () => window.removeEventListener('keydown', h);
  }, []);

  useEffect(() => {
    const off = onMissingChange(() => setMissing(missingFns.size));
    return () => { off(); };
  }, []);
  useEffect(() => {
    const off = onSettings(() => setTick((t) => t + 1));
    return () => { off(); };
  }, []);

  // مرة واحدة عند الفتح: لو الموديل المحفوظ اختفى من المزوّد، نختار متاحًا ونحفظه.
  useEffect(() => {
    void (async () => {
      try {
        const s = getSettings();
        const k = (await getAiKey()).trim();
        if (!k) return;
        const ids = await listModels(s.aiBaseUrl, k);
        const pick = pickModel(ids, s.aiModel);
        if (pick && pick !== s.aiModel) {
          setSettings({ aiModel: pick });
          toast.push(`المزوّد مش بيعرض «${s.aiModel}» — اخترت «${pick}» تلقائيًا`, 'info');
        }
      } catch {
        /* المزوّد غير متاح الآن — نكمل بالمحفوظ */
      }
    })();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const reloadDigest = useCallback(async () => {
    try {
      const d = await loadDigest();
      setDigest(d);
      setDigestErr('');
    } catch (e) {
      setDigestErr((e as Error)?.message ?? String(e));
    }
  }, []);

  useEffect(() => { void reloadDigest(); }, [reloadDigest]);

  useEffect(() => {
    const secs = getSettings().refreshSeconds;
    if (!secs || secs <= 0) return;
    const t = window.setInterval(() => {
      if (document.visibilityState === 'visible') void reloadDigest();
    }, secs * 1000);
    return () => window.clearInterval(t);
  }, [reloadDigest, tick]);

  useEffect(() => {
    void supabase.auth.getUser().then(({ data }) => setEmail(data.user?.email ?? ''));
  }, []);

  const viewDef = navByKey(route.view);
  const View = VIEWS[route.view] ?? Overview;
  const groups = useMemo(() => {
    const order: string[] = ['عمليات', 'تحليل', 'مستخدمون', 'حوكمة'];
    return order.map((g) => ({ g, items: NAV.filter((n) => n.group === g) }));
  }, []);

  const logout = async () => {
    await supabase.auth.signOut();
    location.reload();
  };

  return (
    <div className="shell">
      <aside className={`sidebar ${mini ? 'mini' : ''}`}>
        <Brand compact={mini} />
        <nav className="nav">
          {groups.map(({ g, items }) => (
            <div key={g}>
              <div className="nav-group">{g}</div>
              {items.map((n) => (
                <button
                  key={n.key}
                  className={`nav-item ${route.view === n.key ? 'active' : ''}`}
                  onClick={() => go(n.key)}
                  title={n.label}
                >
                  <span className="ico"><Icon name={n.icon} /></span>
                  <span className="label">{n.label}</span>
                  {n.key === 'telemetry' && digest && digest.events && digest.events.stats.errors > 0 ? (
                    <span className="pill">{Math.min(99, digest.events.stats.errors)}</span>
                  ) : null}
                </button>
              ))}
            </div>
          ))}
        </nav>
        <div className="side-foot">
          <button className="nav-item" onClick={() => setMini((v) => !v)} title={mini ? 'توسيع' : 'تصغير'}>
            <span className="ico"><Icon name={mini ? 'chevronL' : 'chevronR'} /></span>
            <span className="label">تصغير القائمة</span>
          </button>
          <div className="who">
            <span className="avatar">أ</span>
            <div className="meta">
              <b>أدمن</b>
              <span dir="ltr" className="truncate">{email || '—'}</span>
            </div>
          </div>
          <button className="nav-item" onClick={() => void logout()} title="تسجيل الخروج">
            <span className="ico"><Icon name="logout" /></span>
            <span className="label">خروج</span>
          </button>
        </div>
      </aside>

      <div className="main">
        <header className="topbar">
          <div>
            <h1>{viewDef?.icon ? <Icon name={viewDef.icon} size={18} /> : null} {viewDef?.label ?? 'نظرة عامة'}</h1>
            <div className="crumb">
              {missing > 0 ? (
                <button className="btn link sm" onClick={() => go('settings')} title="دوال ناقصة على الخادم">
                  {missing} قدرة بانتظار SQL
                </button>
              ) : (
                <span>متصل · بيانات حية</span>
              )}
            </div>
          </div>
          <button className="search-trigger" onClick={() => setPaletteOpen(true)}>
            <Icon name="search" size={15} />
            ابحث عن صفحة أو مستخدم…
            <span className="spacer" />
            <span className="kbd">Ctrl K</span>
          </button>
          <span className={`live-dot ${digestErr ? 'off' : ''}`} title={digestErr || 'متصل'} />
          <button className="btn ghost sm" onClick={() => { void reloadDigest(); toast.push('تم تحديث البيانات', 'ok'); }} title="تحديث الكل">
            <Icon name="refresh" size={14} /> تحديث
          </button>
        </header>

        <main className="content">
          {digestErr ? <ErrorBlock text={`تعذّر تحميل الملخص: ${digestErr}`} retry={() => void reloadDigest()} /> : null}
          <View route={route} go={go} digest={digest} reloadDigest={() => void reloadDigest()} />
        </main>
      </div>

      <CommandPalette open={paletteOpen} onClose={() => setPaletteOpen(false)} go={go} />
      <AiPanel digest={digest} onOpenSettings={() => go('settings')} />
    </div>
  );
}
