import { useEffect, useRef, useState } from 'react';
import type { ViewProps } from '../App';
import { Badge, Btn, Card, CardHead, Empty, Skel, useToast } from '../components/ui';
import { Icon } from '../components/Icon';
import { digestPrompt, localAnswer, type Digest, type Finding } from '../lib/insights';
import { askAi, type ChatTurn } from '../lib/ai';
import { getAiKey, getSettings } from '../lib/settings';

const QUICK = [
  'مين أكبر تسريب في المسار؟',
  'إيه أكتر خطأ بيضايق المستخدمين؟',
  'إيه وضع تغطية المقدمين دلوقتي؟',
  'لخّصلي آخر 7 أيام في 5 نقاط',
  'إيه اللي لازم أعمله النهارده؟',
];

export function AiView({ digest, go }: ViewProps) {
  const toast = useToast();
  const [turns, setTurns] = useState<ChatTurn[]>([]);
  const [streaming, setStreaming] = useState('');
  const [busy, setBusy] = useState(false);
  const [hasKey, setHasKey] = useState<boolean | null>(null);
  const [source, setSource] = useState<'llm' | 'local' | null>(null);
  const [aiError, setAiError] = useState('');
  const endRef = useRef<HTMLDivElement>(null);

  useEffect(() => { void getAiKey().then((k) => setHasKey(Boolean(k))); }, []);
  useEffect(() => { endRef.current?.scrollIntoView({ behavior: 'smooth' }); }, [turns, streaming]);

  const ask = async (q: string) => {
    const question = q.trim();
    if (!question || !digest || busy) return;
    setBusy(true);
    setStreaming('');
    setAiError('');
    const hist = [...turns, { role: 'user', text: question } as ChatTurn];
    setTurns(hist);
    let acc = '';
    const res = await askAi(question, digest, hist.slice(0, -1), (chunk) => {
      acc += chunk;
      setStreaming(acc);
    });
    setSource(res.source);
    setAiError(res.error ?? '');
    setTurns([...hist, { role: 'assistant', text: res.text }]);
    setStreaming('');
    setBusy(false);
  };

  if (!digest) return <Card><Skel h={200} /></Card>;

  return (
    <div className="grid cols-2" style={{ gap: 12, alignItems: 'start' }}>
      <div style={{ display: 'flex', flexDirection: 'column', gap: 12 }}>
        <Card>
          <CardHead
            icon="spark"
            title="قراءة محور"
            hint={source === 'llm' ? 'مدعوم بموديل' : 'محرك محلي'}
            right={<Badge tone={hasKey ? 'ok' : 'warn'}>{hasKey ? 'الموديل متاح' : 'بدون مفتاح — محرك محلي'}</Badge>}
          />
          <div className="list">
            {digest.findings.slice(0, 7).map((f: Finding) => (
              <div key={f.title} className="row-item" style={{ alignItems: 'flex-start' }}>
                <Badge tone={f.tone === 'bad' ? 'danger' : f.tone === 'warn' ? 'warn' : f.tone === 'ok' ? 'ok' : 'info'}>
                  {f.tone === 'bad' ? 'خطر' : f.tone === 'warn' ? 'انتبه' : f.tone === 'ok' ? 'جيد' : 'معلومة'}
                </Badge>
                <span className="grow">
                  <span className="t">{f.title}</span>
                  <span className="s" style={{ display: 'block' }}>{f.detail}</span>
                </span>
              </div>
            ))}
          </div>
          <div className="hstack" style={{ marginTop: 10 }}>
            <Btn size="sm" variant="ghost" icon="copy" onClick={() => {
              void navigator.clipboard.writeText(digestPrompt(digest)).then(() => toast.push('نُسخت اللقطة — الصقها في أي مساعد خارجي', 'ok'));
            }}>نسخ اللقطة</Btn>
            <Btn size="sm" variant="link" onClick={() => go('settings')}>إعداد المفتاح</Btn>
          </div>
        </Card>

        <Card>
          <CardHead icon="command" title="أسئلة سريعة" />
          <div className="chips-row">
            {QUICK.map((q) => <button key={q} className="chip" onClick={() => void ask(q)} disabled={busy}>{q}</button>)}
          </div>
        </Card>

        <Card>
          <CardHead icon="pulse" title="ملخص اللقطة" hint="ما يراه الموديل" />
          <pre className="codeblock small" style={{ whiteSpace: 'pre-wrap' }} dir="rtl">{digestPrompt(digest)}</pre>
        </Card>
      </div>

      <Card style={{ display: 'flex', flexDirection: 'column', minHeight: 520 }}>
        <CardHead icon="message" title="اسأل عن بياناتك" hint={source === 'llm' ? getSettings().aiModel : 'محرك محلي'} />
        {aiError ? (
          <div className="banner danger" style={{ marginBottom: 10 }}>
            <Icon name="alert" size={16} />
            <span className="grow">
              <b>الموديل لم يستجب:</b> {aiError}
              <span className="tiny" style={{ display: 'block', marginTop: 2 }}>الإجابة الظاهرة من المحرك المحلي — أرقامها صحيحة، لكنها بلا تحليل الموديل.</span>
            </span>
            <Btn size="sm" variant="ghost" icon="sliders" onClick={() => go('settings')}>الإعدادات</Btn>
            <Btn size="sm" variant="link" onClick={() => setAiError('')}>إخفاء</Btn>
          </div>
        ) : null}
        <div className="chat">
          {turns.length === 0 && !streaming ? (
            <Empty icon="spark" title="ابدأ بسؤال" hint="مثال: «إيه أكبر تسريب في المسار؟» — كل إجابة مبنية على أرقام اللقطة فقط." />
          ) : turns.map((t, i) => (
            <div key={i} className={`bubble ${t.role}`}>{t.text}</div>
          ))}
          {streaming ? <div className="bubble assistant typing">{streaming}<span className="caret" /></div> : null}
          {busy && !streaming ? <div className="bubble assistant"><span className="spinner" /></div> : null}
          <div ref={endRef} />
        </div>
        <ChatInput onSend={(v) => void ask(v)} busy={busy} fallback={(q) => localAnswer(q, digest)} />
      </Card>
    </div>
  );
}

function ChatInput({ onSend, busy, fallback }: { onSend: (v: string) => void; busy: boolean; fallback: (q: string) => string }) {
  const [v, setV] = useState('');
  const [showLocal, setShowLocal] = useState(false);
  const submit = () => {
    if (!v.trim() || busy) return;
    onSend(v);
    setV('');
    setShowLocal(false);
  };
  return (
    <div style={{ marginTop: 10 }}>
      <div className="hstack">
        <input
          className="input grow"
          value={v}
          onChange={(e) => { setV(e.target.value); setShowLocal(false); }}
          onKeyDown={(e) => { if (e.key === 'Enter' && !e.shiftKey) { e.preventDefault(); submit(); } }}
          placeholder="اكتب سؤالك… (Enter للإرسال)"
          disabled={busy}
        />
        <Btn icon="send" busy={busy} onClick={submit} disabled={!v.trim()}>إرسال</Btn>
      </div>
      {v.trim().length > 3 ? (
        <button className="btn link sm" style={{ marginTop: 6 }} onClick={() => setShowLocal((s) => !s)}>
          {showLocal ? 'إخفاء' : 'معاينة الإجابة المحلية'} <Icon name={showLocal ? 'chevronU' : 'chevronD'} size={12} />
        </button>
      ) : null}
      {showLocal ? <pre className="codeblock small" style={{ whiteSpace: 'pre-wrap', marginTop: 6 }} dir="rtl">{fallback(v)}</pre> : null}
    </div>
  );
}
