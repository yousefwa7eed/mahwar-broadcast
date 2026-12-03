import { useEffect, useMemo, useState } from 'react';
import type { ViewProps } from '../App';
import { Badge, Btn, Card, CardHead, Empty, ErrorBlock, Input, LoadingBlock, Tabs } from '../components/ui';
import { Icon } from '../components/Icon';
import { rpc, rpcErrorText, rpcOptional } from '../lib/rpc';
import { ensureCapability } from '../lib/capabilities';
import { fmtAgo, fmtDuration, fmtNum } from '../lib/format';
import { ROLE_LABEL, ORDER_STATUS, CLIENT_EVENT_KIND, screenLabel } from '../lib/constants';
import { median, safeRate } from '../lib/analytics';

export function Journeys({ digest, go }: ViewProps) {
  const [role, setRole] = useState<'provider' | 'car_owner'>('provider');
  const [phone, setPhone] = useState('');
  const [user, setUser] = useState<{ user_id: string; full_name: string; phone_number: string; role: string } | null>(null);
  const [timeline, setTimeline] = useState<any[] | null>(null);
  const [activity, setActivity] = useState<any>(null);
  const [hasTimeline, setHasTimeline] = useState(false);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');

  useEffect(() => { void ensureCapability('admin_user_timeline').then(setHasTimeline); }, []);

  const paths = digest?.paths;
  const r = paths?.roles?.[role];

  const dwellRows = useMemo(() => {
    if (!r) return [];
    const med = median(r.screens.map((s) => s.avg_sec));
    return [...r.screens]
      .map((s) => ({ ...s, label: screenLabel(s.screen), vs: med > 0 ? s.avg_sec / med : 1 }))
      .sort((a, b) => b.avg_sec - a.avg_sec);
  }, [r]);

  const trace = async () => {
    setBusy(true); setErr(''); setUser(null); setTimeline(null); setActivity(null);
    try {
      const found = await rpc<{ user_id: string; full_name: string; phone_number: string; role: string }[]>(
        'admin_list_users', { p_page: 1, p_page_size: 5, p_search: phone.trim() }, { fresh: true },
      );
      const hit = found.find((u) => u.phone_number === phone.trim()) ?? found[0];
      if (!hit) { setErr('لا مستخدم بهذا البحث'); return; }
      setUser(hit);
      const [tl, act] = await Promise.all([
        hasTimeline ? rpcOptional<any>('admin_user_timeline', { p_user_id: hit.user_id, p_limit: 120 }) : Promise.resolve(null),
        rpcOptional<any>('admin_user_activity', { p_user_id: hit.user_id }),
      ]);
      setTimeline(Array.isArray(tl) ? tl : tl?.events ?? null);
      setActivity(act);
    } catch (e) {
      setErr(rpcErrorText(e));
    } finally {
      setBusy(false);
    }
  };

  return (
    <>
      <Card>
        <CardHead icon="search" title="تتبّع رحلة مستخدم بعينه" hint="بالهاتف أو الاسم" />
        <div className="hstack">
          <Input value={phone} onChange={(e) => setPhone(e.target.value)} placeholder="010…" dir="ltr" style={{ maxWidth: 240 }} onKeyDown={(e) => { if (e.key === 'Enter') void trace(); }} />
          <Btn size="sm" icon="route" busy={busy} disabled={phone.trim().length < 3} onClick={() => void trace()}>تتبّع</Btn>
          <span className="spacer" />
          {!hasTimeline ? <Badge tone="warn">سجل الرحلة الكامل بانتظار SQL</Badge> : <Badge tone="ok">سجل الرحلة متاح</Badge>}
        </div>
        {err ? <ErrorBlock text={err} /> : null}

        {user ? (
          <div style={{ marginTop: 12 }}>
            <div className="hstack" style={{ marginBottom: 8 }}>
              <b>{user.full_name}</b>
              <span className="small muted" dir="ltr">{user.phone_number}</span>
              <Badge tone={user.role === 'provider' ? 'teal' : 'info'}>{ROLE_LABEL[user.role] ?? user.role}</Badge>
              <span className="spacer" />
              <Btn size="sm" variant="ghost" icon="users" onClick={() => go(`users?u=${user.user_id}`)}>ملف المستخدم الكامل</Btn>
            </div>
            {busy ? <LoadingBlock rows={5} /> : timeline && timeline.length ? (
              <ol className="timeline">
                {timeline.map((e: any, i: number) => {
                  const at = e.at ?? e.created_at;
                  const status = e.detail?.status as string | undefined;
                  const label = e.kind === 'order'
                    ? (e.name === 'إنشاء طلب' ? e.name : `طلب: ${ORDER_STATUS[String(status ?? '')]?.label ?? status ?? '—'}`)
                    : e.kind === 'page' ? screenLabel(e.name ?? e.screen) : e.name;
                  return (
                    <li key={e.id ?? i}>
                      <span className={`dot ${e.severity === 'error' ? 'bad' : e.severity === 'warn' ? 'warn' : ''}`} />
                      <div>
                        <div className="t">
                          {label}
                          {e.kind && e.kind !== 'order' ? <span className="tiny dim"> · {CLIENT_EVENT_KIND[e.kind] ?? e.kind}</span> : null}
                          {e.severity === 'error' ? <Badge tone="danger">خطأ</Badge> : null}
                        </div>
                        <div className="s">
                          {fmtAgo(at)}
                          {e.duration_ms != null ? ` · ${fmtDuration(Number(e.duration_ms) / 1000)}` : ''}
                          {e.http_status ? ` · HTTP ${e.http_status}` : ''}
                        </div>
                      </div>
                    </li>
                  );
                })}
              </ol>
            ) : activity?.engagement ? (
              <div className="list">
                {activity.engagement.top_screens?.map((s: any) => (
                  <div key={s.screen} className="row-item">
                    <span className="grow">{screenLabel(s.screen)}</span>
                    <span className="small muted">{fmtNum(s.views)} زيارة · {fmtDuration(s.minutes * 60)}</span>
                  </div>
                ))}
                <div className="tiny dim">هذا ملخّص الشاشات فقط — الرحلة الزمنية الكاملة تظهر بعد تشغيل SQL التتبع.</div>
              </div>
            ) : <Empty icon="route" title="لا نشاط مسجّل" hint="هذا المستخدم لم يُرسل أحداثًا بعد." />}
          </div>
        ) : null}
      </Card>

      <Card>
        <CardHead
          icon="layers"
          title="خريطة الشاشات لكل دور"
          hint="زيارات، مكوث، وانتقالات"
          right={
            <Tabs
              value={role}
              onChange={setRole}
              options={[{ value: 'provider', label: 'مقدم خدمة' }, { value: 'car_owner', label: 'صاحب سيارة' }]}
            />
          }
        />
        {!r ? (
          <Empty icon="layers" title="تتبع الشاشات غير مسجّل بعد" hint="سيُبنى تلقائيًا بعد تشغيل SQL التتبع وبدء التطبيق بإرسال زيارات الشاشات." />
        ) : (
          <div className="grid cols-2" style={{ gap: 14 }}>
            <div>
              <b className="small">الشاشات ({fmtNum(r.users)} مستخدم)</b>
              <div className="list">
                {dwellRows.map((s) => (
                  <div key={s.screen} className="row-item">
                    <span className="grow">
                      <span className="t">{s.label}</span>
                      <span className="s"> · {fmtNum(s.visits)} زيارة · {safeRate(s.visits, r.events).toFixed(1)}%</span>
                    </span>
                    <span className={`badge ${s.vs > 2 ? 'warn' : 'plain'}`}>{s.vs > 2 ? `${s.vs.toFixed(1)}× الوسيط` : fmtDuration(s.avg_sec)}</span>
                  </div>
                ))}
              </div>
            </div>
            <div>
              <b className="small">الانتقالات</b>
              <div className="list">
                {[...r.paths].sort((a, b) => b.count - a.count).slice(0, 14).map((p) => (
                  <div key={p.from + p.to} className="row-item">
                    <span className="grow small">{screenLabel(p.from)} <Icon name="chevronL" size={11} /> <b>{screenLabel(p.to)}</b></span>
                    <span className="tiny dim">{fmtDuration(p.avg_sec)}</span>
                    <b>{fmtNum(p.count)}</b>
                  </div>
                ))}
              </div>
            </div>
          </div>
        )}
      </Card>
    </>
  );
}
