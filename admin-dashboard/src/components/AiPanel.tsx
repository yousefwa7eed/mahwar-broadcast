import { useEffect, useMemo, useRef, useState } from 'react';
import { Icon } from './Icon';
import { Btn, useToast } from './ui';
import { askAi, type ChatTurn } from '../lib/ai';
import { digestPrompt, type Digest } from '../lib/insights';
import { getAiKey } from '../lib/settings';

const QUICK = [
  'إيه أكتر حاجة مقلقاك دلوقتي؟',
  'فين أكبر تسريب في مسار المستخدم؟',
  'إيه أكتر خطأ متكرر ومعناه؟',
  'إيه وضع تغطية المقدمين؟',
];

export function AiPanel({ digest, onOpenSettings }: { digest: Digest | null; onOpenSettings: () => void }) {
  type Turn = ChatTurn & { note?: string };
  const [open, setOpen] = useState(false);
  const [turns, setTurns] = useState<Turn[]>([]);
  const [input, setInput] = useState('');
  const [busy, setBusy] = useState(false);
  const [hasKey, setHasKey] = useState<boolean | null>(null);
  const chatRef = useRef<HTMLDivElement>(null);
  const toast = useToast();

  useEffect(() => {
    void getAiKey().then((k) => setHasKey(Boolean(k)));
  }, [open]);

  useEffect(() => {
    chatRef.current?.scrollTo({ top: chatRef.current.scrollHeight });
  }, [turns, busy]);

  const briefing = useMemo(() => {
    if (!digest) return 'جارٍ تجهيز اللقطة…';
    const lines = digest.findings.slice(0, 4).map((f) => `• ${f.title}: ${f.detail}`);
    return ['أهلاً. دي أهم 4 حاجات في البيانات دلوقتي:', ...lines].join('\n');
  }, [digest]);

  const send = async (q: string) => {
    if (!q.trim() || !digest || busy) return;
    setInput('');
    const history = turns;
    setTurns((t) => [...t, { role: 'user', text: q }, { role: 'assistant', text: '' }]);
    setBusy(true);
    let acc = '';
    const res = await askAi(q, digest, history, (chunk) => {
      acc += chunk;
      setTurns((t) => {
        const copy = [...t];
        copy[copy.length - 1] = { role: 'assistant', text: acc };
        return copy;
      });
    });
    if (res.source === 'local') {
      const note = res.error ?? 'سبب غير معروف';
      setTurns((t) => {
        const copy = [...t];
        copy[copy.length - 1] = { ...copy[copy.length - 1], note };
        return copy;
      });
      if (hasKey) toast.push('تعذّر الوصول للموديل — اشتغل المحرك المحلي', 'err');
    }
    setBusy(false);
  };

  return (
    <>
      <button className="ai-fab" onClick={() => setOpen((v) => !v)} title="مساعد محور — تحليل البيانات الحية">
        <Icon name="spark" size={17} />
        اسأل محور
      </button>
      {open ? (
        <div className="ai-panel" role="dialog" aria-label="مساعد محور">
          <div className="head">
            <span className="dot" />
            <b>مساعد محور</b>
            <span className="badge plain">{hasKey ? 'موديل حي' : 'محرك محلي'}</span>
            <span className="spacer" />
            <Btn size="sm" variant="ghost" icon="settings" onClick={onOpenSettings} title="إعدادات المساعد" />
            <Btn size="sm" variant="ghost" icon="x" onClick={() => setOpen(false)} title="إغلاق" />
          </div>
          <div className="chat" ref={chatRef}>
            <div className="msg-ai">
              <div className="who">مساعد محور</div>
              <div className="bubble">{turns.length ? briefing : briefing}</div>
            </div>
            {turns.map((t, i) => (
              <div key={i} className={`msg-ai ${t.role === 'user' ? 'user' : ''}`}>
                <div className="who">{t.role === 'user' ? 'أنت' : 'مساعد محور'}</div>
                <div className="bubble">{t.text || (busy && i === turns.length - 1 ? '…' : '')}</div>
                {t.note ? <div className="tiny dim" style={{ marginTop: 4 }}>رد محلي — {t.note}</div> : null}
              </div>
            ))}
            {!digest ? <div className="small muted">بانتظار البيانات…</div> : null}
          </div>
          <div className="quick">
            {QUICK.map((q) => (
              <button key={q} className="chip" onClick={() => void send(q)} disabled={!digest || busy}>
                {q}
              </button>
            ))}
          </div>
          <div className="composer">
            <input
              className="input"
              placeholder="اسأل عن أي رقم أو مشكلة…"
              value={input}
              onChange={(e) => setInput(e.target.value)}
              onKeyDown={(e) => { if (e.key === 'Enter') void send(input); }}
              disabled={!digest || busy}
            />
            <Btn icon="send" busy={busy} onClick={() => void send(input)} aria-label="إرسال" />
          </div>
          <div className="h-divider" />
          <div style={{ display: 'flex', justifyContent: 'space-between', padding: '0 12px 10px' }}>
            <button className="btn link sm" onClick={() => { if (digest) void navigator.clipboard.writeText(digestPrompt(digest)); toast.push('تم نسخ اللقطة — الصقها في أي موديل خارجي', 'ok'); }}>
              نسخ اللقطة
            </button>
            {!hasKey ? (
              <button className="btn link sm" onClick={onOpenSettings}>أضف مفتاح موديل لتحليل أعمق ←</button>
            ) : null}
          </div>
        </div>
      ) : null}
    </>
  );
}
