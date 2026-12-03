import { useEffect, useRef, useState } from 'react';
import type { ViewProps } from '../App';
import { Badge, Btn, Card, CardHead, Field, Input, Select, useToast } from '../components/ui';
import { Icon } from '../components/Icon';
import { supabase, projectRef } from '../lib/supabase';
import { getSettings, setSettings, getAiKey, setAiKey, hasElectron } from '../lib/settings';
import { listModels, pickModel, normalizeBaseUrl, aiStyle, aiHostLabel, AI_PRESETS } from '../lib/ai';
import { PENDING_RPCS, ensureAll } from '../lib/capabilities';
import { invalidate } from '../lib/rpc';
import { fmtAgo } from '../lib/format';

export function Settings(_: ViewProps) {
  const toast = useToast();
  const s = getSettings();
  const [secs, setSecs] = useState(String(s.refreshSeconds));
  const [base, setBase] = useState(s.aiBaseUrl);
  const [model, setModel] = useState(s.aiModel);
  const [temp, setTemp] = useState(String(s.aiTemperature));
  const [key, setKey] = useState('');
  const [keySet, setKeySet] = useState<boolean | null>(null);
  const [testing, setTesting] = useState(false);
  const [loadingModels, setLoadingModels] = useState(false);
  const [modelList, setModelList] = useState<string[]>([]);
  const [email, setEmail] = useState('');
  const [aal, setAal] = useState('');
  const [caps, setCaps] = useState<Record<string, boolean> | null>(null);
  const [probing, setProbing] = useState(false);

  useEffect(() => {
    void getAiKey().then((k) => setKeySet(Boolean(k)));
    void supabase.auth.getUser().then(({ data }) => setEmail(data.user?.email ?? ''));
    void supabase.auth.mfa.getAuthenticatorAssuranceLevel().then(({ data }) => setAal(data?.currentLevel ?? ''));
  }, []);

  // المفتاح يُحفظ بمجرد كتابته/لصقه — مش محتاج زرار حفظ.
  const keyTimer = useRef<number | null>(null);
  useEffect(() => () => { if (keyTimer.current) window.clearTimeout(keyTimer.current); }, []);
  const onKeyChange = (v: string) => {
    setKey(v);
    if (keyTimer.current) window.clearTimeout(keyTimer.current);
    const t = v.trim();
    if (!t) return;
    keyTimer.current = window.setTimeout(() => {
      void setAiKey(t).then(() => setKeySet(true));
    }, 800);
  };

  const saveAi = async () => {
    const normalized = normalizeBaseUrl(base);
    setSettings({ aiBaseUrl: normalized, aiModel: model.trim(), aiTemperature: Number(temp) || 0.2 });
    setBase(normalized);
    if (key.trim()) { await setAiKey(key.trim()); setKeySet(true); setKey(''); }
    toast.push('حُفظت إعدادات الذكاء', 'ok');
  };

  /** يجلب قائمة المزوّد ويختار منها ويحفظ اختياره — بدون خطوة يدوية. */
  const models = async (k: string) => {
    setLoadingModels(true);
    try {
      const ids = await listModels(base, k);
      setModelList(ids);
      if (!ids.length) {
        toast.push('المزوّد رد بدون قائمة موديلات — اكتب الاسم يدويًا', 'info');
        return ids;
      }
      const pick = pickModel(ids, model.trim());
      setModel(pick);
      setSettings({ aiBaseUrl: normalizeBaseUrl(base), aiModel: pick });
      // القائمة رجعت بنجاح يعني المفتاح المكتوب سليم فعليًا — نحفظه بدل ما يضيع.
      let keyNote = '';
      if (key.trim()) { await setAiKey(key.trim()); setKeySet(true); setKey(''); keyNote = ' والمفتاح'; }
      toast.push(`وجدت ${ids.length} موديلًا — اخترت «${pick}» تلقائيًا وحفظت${keyNote}`, 'ok');
      return ids;
    } finally { setLoadingModels(false); }
  };

  const testAi = async () => {
    setTesting(true);
    try {
      const k = key.trim() || await getAiKey();
      if (!k) { toast.push('لا مفتاح محفوظ', 'err'); return; }
      await models(k);
    } catch (e) {
      toast.push(`فشل الاختبار: ${(e as Error).message}`, 'err');
    } finally { setTesting(false); }
  };

  const applyPreset = (name: string) => {
    const p = AI_PRESETS.find((x) => x.name === name);
    if (!p) return;
    setBase(p.base);
    if (p.model) setModel(p.model);
    setModelList([]);
  };

  const probe = async () => {
    setProbing(true);
    try { setCaps(await ensureAll(PENDING_RPCS)); invalidate(); } finally { setProbing(false); }
  };

  const settingRow = (label: string, hint: string, control: React.ReactNode) => (
    <div className="row-item">
      <span className="grow"><span className="t">{label}</span><span className="s" style={{ display: 'block' }}>{hint}</span></span>
      {control}
    </div>
  );

  return (
    <div className="grid cols-2" style={{ gap: 12, alignItems: 'start' }}>
      <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
        <Card>
          <CardHead icon="shield" title="الجلسة والأمان" />
          <div className="kv">
            <dt>البريد</dt><dd dir="ltr">{email || '—'}</dd>
            <dt>المشروع</dt><dd className="mono" dir="ltr">{projectRef}</dd>
            <dt>مستوى التحقق</dt><dd>{aal === 'aal2' ? 'متعدد العوامل (MFA)' : aal === 'aal1' ? 'كلمة مرور فقط — غير مسموح للعمليات' : '—'}</dd>
            <dt>التطبيق</dt><dd>{hasElectron ? 'نسخة سطح المكتب (Electron)' : 'متصفح'}</dd>
          </div>
          <div className="banner" style={{ marginTop: 10 }}>
            <Icon name="lock" size={15} />
            <span className="small">
              كل عمليات الإدارة ترفض من الخادم أي جلسة بدون MFA، مهما كان العميل. لو ظهرت رسالة صلاحية، أعد تسجيل الدخول برمز الـ Authenticator.
            </span>
          </div>
        </Card>

        <Card>
          <CardHead icon="sliders" title="تفضيلات العرض" />
          {settingRow('تحديث تلقائي للبيانات', 'كل كم ثانية يعيد الملخص التحميل (0 = يدوي)', (
            <Select value={secs} onChange={(e) => { setSecs(e.target.value); setSettings({ refreshSeconds: Number(e.target.value) }); }} style={{ width: 120 }}>
              <option value="0">يدوي</option>
              <option value="15">15 ث</option>
              <option value="30">30 ث</option>
              <option value="60">60 ث</option>
              <option value="120">دقيقتان</option>
            </Select>
          ))}
          {settingRow('جداول مضغوطة', 'صفوف أقل ارتفاعًا لرؤية أكثر', (
            <button className={`toggle ${s.compactTables ? 'on' : ''}`} onClick={() => setSettings({ compactTables: !s.compactTables })} aria-label="جداول مضغوطة" />
          ))}
          {settingRow('تنبيه صوتي عند خطأ جديد', 'نغمة قصيرة عند ظهور خطأ لم يكن موجودًا', (
            <button className={`toggle ${s.soundOnError ? 'on' : ''}`} onClick={() => setSettings({ soundOnError: !s.soundOnError })} aria-label="تنبيه صوتي" />
          ))}
        </Card>

        <Card>
          <CardHead icon="download" title="النسخة والبيانات" />
          <div className="hstack">
            <Btn size="sm" variant="ghost" icon="refresh" onClick={() => { invalidate(); toast.push('أُفرغ الكاش — البيانات ستُجلب من جديد', 'ok'); }}>إفراغ كاش البيانات</Btn>
            <Btn size="sm" variant="ghost" icon="trash" onClick={() => { localStorage.removeItem('mahwar.control.sent.v1'); toast.push('حُذف سجل الرسائل المحلي', 'ok'); }}>مسح سجل الرسائل</Btn>
          </div>
          <div className="h-divider" />
          <div className="hstack">
            {[
              ['سجلات الدوال', 'logs/edge-logs'],
              ['سجلات API', 'logs/api-gateway'],
              ['محرر SQL', 'sql/new'],
              ['المستشارون', 'advisors/security'],
              ['المصادقة', 'auth/users'],
            ].map(([label, path]) => (
              <Btn key={path} size="sm" variant="ghost" icon="external"
                onClick={() => window.open(`https://supabase.com/dashboard/project/${projectRef}/${path}`, '_blank')}>
                {label}
              </Btn>
            ))}
          </div>
        </Card>
      </div>

      <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
        <Card>
          <CardHead icon="spark" title="مساعد الذكاء" hint="أي مزوّد متوافق مع OpenAI" right={<Badge tone={keySet ? 'ok' : 'warn'}>{keySet ? 'مفتاح محفوظ' : 'بدون مفتاح'}</Badge>} />
          <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
            <Field label="المزوّد" hint="اختر مزوّدًا جاهزًا أو الصق أي رابط API يدويًا — الرابط الكامل ينظّف تلقائيًا">
              <Select value="" onChange={(e) => applyPreset(e.target.value)}>
                <option value="">— اختر مزوّدًا —</option>
                {AI_PRESETS.map((p) => <option key={p.name} value={p.name}>{p.name}</option>)}
              </Select>
            </Field>
            <Field label="قاعدة الرابط" hint={`النمط: ${aiStyle(normalizeBaseUrl(base)) === 'anthropic' ? 'Anthropic Messages' : 'OpenAI-compatible'} · ${aiHostLabel(normalizeBaseUrl(base))}`}>
              <Input value={base} onChange={(e) => { setBase(e.target.value); setModelList([]); }} dir="ltr" />
            </Field>
            <Field label="الموديل" hint={modelList.length ? `${modelList.length} موديلًا متاحًا — الاختيار والحفظ تلقائي` : 'اكتب الاسم أو اجلبه من المزوّد'}>
              {modelList.length ? (
                <Select value={model} onChange={(e) => setModel(e.target.value)} dir="ltr">
                  {!modelList.includes(model) && model ? <option value={model}>{model}</option> : null}
                  {modelList.map((id) => <option key={id} value={id}>{id}</option>)}
                </Select>
              ) : (
                <Input value={model} onChange={(e) => setModel(e.target.value)} dir="ltr" placeholder="gpt-4o-mini" />
              )}
            </Field>
            <Field label="الحرارة (0–1)" hint="أقل = أدق والتزامًا بالأرقام"><Input value={temp} onChange={(e) => setTemp(e.target.value)} type="number" step="0.1" min="0" max="1" dir="ltr" /></Field>
            <Field label={keySet ? 'مفتاح جديد (اختياري)' : 'المفتاح'} hint={hasElectron ? 'يُحفظ تلقائيًا بمجرد اللصق — مشفّرًا عبر نظام ويندوز' : 'يُحفظ تلقائيًا بمجرد اللصق — محليًا في المتصفح'}>
              <Input value={key} onChange={(e) => onKeyChange(e.target.value)} type="password" placeholder={keySet ? '••••••••' : 'sk-…'} dir="ltr" />
            </Field>
            <div className="hstack" style={{ flexWrap: 'wrap' }}>
              <Btn size="sm" icon="check" onClick={() => void saveAi()}>حفظ</Btn>
              <Btn size="sm" variant="ghost" icon="layers" busy={loadingModels} onClick={() => void (key.trim() ? Promise.resolve(key.trim()) : getAiKey()).then((k) => k ? models(k).catch((e) => toast.push(`تعذّر جلب الموديلات: ${(e as Error).message}`, 'err')) : toast.push('أدخل المفتاح أولًا', 'err'))}>جلب الموديلات</Btn>
              <Btn size="sm" variant="ghost" icon="zap" busy={testing} onClick={() => void testAi()}>اختبار الاتصال</Btn>
            </div>
            <span className="tiny dim">«جلب الموديلات» و«اختبار الاتصال» بيسألوا المزوّد فعليًا ويختاروا موديلًا متاحًا ويحفظوه تلقائيًا؛ لو فشل يظهر سبب المزوّد نفسه (الحالة والرسالة) لا رسالة عامة.</span>
          </div>
        </Card>

        <Card>
          <CardHead
            icon="layers"
            title="قدرات الخادم"
            hint="دوال إدارة متقدمة"
            right={<Btn size="sm" variant="ghost" icon="refresh" busy={probing} onClick={() => void probe()}>فحص</Btn>}
          />
          {!caps ? (
            <p className="small muted">اضغط «فحص» لمعرفة أي قدرات مُفعّلة على قاعدة البيانات الآن.</p>
          ) : (
            <div className="list">
              {PENDING_RPCS.map((fn) => (
                <div key={fn} className="row-item">
                  <Badge tone={caps[fn] ? 'ok' : 'warn'}>{caps[fn] ? 'متاح' : 'بانتظار SQL'}</Badge>
                  <span className="grow mono small" dir="ltr">{fn}</span>
                </div>
              ))}
            </div>
          )}
          <div className="banner warn" style={{ marginTop: 10 }}>
            <Icon name="alert" size={15} />
            <span className="small">
              القدرات الناقصة تُفعَّل بتشغيل ملف <code dir="ltr">supabase/pending/admin_control_center.sql</code> في SQL Editor — مرة واحدة، وهو معاملاتي وآمن التكرار.
            </span>
          </div>
        </Card>

        <Card>
          <CardHead icon="clock" title="عن التطبيق" />
          <div className="kv">
            <dt>الاسم</dt><dd>Mahwar Control Tower</dd>
            <dt>الوضع</dt><dd>{import.meta.env.DEV ? 'تطوير' : 'إنتاج'}</dd>
            <dt>آخر لقطة</dt><dd>{new Date().toLocaleString('ar-EG-u-nu-latn')}</dd>
            <dt>الوقت</dt><dd>{fmtAgo(new Date().toISOString())}</dd>
          </div>
        </Card>
      </div>
    </div>
  );
}
