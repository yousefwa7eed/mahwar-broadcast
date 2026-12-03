import { getAiKey, getSettings, setSettings } from './settings';
import { digestPrompt, localAnswer, type Digest } from './insights';

export type ChatTurn = { role: 'user' | 'assistant'; text: string };
export type AiResult = { text: string; source: 'llm' | 'local'; error?: string };

const SYSTEM = `أنت "مساعد محور": محلل عمليات لتطبيق مساعدة على الطريق مصري (عربي أولًا).
جمهورك: مالك المنتج. أسلوبه: مصري عملي، يكره الحشو.
قواعدك:
- حجم الرد على قد السؤال: التحية أو الكلام العابر ("أهلا"، "شكرًا") ترد عليه بسطر واحد ودود بدون أي تحليل أو نقاط.
- التحليل الكامل (خلاصة + نقاط + خطوة) يتفعّل فقط لما السؤال يستدعي بيانات. جاوب على السؤال نفسه الأول، ومتضفش تحليل مش مطلوب.
- استند فقط إلى الأرقام في اللقطة المرفقة. لو الرقم غير موجود قل "البيانات دي مش في اللقطة".
- ابدأ بالخلاصة في سطر واحد، بعدها 2–5 نقاط قصيرة.
- كل رقم لازم يتحول إلى معنى تشغيلي (ماذا يعني للمستخدم/الطلب/الورشة).
- اقترح خطوة واحدة قابلة للتنفيذ الآن، واذكر المخاطرة إن وجدت.
- لا تخترع أرقامًا ولا تذكر هواتف أو أسماء مستخدمين.
- الرد بالعربية الفصحى المبسطة مع لمسة مصرية.`;

/* ── المزوّدون: كلهم OpenAI-compatible ما عدا Anthropic (لها مسار Messages) ── */
export type AiStyle = 'openai' | 'anthropic';

/** مزوّدون جاهزون — الرابط والموديل الافتراضي، والباقي يُجلب تلقائيًا. */
export const AI_PRESETS: { name: string; base: string; model: string }[] = [
  { name: 'OpenAI', base: 'https://api.openai.com/v1', model: 'gpt-4o-mini' },
  // أسماء موديلات جوجل بتتقاعد بسرعة — الرسالة الرسمية الحالية بتوجّه إلى 3.8-flash.
  { name: 'Google Gemini (متوافق OpenAI)', base: 'https://generativelanguage.googleapis.com/v1beta/openai', model: 'gemini-3.8-flash' },
  { name: 'OpenRouter', base: 'https://openrouter.ai/api/v1', model: 'google/gemini-2.0-flash-001' },
  { name: 'Groq', base: 'https://api.groq.com/openai/v1', model: 'llama-3.3-70b-versatile' },
  { name: 'DeepSeek', base: 'https://api.deepseek.com/v1', model: 'deepseek-chat' },
  { name: 'xAI (Grok)', base: 'https://api.x.ai/v1', model: 'grok-2-latest' },
  { name: 'Mistral', base: 'https://api.mistral.ai/v1', model: 'mistral-large-latest' },
  { name: 'Together AI', base: 'https://api.together.xyz/v1', model: 'meta-llama/Llama-3.3-70B-Instruct-Turbo' },
  { name: 'Anthropic', base: 'https://api.anthropic.com/v1', model: 'claude-sonnet-4-5' },
  { name: 'Ollama (محلي)', base: 'http://localhost:11434/v1', model: 'llama3.1' },
];

export function normalizeBaseUrl(raw: string): string {
  let u = (raw || '').trim().replace(/\/+$/, '');
  if (!u) return '';
  u = u.replace(/\/chat\/completions$/i, '').replace(/\/messages$/i, '');
  if (!/^https?:\/\//i.test(u)) u = 'https://' + u;
  try {
    const url = new URL(u);
    if (url.pathname === '' || url.pathname === '/') u += '/v1';
  } catch {
    /* اتركه كما هو — سيرفضه المزوّد برسالة واضحة */
  }
  return u;
}

export function aiStyle(baseUrl: string): AiStyle {
  return /anthropic\.com/i.test(baseUrl) ? 'anthropic' : 'openai';
}

export function aiHostLabel(baseUrl: string): string {
  try { return new URL(baseUrl).host; } catch { return baseUrl || '—'; }
}

/** سبب الفشل كما قاله المزوّد نفسه — لا نلفّه ولا نخفيه. */
export async function readAiError(res: Response): Promise<string> {
  let body = '';
  try { body = (await res.text()).slice(0, 400); } catch { /* ignore */ }
  try {
    const j = JSON.parse(body) as { error?: { message?: string } | string; message?: string };
    const msg = typeof j.error === 'string' ? j.error : j.error?.message ?? j.message;
    if (msg) return `HTTP ${res.status} — ${msg}`;
  } catch { /* not json */ }
  return body ? `HTTP ${res.status} — ${body}` : `HTTP ${res.status}`;
}

async function postJson(url: string, headers: Record<string, string>, body: unknown, timeoutMs = 60000): Promise<Response> {
  const ctrl = new AbortController();
  const timer = window.setTimeout(() => ctrl.abort(), timeoutMs);
  try {
    return await fetch(url, { method: 'POST', headers, body: JSON.stringify(body), signal: ctrl.signal });
  } catch (e) {
    if ((e as Error).name === 'AbortError') throw new Error('انتهت المهلة بدون رد من المزوّد (60 ثانية)');
    throw new Error(`تعذّر الاتصال بالمزوّد: ${(e as Error).message}`);
  } finally {
    window.clearTimeout(timer);
  }
}

/** قائمة موديلات المزوّد — تُستخدم لاختيار موديل بدل كتابته. */
export async function listModels(baseUrl: string, key: string): Promise<string[]> {
  const base = normalizeBaseUrl(baseUrl);
  const style = aiStyle(base);
  const headers: Record<string, string> = style === 'anthropic'
    ? { 'x-api-key': key, 'anthropic-version': '2023-06-01' }
    : { Authorization: `Bearer ${key}` };
  const ctrl = new AbortController();
  const timer = window.setTimeout(() => ctrl.abort(), 20000);
  try {
    const res = await fetch(`${base}/models`, { headers, signal: ctrl.signal });
    if (!res.ok) throw new Error(await readAiError(res));
    const j = (await res.json()) as { data?: { id?: string }[]; models?: { id?: string; name?: string }[] };
    const ids = (j.data ?? j.models ?? []).map((m) => m.id ?? (m as { name?: string }).name ?? '').filter(Boolean);
    return [...new Set(ids)].sort();
  } catch (e) {
    if ((e as Error).name === 'AbortError') throw new Error('انتهت المهلة بدون رد (20 ثانية)');
    throw e;
  } finally {
    window.clearTimeout(timer);
  }
}

/* ── اختيار الموديل تلقائيًا حسب ما يعرضه المزوّد ── */

/** موديلات ليست للدردشة (تضمين/صور/صوت/ترجمة…) — تُستبعد من الاختيار التلقائي. */
const NON_CHAT = /embed|tts|whisper|moderation|rerank|imagen|veo|dall-?e|stable-diffusion|sora|guard|aqa|realtime|-audio|text-to-speech|image/i;

/** الترتيب عند غياب أي تفضيل: سريع ورخيص ومناسب لمحادثة قصيرة أولًا. */
const CHAT_PREFERENCE: RegExp[] = [/flash-lite/, /flash/, /mini/, /haiku/, /versatile/, /70b/, /instant/, /turbo/, /chat/, /instruct/, /32b/, /pro/, /large/];

/** جوجل تضيف بادئة models/ وبعض المزوّدين يختلفون في الحالة فقط. */
const normId = (s: string) => s.trim().toLowerCase().replace(/^models\//, '');

/** ضغط مؤقت عند المزوّد (429/503) — بيستاهل إعادة محاولة مش رد محلي. */
const BUSY_RE = /(429|503|high demand|unavailable|overloaded|temporarily|try again later)/i;

/**
 * يختار أفضل موديل دردشة من قائمة المزوّد: يحتفظ بالاسم المحفوظ لو لسه موجود،
 * وإلا يجيب أقرب عائلة، وإلا يختار الأسرع والأرخص المتاح.
 * `avoid` يستبعد موديلًا ثبت أنه مرفوض (ممكن يفضل ظاهرًا في القائمة بعد سحبه).
 */
export function pickModel(ids: string[], preferred: string, avoid?: string): string {
  if (!ids.length) return '';
  const chat = ids.filter((id) => !NON_CHAT.test(id));
  const base = chat.length ? chat : ids;
  const pool = avoid ? base.filter((id) => normId(id) !== normId(avoid)) : base;
  const usable = pool.length ? pool : base;
  // لو الاسم المحفوظ موجود (حتى ببادئة models/) نسيب الصيغة المحفوظة زي ما هي.
  if (!avoid && usable.some((id) => normId(id) === normId(preferred))) return preferred.trim();

  const tokens = normId(preferred).split(/[-/._:]/).filter(Boolean);
  let best = '';
  let bestScore = 0;
  for (const id of usable) {
    const n = normId(id);
    let score = 0;
    for (const t of tokens) if (n.includes(t)) score += t.length;
    if (score > bestScore) { bestScore = score; best = id; }
  }
  if (bestScore >= 4) return best;

  for (const re of CHAT_PREFERENCE) {
    const hit = usable.find((id) => re.test(normId(id)));
    if (hit) return hit;
  }
  return [...usable].sort()[0];
}

/**
 * Streams an answer from any OpenAI-compatible endpoint (or Anthropic's
 * Messages API). Falls back to the local rule engine on failure — but the
 * reason is returned in `error` so the screen can show it instead of dying
 * quietly.
 */
export async function askAi(
  question: string,
  digest: Digest,
  history: ChatTurn[],
  onDelta: (chunk: string) => void,
): Promise<AiResult> {
  const key = (await getAiKey()).trim();
  if (!key) {
    const text = localAnswer(question, digest);
    onDelta(text);
    return { text, source: 'local', error: 'لا يوجد مفتاح محفوظ — افتح الإعدادات وأضف مفتاح المزوّد.' };
  }
  const s = getSettings();
  const base = normalizeBaseUrl(s.aiBaseUrl);
  const style = aiStyle(base);
  const model = s.aiModel.trim();
  if (!model) {
    const text = localAnswer(question, digest);
    onDelta(text);
    return { text, source: 'local', error: 'لا يوجد اسم موديل محفوظ — اكتبه أو اجلبه من قائمة الموديلات.' };
  }

  const run = (m: string) => style === 'anthropic'
    ? anthropicStream({ base, key, model: m, temperature: s.aiTemperature, question, digest, history, onDelta })
    : openaiStream({ base, key, model: m, temperature: s.aiTemperature, question, digest, history, onDelta });

  let reason = '';
  try {
    return await run(model);
  } catch (e) {
    reason = (e as Error).message || 'خطأ غير معروف';
    // المزوّد رفض اسم الموديل نفسه (مسحوب/غير متاح لمستخدم جديد/غير معروف)؟
    // نجيب قائمته، أو نستخدم الموديل اللي المزوّد نفسه اقترحه في الرسالة، ونجرب مرة واحدة.
    if (/model/i.test(reason) && /(not found|not_found|no longer available|deprecated|does not exist|invalid|unknown|not supported|404)/i.test(reason)) {
      try {
        const suggested = reason.match(/use\s+(?:the\s+)?models?\/([A-Za-z0-9][\w.-]*)/i)?.[1];
        const alt = suggested ?? pickModel(await listModels(base, key), model, model);
        if (alt && normId(alt) !== normId(model)) {
          setSettings({ aiModel: alt });
          return await run(alt);
        }
      } catch { /* نجرب المحلي بالسبب الأصلي */ }
    } else if (BUSY_RE.test(reason)) {
      // 429/503 «ضغط مؤقت» — نعيد المحاولة بنفس الموديل بفواصل قصيرة.
      for (const wait of [1200, 2800]) {
        await new Promise((r) => window.setTimeout(r, wait));
        try {
          return await run(model);
        } catch (e2) {
          reason = (e2 as Error).message || reason;
          if (!BUSY_RE.test(reason)) break;
        }
      }
      // لسه مشغول؟ جرّب موديلًا شقيقًا من قائمة المزوّد (بدون حفظه — الضغط مؤقت).
      if (BUSY_RE.test(reason)) {
        try {
          const alt = pickModel(await listModels(base, key), model, model);
          if (alt && normId(alt) !== normId(model)) return await run(alt);
        } catch { /* المحلي بالسبب */ }
      }
    }
  }
  const text = localAnswer(question, digest);
  onDelta(text);
  const shown = BUSY_RE.test(reason) ? 'المزوّد مشغول حاليًا (503/429) — جرب السؤال تاني بعد لحظات' : reason;
  return { text, source: 'local', error: shown || 'خطأ غير معروف' };
}

type CallArgs = {
  base: string;
  key: string;
  model: string;
  temperature: number;
  question: string;
  digest: Digest;
  history: ChatTurn[];
  onDelta: (chunk: string) => void;
};

async function openaiStream(a: CallArgs): Promise<AiResult> {
  const res = await postJson(
    `${a.base}/chat/completions`,
    { 'Content-Type': 'application/json', Authorization: `Bearer ${a.key}` },
    {
      model: a.model,
      temperature: a.temperature,
      stream: true,
      messages: [
        { role: 'system', content: SYSTEM },
        { role: 'system', content: 'لقطة البيانات الحية:\n' + digestPrompt(a.digest) },
        ...a.history.slice(-6).map((t) => ({ role: t.role, content: t.text })),
        { role: 'user', content: a.question },
      ],
    },
  );
  if (!res.ok) throw new Error(await readAiError(res));

  const ctype = res.headers.get('content-type') ?? '';
  let out = '';
  // بعض المزوّدين يتجاهلون stream ويرسلون JSON عاديًا.
  if (ctype.includes('application/json') || !res.body) {
    const j = (await res.json()) as { choices?: { message?: { content?: string } }[] };
    out = j.choices?.[0]?.message?.content ?? '';
    if (!out.trim()) throw new Error('رد فارغ من المزوّد');
    a.onDelta(out);
    return { text: out, source: 'llm' };
  }

  const reader = res.body.getReader();
  const decoder = new TextDecoder();
  let buffer = '';
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    buffer += decoder.decode(value, { stream: true });
    const parts = buffer.split('\n');
    buffer = parts.pop() ?? '';
    for (const line of parts) {
      const t = line.trim();
      if (!t.startsWith('data:')) continue;
      const payload = t.slice(5).trim();
      if (payload === '[DONE]') continue;
      try {
        const j = JSON.parse(payload) as { choices?: { delta?: { content?: string } }[] };
        const d = j.choices?.[0]?.delta?.content;
        if (d) { out += d; a.onDelta(d); }
      } catch { /* keep streaming */ }
    }
  }
  if (!out.trim()) throw new Error('انتهى الاتصال قبل وصول أي نص من المزوّد');
  return { text: out, source: 'llm' };
}

async function anthropicStream(a: CallArgs): Promise<AiResult> {
  const res = await postJson(
    `${a.base}/messages`,
    {
      'Content-Type': 'application/json',
      'x-api-key': a.key,
      'anthropic-version': '2023-06-01',
      'anthropic-dangerous-direct-browser-access': 'true',
    },
    {
      model: a.model,
      max_tokens: 1024,
      temperature: a.temperature,
      stream: true,
      system: `${SYSTEM}\n\nلقطة البيانات الحية:\n${digestPrompt(a.digest)}`,
      messages: [
        ...a.history.slice(-6).map((t) => ({ role: t.role, content: t.text })),
        { role: 'user', content: a.question },
      ],
    },
  );
  if (!res.ok) throw new Error(await readAiError(res));
  if (!res.body) throw new Error('لا يوجد بث من المزوّد');

  const reader = res.body.getReader();
  const decoder = new TextDecoder();
  let buffer = '';
  let out = '';
  for (;;) {
    const { done, value } = await reader.read();
    if (done) break;
    buffer += decoder.decode(value, { stream: true });
    const parts = buffer.split('\n');
    buffer = parts.pop() ?? '';
    for (const line of parts) {
      const t = line.trim();
      if (!t.startsWith('data:')) continue;
      let j: { type?: string; delta?: { type?: string; text?: string }; error?: { message?: string } };
      try { j = JSON.parse(t.slice(5).trim()); } catch { continue; }
      if (j.type === 'error' && j.error?.message) throw new Error(j.error.message);
      if (j.type === 'content_block_delta' && j.delta?.text) {
        out += j.delta.text;
        a.onDelta(j.delta.text);
      }
    }
  }
  if (!out.trim()) throw new Error('انتهى الاتصال قبل وصول أي نص من المزوّد');
  return { text: out, source: 'llm' };
}
