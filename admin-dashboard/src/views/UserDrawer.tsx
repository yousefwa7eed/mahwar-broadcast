import { useCallback, useEffect, useState } from 'react';
import { Badge, Btn, Card, CardHead, ConfirmDialog, Drawer, Empty, ErrorBlock, Field, Input, LoadingBlock, Pager, Select, Skel, useToast } from '../components/ui';
import { Icon } from '../components/Icon';
import { VerifiedSeal } from '../components/VerifiedSeal';
import { rpc, rpcErrorText, rpcOptional } from '../lib/rpc';
import { ensureAll } from '../lib/capabilities';
import { fmtAgo, fmtDateTime, fmtDuration, fmtMoney, fmtNum } from '../lib/format';
import { ROLE_LABEL, screenLabel } from '../lib/constants';
import { CATEGORY as REPORT_CATEGORY } from './ReportsView';

type Tab = 'overview' | 'activity' | 'ratings' | 'problems' | 'actions';

export function UserDrawer({ userId, onClose, onChanged, go }: { userId: string | null; onClose: () => void; onChanged: () => void; go: (p: string) => void }) {
  const toast = useToast();
  const [tab, setTab] = useState<Tab>('overview');
  const [detail, setDetail] = useState<any>(null);
  const [risk, setRisk] = useState<any>(null);
  const [activity, setActivity] = useState<any>(null);
  const [warnings, setWarnings] = useState<any[] | null>(null);
  const [reports, setReports] = useState<any[] | null>(null);
  const [err, setErr] = useState('');
  const [caps, setCaps] = useState<Record<string, boolean>>({});
  const [delWarn, setDelWarn] = useState<any | null>(null);
  const [delNote, setDelNote] = useState('');
  const [issueOpen, setIssueOpen] = useState(false);
  const [issueCategory, setIssueCategory] = useState('other');
  const [issueText, setIssueText] = useState('');

  const load = useCallback(async (reset = false) => {
    if (!userId) return;
    if (reset) {
      setTab('overview');
      setDetail(null); setRisk(null); setActivity(null); setWarnings(null); setReports(null); setErr('');
    }
    const [d, r, a, w, rp] = await Promise.all([
      rpcOptional<any>('admin_get_user', { p_user_id: userId }),
      rpcOptional<any>('admin_user_risk_profile', { p_user_id: userId }),
      rpcOptional<any>('admin_user_activity', { p_user_id: userId }),
      rpcOptional<any>('admin_list_user_warnings', { p_user_id: userId }),
      rpcOptional<any>('admin_list_reports', { p_status: null, p_page: 1, p_page_size: 20, p_user_id: userId }),
    ]);
    if (!d) setErr('تعذّر تحميل ملف المستخدم');
    setDetail(d); setRisk(r); setActivity(a);
    setWarnings(Array.isArray(w) ? w : Array.isArray(w?.warnings) ? w.warnings : []);
    setReports(Array.isArray(rp) ? rp : []);
  }, [userId]);

  useEffect(() => { void load(true); }, [load]);

  useEffect(() => {
    if ((tab === 'actions' || tab === 'problems') && userId) {
      void ensureAll([
        'admin_force_logout', 'admin_set_role', 'admin_add_user_note',
        'admin_delete_warning', 'admin_issue_warning',
      ]).then(setCaps);
    }
  }, [tab, userId]);

  if (!userId) return <Drawer open={false} onClose={onClose} head={null} body={null} />;

  const p = detail?.profile;
  const auth = detail?.auth;
  const banned = risk?.is_banned ?? Boolean(auth?.banned_until && new Date(auth.banned_until) > new Date());
  // Same rule as the app's blue seal: providers become موثّق 2 days after signup.
  const providerSince = detail?.provider?.created_at as string | null | undefined;
  const badgeAt = providerSince ? new Date(new Date(providerSince).getTime() + 2 * 86_400_000) : null;
  const verified = Boolean(badgeAt && Date.now() >= badgeAt.getTime());
  const name = p?.full_name ?? 'بدون اسم';

  return (
    <Drawer
      open
      onClose={onClose}
      head={
        <>
          <h2>
            {name}
            {verified ? <VerifiedSeal size={19} /> : null}
            <Badge tone={p?.role === 'provider' ? 'teal' : 'info'}>{ROLE_LABEL[p?.role] ?? '—'}</Badge>
            {banned ? <Badge tone="danger">محظور</Badge> : null}
          </h2>
          <div className="sub">
            <span dir="ltr">{p?.phone_number ?? '—'}</span>
            {p?.email ? <span dir="ltr">{p.email}</span> : null}
            <span className="mono dim">#{userId.slice(0, 8)}</span>
            {p?.created_at ? <span>انضم {fmtAgo(p.created_at)}</span> : null}
          </div>
        </>
      }
      tabs={
        <>
          <button className={tab === 'overview' ? 'on' : ''} onClick={() => setTab('overview')}>نظرة</button>
          <button className={tab === 'activity' ? 'on' : ''} onClick={() => setTab('activity')}>النشاط</button>
          {detail?.provider ? (
            <button className={tab === 'ratings' ? 'on' : ''} onClick={() => setTab('ratings')}>التقييمات</button>
          ) : null}
          <button className={tab === 'problems' ? 'on' : ''} onClick={() => setTab('problems')}>المشاكل ({risk?.warnings_count ?? warnings?.length ?? 0})</button>
          <button className={tab === 'actions' ? 'on' : ''} onClick={() => setTab('actions')}>إجراءات</button>
        </>
      }
      body={
        <>
          {err ? <div className="banner danger">{err}</div> : null}
          {!detail ? <LoadingBlock rows={6} /> : null}

          {detail && tab === 'overview' ? (
            <>
              <div className="grid k2" style={{ gap: 10 }}>
                <Card>
                  <CardHead icon="clipboard" title="الطلبات" />
                  <div className="kv">
                    <dt>كمالك</dt><dd>{fmtNum(risk?.orders_as_owner)}</dd>
                    <dt>كمقدم</dt><dd>{fmtNum(risk?.orders_as_provider)}</dd>
                    <dt>مكتملة</dt><dd>{fmtNum(risk?.orders_completed)}</dd>
                    <dt>ملغاة</dt><dd>{fmtNum(risk?.orders_cancelled)}</dd>
                    <dt>رفض من المالك</dt><dd>{fmtNum(risk?.rejected_by_owner)}</dd>
                  </div>
                </Card>
                <Card>
                  <CardHead icon="flag" title="السمعة والخطورة" />
                  <div className="kv">
                    <dt>بلاغات مقدّمة</dt><dd>{fmtNum(risk?.reports_filed)}</dd>
                    <dt>بلاغات ضده</dt><dd>{fmtNum(risk?.reports_against)}</dd>
                    <dt>بلاغات مؤكدة</dt><dd>{fmtNum(risk?.reports_confirmed)}</dd>
                    <dt>تحذيرات</dt><dd>{fmtNum(risk?.warnings_count)}</dd>
                    <dt>تقييم المقدم</dt><dd>{risk?.ratings_count ? `${risk.ratings_avg} ★ (${risk.ratings_count})` : '—'}</dd>
                  </div>
                </Card>
              </div>

              <Card>
                <CardHead icon="shield" title="بيانات الحساب" />
                <div className="kv">
                  <dt>الدور</dt><dd>{ROLE_LABEL[p?.role] ?? p?.role ?? '—'}</dd>
                  <dt>اللغة</dt><dd>{p?.language === 'en' ? 'إنجليزي' : 'عربي'}</dd>
                  <dt>هاتف موثّق</dt><dd>{p?.phone_verified_at ? fmtDateTime(p.phone_verified_at) : 'لا'}</dd>
                  <dt>الرقم القومي</dt><dd>{p?.national_id ? <span className="mono" dir="ltr">{String(p.national_id)}</span> : 'غير مسجّل'}</dd>
                  {detail.provider ? (
                    <>
                      <dt>العلامة الزرقاء</dt>
                      <dd>{verified ? 'ظاهرة للمستخدمين' : badgeAt ? `تظهر في ${fmtDateTime(badgeAt.toISOString())}` : '—'}</dd>
                    </>
                  ) : null}
                  <dt>آخر دخول</dt><dd>{fmtDateTime(auth?.last_sign_in_at)}</dd>
                  <dt>حظر</dt><dd>{auth?.banned_until ? fmtDateTime(auth.banned_until) : 'سليم'}</dd>
                  <dt>المعرّف</dt><dd className="mono" dir="ltr">{userId}</dd>
                </div>
              </Card>
            </>
          ) : null}

          {detail && tab === 'activity' ? (
            <>
              {!activity ? <Skel h={90} /> : (
                <>
                  <div className="grid k4" style={{ gap: 10 }}>
                    {[
                      { l: 'زيارات الشاشات', v: fmtNum(activity.engagement?.views) },
                      { l: 'دقائق الاستخدام', v: fmtNum(activity.engagement?.minutes) },
                      { l: 'أيام نشاط', v: fmtNum(activity.engagement?.active_days) },
                      { l: 'آخر ظهور', v: fmtAgo(activity.engagement?.last_seen) },
                    ].map((x) => (
                      <Card key={x.l} style={{ padding: 12 }}>
                        <div className="small muted">{x.l}</div>
                        <div style={{ fontSize: 18, fontWeight: 700 }}>{x.v}</div>
                      </Card>
                    ))}
                  </div>
                  <Card>
                    <CardHead icon="route" title="أكثر الشاشات" />
                    {activity.engagement?.top_screens?.length ? (
                      <div className="list">
                        {activity.engagement.top_screens.map((s: any) => (
                          <div key={s.screen} className="row-item">
                            <span className="grow">{screenLabel(s.screen)}</span>
                            <span className="small muted">{fmtNum(s.views)} زيارة · {fmtNum(s.minutes)} د</span>
                          </div>
                        ))}
                      </div>
                    ) : <Empty title="لا زيارات مسجّلة" hint="التطبيق يرسل زيارات الشاشات تلقائيًا عند الاستخدام." />}
                  </Card>
                  {activity.orders_as_owner ? (
                    <Card>
                      <CardHead icon="car" title="تفصيل طلباته كمالك" />
                      <div className="kv">
                        {Object.entries(activity.orders_as_owner).map(([k, v]) => (
                          <><dt key={k + 'd'}>{k}</dt><dd key={k + 'v'}>{fmtNum(v)}</dd></>
                        ))}
                      </div>
                    </Card>
                  ) : null}
                </>
              )}
            </>
          ) : null}

          {detail && tab === 'ratings' && detail.provider ? (
            <ProviderRatings providerId={userId} go={go} />
          ) : null}

          {detail && tab === 'problems' ? (
            <>
              <Card>
                <CardHead icon="flag" title="بلاغات هذا المستخدم" />
                {reports === null ? <LoadingBlock rows={3} /> : reports.length === 0 ? (
                  <Empty icon="check" title="لا بلاغات" hint="لم يقدّم بلاغًا ولم يُبلَّغ ضده." />
                ) : (
                  <div className="list">
                    {reports.map((r: any, i: number) => (
                      <div key={r.id ?? i} className="row-item">
                        <Badge tone={r.status === 'open' ? 'warn' : r.status === 'confirmed' ? 'danger' : 'plain'}>
                          {r.status === 'open' ? 'مفتوح' : r.status === 'confirmed' ? 'مؤكد' : 'مرفوض'}
                        </Badge>
                        <span className="grow">
                          <span className="t">
                            {REPORT_CATEGORY[r.category] ?? r.category}
                            {r.accused_id === userId ? ' · ضده' : r.reporter_id === userId ? ' · قدّمه' : ''}
                          </span>
                          <span className="s"> · {fmtDateTime(r.created_at)}</span>
                        </span>
                        {r.order_id ? (
                          <Btn size="sm" variant="link" icon="external" onClick={() => { onClose(); go(`orders?o=${r.order_id}`); }}>الطلب</Btn>
                        ) : null}
                      </div>
                    ))}
                  </div>
                )}
              </Card>
              <Card>
                <CardHead icon="alert" title="تحذيرات مسجّلة" />
                {warnings === null ? <LoadingBlock rows={3} /> : warnings.length === 0 ? (
                  <Empty icon="check" title="لا تحذيرات" hint="سجل نظيف." />
                ) : (
                  <div className="list">
                    {warnings.map((w: any, i: number) => (
                      <div key={w.id ?? i} className="row-item">
                        <Badge tone="warn">{REPORT_CATEGORY[w.category] ?? w.category ?? 'تحذير'}</Badge>
                        <span className="grow">
                          <span className="t">{w.message ?? w.note ?? '—'}</span>
                          <span className="s"> · {fmtDateTime(w.created_at)}</span>
                        </span>
                        {caps.admin_delete_warning ? (
                          <Btn size="sm" variant="ghost" icon="x" onClick={() => { setDelWarn(w); setDelNote(''); }}>حذف</Btn>
                        ) : null}
                      </div>
                    ))}
                  </div>
                )}
              </Card>
              <div className="hstack">
                {caps.admin_issue_warning ? (
                  <Btn variant="soft-danger" size="sm" icon="alert" onClick={() => { setIssueOpen(true); setIssueCategory('other'); setIssueText(''); }}>
                    توجيه تحذير
                  </Btn>
                ) : null}
                <Btn variant="ghost" size="sm" icon="flag" onClick={() => { onClose(); go(`reports?u=${userId}`); }}>فتح البلاغات</Btn>
                <Btn variant="ghost" size="sm" icon="shield" onClick={() => { onClose(); go('moderation'); }}>الرقابة</Btn>
              </div>
            </>
          ) : null}

          {detail && tab === 'actions' ? (
            <ActionsPanel
              userId={userId}
              isBanned={banned}
              caps={caps}
              onDone={() => { onChanged(); onClose(); }}
              toast={toast.push}
            />
          ) : null}

          <ConfirmDialog
            open={Boolean(delWarn)}
            title="حذف التحذير نهائيًا"
            text={`سيُحذف تحذير «${REPORT_CATEGORY[delWarn?.category] ?? delWarn?.category ?? '—'}» من حساب ${name} ومن قسم التحذيرات في تطبيقه، وتُحفظ نسخته كاملة في سجل تدقيق الإدارة.`}
            confirmLabel="حذف"
            danger
            onClose={() => setDelWarn(null)}
            onConfirm={async () => {
              if (!delWarn) return;
              try {
                await rpc('admin_delete_warning', { p_warning_id: delWarn.id, p_note: delNote.trim() || null });
                toast.push('حُذف التحذير وأُرشف في السجل', 'ok');
                setDelWarn(null);
                void load();
              } catch (e) { toast.push(rpcErrorText(e), 'err'); }
            }}
          >
            <Input
              value={delNote}
              onChange={(e) => setDelNote(e.target.value)}
              placeholder="سبب الحذف (اختياري — يُحفظ في السجل)"
              maxLength={500}
            />
          </ConfirmDialog>

          <ConfirmDialog
            open={issueOpen}
            title="توجيه تحذير"
            text={`يُسجَّل تحذير على ${name} ويصل كإشعار باسم محور نصّه ما تكتبه هنا. التحذير يظهر أيضًا في قسم التحذيرات داخل تطبيقه.`}
            confirmLabel="إرسال التحذير"
            danger
            onClose={() => setIssueOpen(false)}
            onConfirm={async () => {
              if (issueText.trim().length < 3) { toast.push('اكتب نص التحذير (٣ أحرف على الأقل)', 'err'); return; }
              try {
                await rpc('admin_issue_warning', { p_user_id: userId, p_category: issueCategory, p_message: issueText.trim() });
                toast.push('أُرسل التحذير إلى المستخدم', 'ok');
                setIssueOpen(false);
                void load();
              } catch (e) { toast.push(rpcErrorText(e), 'err'); }
            }}
          >
            <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
              <Select value={issueCategory} onChange={(e) => setIssueCategory(e.target.value)}>
                {Object.entries(REPORT_CATEGORY).map(([k, v]) => <option key={k} value={k}>{v}</option>)}
              </Select>
              <Input
                value={issueText}
                onChange={(e) => setIssueText(e.target.value)}
                placeholder="نص التحذير الذي سيقرأه المستخدم"
                maxLength={500}
              />
              <span className="tiny dim">النص يصل كما هو في الإشعار وداخل التطبيق — اكتب السبب بوضوح.</span>
            </div>
          </ConfirmDialog>
        </>
      }
    />
  );
}

function ActionsPanel({
  userId, isBanned, caps, onDone, toast,
}: {
  userId: string;
  isBanned: boolean;
  caps: Record<string, boolean>;
  onDone: () => void;
  toast: (t: string, k?: 'ok' | 'err' | 'info') => void;
}) {
  const [warnCat, setWarnCat] = useState('other');
  const [warnNote, setWarnNote] = useState('');
  const [banReason, setBanReason] = useState('');
  const [banDays, setBanDays] = useState('');
  const [msgTitle, setMsgTitle] = useState('');
  const [msgBody, setMsgBody] = useState('');
  const [note, setNote] = useState('');
  const [role, setRole] = useState('provider');
  const [roleReason, setRoleReason] = useState('');
  const [busy, setBusy] = useState('');
  const [confirmBan, setConfirmBan] = useState(false);

  const run = async (tag: string, fn: () => Promise<unknown>, okMsg: string) => {
    setBusy(tag);
    try {
      await fn();
      toast(okMsg, 'ok');
      onDone();
    } catch (e) {
      toast(rpcErrorText(e), 'err');
    } finally {
      setBusy('');
    }
  };

  return (
    <>
      <Card>
        <CardHead icon="message" title="رسالة مباشرة" hint="تظهر كإشعار داخل التطبيق" />
        <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
          <Field label="العنوان"><Input value={msgTitle} maxLength={100} onChange={(e) => setMsgTitle(e.target.value)} /></Field>
          <Field label="النص"><Input value={msgBody} maxLength={400} onChange={(e) => setMsgBody(e.target.value)} /></Field>
          <Btn size="sm" busy={busy === 'msg'} disabled={!msgTitle.trim() || !msgBody.trim()}
            onClick={() => void run('msg', () => rpc('admin_send_targeted_messages', { p_user_ids: [userId], p_title: msgTitle.trim(), p_body: msgBody.trim() }), 'أُرسلت الرسالة')}>
            إرسال
          </Btn>
        </div>
      </Card>

      <Card>
        <CardHead icon="alert" title="تحذير موثّق" hint="يسجّل في الملف ويُرسل إشعارًا" />
        <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
          <Field label="الفئة">
            <Select value={warnCat} onChange={(e) => setWarnCat(e.target.value)}>
              <option value="no_show">عدم حضور</option>
              <option value="price_mismatch">سعر مخالف</option>
              <option value="wrong_service">خدمة خاطئة</option>
              <option value="rude">تعامل سيئ</option>
              <option value="safety">أمان</option>
              <option value="fraud">نصب</option>
              <option value="other">أخرى</option>
            </Select>
          </Field>
          <Field label="ملاحظة (اختياري)"><Input value={warnNote} maxLength={500} onChange={(e) => setWarnNote(e.target.value)} /></Field>
          <Btn size="sm" variant="soft-ok" busy={busy === 'warn'} onClick={() => void run('warn', () => rpc('admin_warn_user', { p_user_id: userId, p_category: warnCat, p_note: warnNote || null }), 'تم تسجيل التحذير')}>
            تسجيل التحذير
          </Btn>
        </div>
      </Card>

      <Card>
        <CardHead icon="lock" title={isBanned ? 'رفع الحظر' : 'حظر الحساب'} hint="الحظر يسحب الجلسات فورًا" />
        {isBanned ? (
          <Btn size="sm" variant="soft-ok" busy={busy === 'unban'} onClick={() => void run('unban', () => rpc('admin_unban_user', { p_user_id: userId }), 'تم رفع الحظر')}>رفع الحظر الآن</Btn>
        ) : (
          <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
            <Field label="السبب (5 أحرف على الأقل)"><Input value={banReason} onChange={(e) => setBanReason(e.target.value)} /></Field>
            <Field label="المدة">
              <Select value={banDays} onChange={(e) => setBanDays(e.target.value)}>
                <option value="">دائم</option>
                <option value="7">7 أيام</option>
                <option value="30">30 يومًا</option>
                <option value="90">90 يومًا</option>
              </Select>
            </Field>
            <Btn size="sm" variant="soft-danger" disabled={banReason.trim().length < 5} onClick={() => setConfirmBan(true)}>حظر</Btn>
          </div>
        )}
      </Card>

      {caps.admin_force_logout ? (
        <Card>
          <CardHead icon="logout" title="طرد فوري من كل الأجهزة" hint="ينهي كل الجلسات الآن" />
          <Btn size="sm" variant="soft-danger" busy={busy === 'force'} onClick={() => void run('force', () => rpc('admin_force_logout', { p_user_id: userId, p_reason: 'طرد من لوحة التحكم' }), 'تم طرد الحساب من كل الأجهزة')}>
            طرد الآن
          </Btn>
        </Card>
      ) : null}

      {caps.admin_set_role ? (
        <Card>
          <CardHead icon="users" title="تغيير الدور" hint="يُطبَّق فورًا: يصله إشعار ويُوجَّه لإكمال بيانات المزوّد — بياناته الأساسية محفوظة" />
          <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
            <Select value={role} onChange={(e) => setRole(e.target.value)}>
              <option value="car_owner">صاحب سيارة</option>
              <option value="provider">مقدم خدمة</option>
            </Select>
            <Field label="السبب"><Input value={roleReason} onChange={(e) => setRoleReason(e.target.value)} /></Field>
            <Btn size="sm" variant="ghost" busy={busy === 'role'} disabled={roleReason.trim().length < 5}
              onClick={() => void run('role', () => rpc('admin_set_role', { p_user_id: userId, p_role: role, p_reason: roleReason.trim() }), 'تم تغيير الدور')}>
              تغيير الدور
            </Btn>
          </div>
        </Card>
      ) : null}

      {caps.admin_add_user_note ? (
        <Card>
          <CardHead icon="clipboard" title="ملاحظة داخلية" hint="لا تُرسل للمستخدم — للأدمن فقط" />
          <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
            <Input value={note} onChange={(e) => setNote(e.target.value)} placeholder="ملاحظة…" />
            <Btn size="sm" variant="ghost" disabled={!note.trim()} busy={busy === 'note'}
              onClick={() => void run('note', () => rpc('admin_add_user_note', { p_user_id: userId, p_note: note.trim() }), 'تم حفظ الملاحظة')}>
              حفظ
            </Btn>
          </div>
        </Card>
      ) : null}

      <ConfirmDialog
        open={confirmBan}
        title="تأكيد الحظر"
        text={banDays ? `سيُحظر الحساب ${banDays} يومًا وتُسحب جلساته فورًا.` : 'سيُحظر الحساب دائمًا وتُسحب جلساته فورًا.'}
        confirmLabel="نفّذ الحظر"
        danger
        onClose={() => setConfirmBan(false)}
        onConfirm={async () => {
          setConfirmBan(false);
          await run('ban', () => rpc('admin_ban_user', { p_user_id: userId, p_reason: banReason.trim(), p_ban_days: banDays ? Number(banDays) : null }), 'تم الحظر');
        }}
      />
    </>
  );
}

/* ───────────────────────── تقييمات المزوّد ───────────────────────── */

type ProviderRatingRow = {
  rating_id: string;
  order_id: string;
  provider_id: string;
  owner_id: string;
  owner_name: string | null;
  rating: number;
  comment: string | null;
  review_status: string;
  service_name_ar: string | null;
  rating_created_at: string;
  total_count: number;
};

const RATING_STATUS_LABEL: Record<string, string> = {
  pending: 'بانتظار المراجعة',
  approved: 'معتمد',
  rejected: 'مرفوض',
};

/** كل تعليقات المزوّد أيا كانت حالتها + حذف أي تعليق (يُؤرشف في سجل الإدارة). */
function ProviderRatings({ providerId, go }: { providerId: string; go: (p: string) => void }) {
  const toast = useToast();
  const [rows, setRows] = useState<ProviderRatingRow[]>([]);
  const [total, setTotal] = useState(0);
  const [page, setPage] = useState(1);
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const [caps, setCaps] = useState<Record<string, boolean>>({});
  const [del, setDel] = useState<ProviderRatingRow | null>(null);
  const [note, setNote] = useState('');
  const PAGE = 20;

  useEffect(() => {
    void ensureAll(['admin_list_rating_reviews', 'admin_delete_rating']).then(setCaps);
  }, []);

  const load = useCallback(async () => {
    setBusy(true);
    try {
      const data = await rpc<ProviderRatingRow[]>('admin_list_rating_reviews', {
        p_status: 'all', p_page: page, p_page_size: PAGE, p_provider_id: providerId,
      }, { fresh: true });
      setRows(Array.isArray(data) ? data : []);
      setTotal(Number(data?.[0]?.total_count ?? 0));
      setErr('');
    } catch (e) { setErr(rpcErrorText(e)); } finally { setBusy(false); }
  }, [providerId, page]);

  useEffect(() => { void load(); }, [load]);

  const pages = Math.max(1, Math.ceil(total / PAGE));
  const canDelete = caps.admin_delete_rating === true;
  const missingSql = caps.admin_list_rating_reviews === false || caps.admin_delete_rating === false;

  const remove = async () => {
    if (!del) return;
    try {
      await rpc('admin_delete_rating', { p_rating_id: del.rating_id, p_note: note.trim() || null });
      toast.push('حُذف التقييم وأُرشف في سجل الإدارة', 'ok');
      setDel(null); setNote('');
      setPage(1);
      void load();
    } catch (e) { toast.push(rpcErrorText(e), 'err'); }
  };

  return (
    <>
      {missingSql ? (
        <div className="banner danger">
          <Icon name="alert" size={16} />
          <span className="grow">
            تبويب التقييمات وحذفها يحتاج تطبيق ملف{' '}
            <span className="mono" dir="ltr">supabase/migrations/20261201040755_admin_force_cancel_and_rating_delete.sql</span>{' '}
            (مطبّق على الحي بالفعل — لو ظهرت الرسالة فالجلسة على مشروع غير المطلوب).
          </span>
        </div>
      ) : null}
      <div className="toolbar">
        <span className="muted small">كل تعليقات المزوّد بكل الحالات — الحذف نهائي ويُحفظ نص التعليق في سجل الإدارة.</span>
        <span className="spacer" />
        <Btn size="sm" variant="ghost" icon="refresh" busy={busy} onClick={() => void load()}>تحديث</Btn>
      </div>
      {err ? <ErrorBlock text={err} retry={() => void load()} /> : null}
      {busy && !rows.length ? <Card><Skel h={120} /></Card> : !rows.length ? (
        <Card><Empty icon="star" title="لا تعليقات" hint="المزوّد لم يستلم أي تقييم بعد." /></Card>
      ) : (
        <div className="list-cards">
          {rows.map((r) => (
            <Card key={r.rating_id}>
              <div className="card-head" style={{ marginBottom: 8 }}>
                <span className="stars" aria-label={`${r.rating} من 5`}>{'★'.repeat(r.rating)}<span className="dim">{'★'.repeat(5 - r.rating)}</span></span>
                <Badge tone={r.review_status === 'pending' ? 'warn' : r.review_status === 'approved' ? 'ok' : 'danger'}>
                  {RATING_STATUS_LABEL[r.review_status] ?? r.review_status}
                </Badge>
                <span className="hint">{r.service_name_ar ?? '—'} · {fmtAgo(r.rating_created_at)}</span>
                <span className="spacer" />
                <button className="btn link sm" onClick={() => go(`users?u=${r.owner_id}`)}>{r.owner_name ?? 'العميل'}</button>
                <button className="btn link sm" onClick={() => go(`orders?o=${r.order_id}`)}>الطلب</button>
              </div>
              {r.comment ? <p className="small" style={{ margin: '2px 0 8px', whiteSpace: 'pre-wrap' }}>{r.comment}</p> : <p className="small dim" style={{ margin: '2px 0 8px' }}>بدون تعليق</p>}
              <div className="hstack small muted" style={{ flexWrap: 'wrap', gap: 12 }}>
                <span>{fmtDateTime(r.rating_created_at)}</span>
                <span className="spacer" />
                {canDelete ? (
                  <Btn size="sm" variant="soft-danger" icon="trash" onClick={() => { setNote(''); setDel(r); }}>حذف التعليق</Btn>
                ) : null}
              </div>
            </Card>
          ))}
        </div>
      )}
      {rows.length > 0 ? <Pager page={page} pages={pages} total={total} onPrev={() => setPage((p) => Math.max(1, p - 1))} onNext={() => setPage((p) => Math.min(pages, p + 1))} /> : null}

      <ConfirmDialog
        open={Boolean(del)}
        title="حذف التعليق نهائيًا"
        text={del ? `سيتحذف تقييم ${del.rating}★ وتعليقه من القاعدة ومن صفحة المزود ومن المتوسط، وتُحفظ نسخة منه في سجل الإدارة. لا يمكن التراجع.` : ''}
        confirmLabel="احذف التقييم"
        danger
        onClose={() => setDel(null)}
        onConfirm={remove}
      >
        <Input value={note} onChange={(e) => setNote(e.target.value)} placeholder="ملاحظة داخلية (اختياري)" maxLength={500} />
      </ConfirmDialog>
    </>
  );
}
