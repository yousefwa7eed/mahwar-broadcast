import { createClient } from "jsr:@supabase/supabase-js@2";

/**
 * weekly-activity-report — تقرير عمليات أسبوعي بمساعدة Gemini.
 *
 * المدخل (POST، JSON):
 *   { "days": 7 }            ← أو عند الطلب من زر اللوحة (1..31 يوم)
 *
 * المصادقة (أحد مسارين فقط):
 *   1) جلسة أدمن aal2 — يتحقق منها admin_session_state (نفس تحقق اللوحة).
 *   2) مفتاح الخدمة (Authorization: Bearer <SERVICE_ROLE_KEY>) — للجدولة
 *      الأسبوعية عبر cron لاحقًا.
 *
 * التدفق:
 *   insert(admin_ai_reports/status=running) → admin_activity_export
 *   → CSV × 3 → رفع على bucket weekly-reports → Gemini (JSON mode)
 *   → update(status=done). أي فشل → status=failed مع السبب.
 *
 * خصوصية: مفتاح Gemini هنا فقط (سر Edge Functions). التوكن والمفاتيح
 * والبيانات الشخصية لا تُسجَّل في console — فقط أعداد الصفوف.
 * الحظر قرار بشري: النتائج "ترشيحات" فقط ولا تنفّذ أي إجراء.
 */

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const BUCKET = "weekly-reports";
const MODEL_DEFAULT = "gemini-3.8-flash";
const MAX_CSV_CHARS = 180_000;

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", ...corsHeaders },
  });
}

const ACTIVITY_COLS = [
  "user_id", "full_name", "role", "phone_number", "national_id", "workshop_name",
  "is_online", "joined_at", "last_sign_in_at", "banned_until",
  "views", "minutes", "active_days",
  "orders_owner", "orders_provider", "completed", "cancelled",
  "rejected_by_provider", "sos_orders",
  "reports_filed", "reports_against", "reports_against_confirmed",
  "warnings", "tickets_total", "tickets_open", "sms_total", "sms_failed",
  "ratings_received_count", "ratings_received_avg",
  "ratings_given_count", "ratings_given_avg", "last_activity_at",
];

const COMPLAINT_COLS = [
  "source", "id", "created_at", "status", "kind", "category", "subject", "body",
  "reporter_name", "reporter_role", "accused_name", "accused_role",
  "user_name", "user_role", "contact_name", "contact_phone",
  "order_id", "admin_note", "decided_at", "replied_at",
];

const ORDER_COLS = [
  "id", "created_at", "status", "service", "owner_name", "provider_name",
  "offered_price", "currency", "is_sos", "address_text", "eta_minutes",
  "notes", "provider_notes", "auto_cancel",
];

function csvCell(v: unknown): string {
  if (v == null) return "";
  const s = typeof v === "object" ? JSON.stringify(v) : String(v);
  return /[",\n\r]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
}

function toCsv(rows: Record<string, unknown>[], columns: string[]): string {
  const lines = [columns.join(",")];
  for (const row of rows) lines.push(columns.map((c) => csvCell(row[c])).join(","));
  return lines.join("\n");
}

function clip(text: string, max = MAX_CSV_CHARS): string {
  return text.length <= max
    ? text
    : `${text.slice(0, max)}\n…(تم قص الملف عند ${max} حرفًا)`;
}

const dateOnly = (d: Date) => d.toISOString().slice(0, 10);

async function isAuthorized(
  req: Request,
  url: string,
  anonKey: string,
  serviceKey: string,
): Promise<boolean> {
  const header = req.headers.get("Authorization") ?? "";
  if (header === `Bearer ${serviceKey}`) return true;
  if (!header.startsWith("Bearer ")) return false;

  const client = createClient(url, anonKey, {
    global: { headers: { Authorization: header } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data, error } = await client.rpc("admin_session_state");
  if (error || !data) return false;
  return data.is_admin_row === true && data.aal === "aal2";
}

function buildPrompt(args: {
  from: Date;
  to: Date;
  users: number;
  complaints: number;
  orders: number;
  activityCsv: string;
  complaintsCsv: string;
  ordersCsv: string;
}): string {
  return `أنت محلل عمليات لتطبيق "محور" (مساعدة على الطريق في مصر): العميل يطلب خدمة، المزوّدون يقدّمون سعرًا، العميل يؤكد، ثم تُقيَّم الخدمة.

الفترة: من ${dateOnly(args.from)} إلى ${dateOnly(args.to)}.
عدد المستخدمين: ${args.users} — البلاغات/التذاكر: ${args.complaints} — الطلبات: ${args.orders}.

== نشاط المستخدمين (activity.csv) ==
user_id,full_name,role,phone_number,national_id,... = هوية وأرقام سلوك لكل مستخدم:
views/minutes/active_days (استخدام التطبيق)، orders_* (طلبات)، completed/cancelled،
rejected_by_provider (رفض المزوّد)، sos_orders، reports_filed (بلاغات قدّمها)،
reports_against/reports_against_confirmed (بلاغات ضده)، warnings، tickets_*،
sms_total/sms_failed، ratings_*، last_activity_at.

== البلاغات والدعم (complaints.csv) ==
source=order_report أو support_ticket، مع المدعي/المدَّعى عليه أو صاحب التذكرة،
والحالة (open/confirmed/dismissed) والتفاصيل.

== الطلبات (orders.csv) ==
كل طلب في الفترة: الحالة، الخدمة، الطرفان، السعر، SOS، الملاحظات.

المطلوب: حلّل الملفات وأرجع **JSON فقط** بهذا الشكل بالضبط:
{
  "summary": "ملخص تنفيذي 3-6 أسطر عن حالة الاستخدام",
  "usage": {
    "active_users": 0,
    "dormant_users": 0,
    "avg_minutes": 0,
    "notes": "أي نمط لافت في الاستخدام أو التسرب"
  },
  "most_complained_about": [
    { "user_id": "", "name": "", "reports_against": 0, "confirmed": 0, "why": "" }
  ],
  "most_complaining": [
    { "user_id": "", "name": "", "reports_filed": 0, "why": "" }
  ],
  "suspicious_users": [
    { "user_id": "", "name": "", "risk_level": "low|medium|high", "evidence": "", "recommended_action": "" }
  ],
  "ux_findings": ["..."],
  "recommendations": ["..."]
}

قواعد صارمة:
- لا تختلق أرقامًا أو أسماء غير موجودة في الملفات؛ اعتمد على الصفوف فقط.
- رتّب القوائم تنازليًا حسب العدد، وضع أعلى 10 عناصر كحد أقصى.
- لا تعيد كتابة أرقام الموبايل أو الرقم القومي في أي حقل من المخرجات.
- "suspicious_users" ترشيحات للمراجعة فقط؛ لا تقترح حظرًا تلقائيًا، واذكر الدليل الرقمي.
- لو البيانات لا تكفي لاستنتاج بند، اتركه مصفوفة فارغة واذكر ذلك في summary.

== activity.csv ==
${clip(args.activityCsv)}

== complaints.csv ==
${clip(args.complaintsCsv)}

== orders.csv ==
${clip(args.ordersCsv)}`;
}

const sleep = (ms: number) => new Promise((r) => setTimeout(r, ms));
const RETRY_STATUS = new Set([429, 500, 502, 503, 504]);

// محاولات متباعدة: طلبات جوجل بتفشل وقت الذروة برسالة "high demand"
// وبتنجح بعد ثواني، فإعادة المحاولة أنفع من إبلاغ الأدمن بفشل مؤقت.
const RETRY_DELAYS = [0, 4_000, 10_000];

async function geminiRequest(
  apiKey: string,
  model: string,
  prompt: string,
  withThinking: boolean,
) {
  // بدون "تفكير" حتى لا يستهلك الردّ توكِنات التفكير ويقصّ الـ JSON.
  const generationConfig: Record<string, unknown> = {
    temperature: 0.2,
    maxOutputTokens: 8192,
    responseMimeType: "application/json",
  };
  if (withThinking) generationConfig.thinkingConfig = { thinkingBudget: 0 };

  const res = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
    {
      method: "POST",
      headers: { "Content-Type": "application/json", "x-goog-api-key": apiKey },
      body: JSON.stringify({
        contents: [{ role: "user", parts: [{ text: prompt }] }],
        generationConfig,
      }),
    },
  );
  const data = await res.json().catch(() => null);
  return { res, data };
}

async function callGemini(apiKey: string, prompt: string) {
  const primary = Deno.env.get("GEMINI_MODEL") ?? MODEL_DEFAULT;
  const fallback = (Deno.env.get("GEMINI_MODEL_FALLBACK") ?? "").trim();
  const models = fallback && fallback !== primary ? [primary, fallback] : [primary];

  let lastError = "gemini_error: unknown";

  for (const model of models) {
    for (let attempt = 0; attempt < RETRY_DELAYS.length; attempt++) {
      if (RETRY_DELAYS[attempt]) await sleep(RETRY_DELAYS[attempt]);

      let { res, data } = await geminiRequest(apiKey, model, prompt, true);
      // بعض الموديلات لا تقبل thinkingConfig — نشيلها ونعيد مرة واحدة.
      if (!res.ok && res.status === 400) {
        const detail = String(data?.error?.message ?? "");
        if (/thinking|generationConfig|Invalid JSON payload/i.test(detail)) {
          ({ res, data } = await geminiRequest(apiKey, model, prompt, false));
        }
      }

      if (res.ok) {
        const candidate = data?.candidates?.[0];
        const text = (candidate?.content?.parts ?? [])
          .map((p: { text?: string }) => p.text ?? "")
          .join("")
          .trim();
        if (!text) throw new Error(`gemini_empty: ${candidate?.finishReason ?? "no_text"}`);

        const cleaned = text.replace(/^```(?:json)?\s*/i, "").replace(/\s*```$/, "");
        let report: unknown;
        try {
          report = JSON.parse(cleaned);
        } catch {
          throw new Error("gemini_invalid_json");
        }
        return { report, tokenCount: Number(data?.usageMetadata?.totalTokenCount ?? 0) };
      }

      lastError = `gemini_error: ${data?.error?.message ?? `HTTP ${res.status}`}`;
      if (!RETRY_STATUS.has(res.status)) break;
    }
  }

  throw new Error(lastError);
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const geminiKey = Deno.env.get("GEMINI_API_KEY");
  if (!url || !anonKey || !serviceKey) return json({ error: "server_not_configured" }, 500);
  if (!geminiKey) return json({ error: "gemini_key_missing" }, 500);

  if (!(await isAuthorized(req, url, anonKey, serviceKey))) {
    console.warn("[weekly-activity-report] unauthorized call");
    return json({ error: "unauthorized" }, 403);
  }

  let body: { days?: number } = {};
  try {
    body = await req.json();
  } catch {
    // body فارغ مسموح: الافتراضي 7 أيام.
  }

  const service = createClient(url, serviceKey, {
    auth: { persistSession: false },
  });

  // حارس تكرار: لا تسمح بتقريرين متزامنين (صف running أحدث من 15 دقيقة).
  const guardFrom = new Date(Date.now() - 15 * 60_000).toISOString();
  const { data: running } = await service
    .from("admin_ai_reports")
    .select("id")
    .eq("status", "running")
    .gte("created_at", guardFrom)
    .limit(1);
  if (running && running.length > 0) {
    return json({ error: "report_in_progress", id: running[0].id }, 409);
  }

  const days = Math.min(Math.max(Number(body.days) || 7, 1), 31);
  const to = new Date();
  const from = new Date(to.getTime() - days * 86_400_000);
  const model = Deno.env.get("GEMINI_MODEL") ?? MODEL_DEFAULT;

  const { data: row, error: insertError } = await service
    .from("admin_ai_reports")
    .insert({
      period_from: from.toISOString(),
      period_to: to.toISOString(),
      status: "running",
      model,
    })
    .select("id")
    .single();

  if (insertError || !row) {
    console.error("[weekly-activity-report] insert failed:", insertError?.message);
    return json({ error: "insert_failed" }, 500);
  }
  const reportId: string = row.id;

  try {
    const { data: dump, error: dumpError } = await service.rpc("admin_activity_export", {
      p_from: from.toISOString(),
      p_to: to.toISOString(),
    });
    if (dumpError || !dump) throw new Error(`export_failed: ${dumpError?.message ?? "no_data"}`);

    const users: Record<string, unknown>[] = dump.users ?? [];
    const complaints: Record<string, unknown>[] = dump.complaints ?? [];
    const orders: Record<string, unknown>[] = dump.orders ?? [];

    const activityCsv = toCsv(users, ACTIVITY_COLS);
    const complaintsCsv = toCsv(complaints, COMPLAINT_COLS);
    const ordersCsv = toCsv(orders, ORDER_COLS);

    const base = `weekly/${dateOnly(from)}_${dateOnly(to)}/${reportId}`;
    const files = {
      activity: `${base}/activity.csv`,
      complaints: `${base}/complaints.csv`,
      orders: `${base}/orders.csv`,
    };

    for (const [path, text] of [
      [files.activity, activityCsv],
      [files.complaints, complaintsCsv],
      [files.orders, ordersCsv],
    ] as [string, string][]) {
      const { error: uploadError } = await service.storage
        .from(BUCKET)
        .upload(path, new Blob([text], { type: "text/csv" }), {
          contentType: "text/csv",
          upsert: true,
        });
      if (uploadError) throw new Error(`upload_failed: ${uploadError.message}`);
    }

    const prompt = buildPrompt({
      from,
      to,
      users: users.length,
      complaints: complaints.length,
      orders: orders.length,
      activityCsv,
      complaintsCsv,
      ordersCsv,
    });
    const { report, tokenCount } = await callGemini(geminiKey, prompt);

    const { error: updateError } = await service
      .from("admin_ai_reports")
      .update({
        status: "done",
        report,
        files,
        users_count: users.length,
        complaints_count: complaints.length,
        orders_count: orders.length,
        token_count: tokenCount,
        finished_at: new Date().toISOString(),
      })
      .eq("id", reportId);
    if (updateError) throw new Error(`update_failed: ${updateError.message}`);

    console.log(
      `[weekly-activity-report] done id=${reportId} users=${users.length} complaints=${complaints.length} orders=${orders.length}`,
    );
    return json({
      ok: true,
      id: reportId,
      users: users.length,
      complaints: complaints.length,
      orders: orders.length,
      tokens: tokenCount,
    });
  } catch (e) {
    const detail = e instanceof Error ? e.message : String(e);
    console.error(`[weekly-activity-report] failed id=${reportId}: ${detail}`);
    await service
      .from("admin_ai_reports")
      .update({
        status: "failed",
        error: detail,
        finished_at: new Date().toISOString(),
      })
      .eq("id", reportId);
    return json({ error: "report_failed", detail, id: reportId }, 500);
  }
});
