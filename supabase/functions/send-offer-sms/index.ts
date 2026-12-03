// =============================================================================
// send-offer-sms — رسالة SMS واحدة عند عرض طلب مؤسسة على سواق (نافذة دقيقتين).
//
// يُستدعى من DB Trigger `on_order_offer_created` عبر pg_net (fire-and-forget)
// عند كل صف جديد في order_offers بحالة 'offered'. لذلك:
//   * أي فشل هنا لا يمنع إنشاء العرض ولا يمسّ الطلب.
//   * لا إعادة محاولة من داخل الدالة، ولا 429/503 للاستدعاء نفسه.
//
// الأمان:
//   * الطلب لا يصلح إلا بسرّ الأحداث المشترك (x-order-event-secret ==
//     ORDER_EVENT_SECRET) — نفس نمط بقية دوال الأحداث.
//   * الرقم لا يخرج من الخادم أبداً: reserve_order_offer_sms (service_role)
//     يعيده، والدالة لا تسجّله ولا تعيده في أي رد.
//   * كل الحصص (يوم القاهرة، سقف عام + سقف لكل سواق) والتكرار (صف واحد لكل
//     عرض) محسوبة داخل الدالة SQL — القاعدة هي المرجع الوحيد.
//
// ZADX: نفس مسار /sms/send المستخدم في send-provider-alert-sms (متحقَّق منه).
//   POST {ZADX_BASE_URL}/sms/send
//   headers: X-Api-Key, X-Api-Secret, Idempotency-Key
//   body:    { "to": "01xxxxxxxxx", "message": "..." }
//
// متغيرات النشر: ORDER_EVENT_SECRET (موجود)، ZADX_API_KEY / ZADX_API_SECRET
// (نفس حساب OTP)، ZADX_BASE_URL اختياري، SUPABASE_URL + SUPABASE_SERVICE_ROLE_KEY
// (متوفرة تلقائياً لكل دالة).
// =============================================================================

import { createClient } from "jsr:@supabase/supabase-js@2";

const OFFER_SMS_TEXT = "طلب جديد على محور. لديك دقيقتان للقبول أو الرفض. افتح التطبيق";

const ZADX_API_KEY = Deno.env.get("ZADX_API_KEY") ?? "";
const ZADX_API_SECRET = Deno.env.get("ZADX_API_SECRET") ?? "";
const ZADX_BASE_URL = (Deno.env.get("ZADX_BASE_URL") ?? "https://smsapi.zadx.net/api/v1")
  .replace(/\/+$/, "");
const ZADX_SMS_URL = `${ZADX_BASE_URL}/sms/send`;
const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-order-event-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json", ...corsHeaders },
  });
}

/** Normalizes an arbitrary phone input to Egyptian E.164 ("+2010..."). Returns null when not Egyptian mobile. */
function toEgyptianE164(raw: string): string | null {
  let s = (raw ?? "").replace(/[\s\-().]/g, "");
  if (s.startsWith("00")) s = s.slice(2);
  if (s.startsWith("+")) s = s.slice(1);
  if (s.startsWith("20") && s.length === 12) {
    s = s.slice(2);
  } else if (s.startsWith("0") && s.length === 11) {
    s = s.slice(1);
  }
  if (/^1[0125][0-9]{8}$/.test(s)) return "+20" + s;
  return null;
}

/** "+2010..." -> "010..." — الصيغة المحلية التي يقبلها /sms/send. */
function toLocalForm(e164: string): string {
  return "0" + e164.slice(3);
}

async function zadxSendSms(
  phoneLocal: string,
  offerId: string,
): Promise<{ ok: boolean; idempotent: boolean; status: number }> {
  let res: Response;
  try {
    res = await fetch(ZADX_SMS_URL, {
      method: "POST",
      signal: AbortSignal.timeout(8000),
      headers: {
        "Content-Type": "application/json",
        "X-Api-Key": ZADX_API_KEY,
        "X-Api-Secret": ZADX_API_SECRET,
        // مفتاح ثابت لكل عرض: إعادة تشغيل لنفس الطلب لا ترسل مرتين.
        "Idempotency-Key": `order-offer-${offerId}`,
      },
      body: JSON.stringify({ to: phoneLocal, message: OFFER_SMS_TEXT }),
    });
  } catch {
    return { ok: false, idempotent: false, status: 0 };
  }

  if (res.status === 409) return { ok: true, idempotent: true, status: res.status };
  if (res.ok) return { ok: true, idempotent: false, status: res.status };

  // لا نص الرسالة ولا الرقم في السجل — فقط الحالة ورمز مختصر.
  let bodyText = "";
  try {
    bodyText = await res.text();
  } catch {
    bodyText = "<unreadable>";
  }
  const sanitized = bodyText.replace(/\d{5,}/g, "***").slice(0, 200);
  console.error(`[send-offer-sms] ZADX non-2xx: status=${res.status} body="${sanitized}"`);
  return { ok: false, idempotent: false, status: res.status };
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  // 1) سرّ الأحداث المشترك فقط.
  const expected = Deno.env.get("ORDER_EVENT_SECRET");
  if (!expected || req.headers.get("x-order-event-secret") !== expected) {
    console.warn("[send-offer-sms] unauthorized call");
    return json({ error: "unauthorized" }, 403);
  }

  if (!SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
    console.error("[send-offer-sms] supabase env missing");
    return json({ error: "server_not_configured" }, 500);
  }

  let offerId = "";
  try {
    const body = await req.json();
    offerId = typeof body?.offer_id === "string" ? body.offer_id.trim() : "";
  } catch {
    return json({ error: "invalid_json" }, 400);
  }
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(offerId)) {
    return json({ error: "invalid_offer_id" }, 400);
  }

  if (!ZADX_API_KEY || !ZADX_API_SECRET) {
    console.error("[send-offer-sms] ZADX API credentials missing");
    return json({ ok: false, status: "zadx_not_configured" });
  }

  const admin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  // 2) الحجز الذرّي + الحصص + التكرار: كلها في SQL.
  //    يعيد {status, phone, log_id}. الهاتف يبقى في الذاكرة فقط.
  const { data, error } = await admin.rpc("reserve_order_offer_sms", {
    p_offer_id: offerId,
  });
  if (error) {
    console.error(`[send-offer-sms] reserve failed: ${(error.message ?? "").slice(0, 120)}`);
    return json({ ok: false, status: "failed" });
  }

  const status = typeof data?.status === "string" ? data.status : "failed";
  if (status !== "reserved") {
    // duplicate / capped / skipped — ليست أخطاء؛ لا شيء نرسله.
    return json({ ok: true, status });
  }

  const phoneE164 = toEgyptianE164(typeof data?.phone === "string" ? data.phone : "");
  const logId = typeof data?.log_id === "number" ? data.log_id : null;
  if (!phoneE164 || logId === null) {
    // رقم غير صالح لسواق: الصف مسجّل 'sending' — نغلفه كـ skipped.
    if (logId !== null) {
      await admin.from("order_offer_sms_log").update({ result: "skipped" }).eq("id", logId);
    }
    return json({ ok: true, status: "skipped" });
  }

  // 3) الإرسال.
  const z = await zadxSendSms(toLocalForm(phoneE164), offerId);
  if (z.ok) {
    await admin
      .from("order_offer_sms_log")
      .update({ result: "sent", sent_at: new Date().toISOString() })
      .eq("id", logId);
    console.info(`[send-offer-sms] offer SMS sent (offer ${offerId.slice(0, 8)}…)`);
    return json({ ok: true, status: z.idempotent ? "sent_idempotent" : "sent" });
  }

  // الفشل خارج عدّاد السقوف (result='failed' لا يدخل الحساب).
  await admin.from("order_offer_sms_log").update({ result: "failed" }).eq("id", logId);
  console.error(`[send-offer-sms] ZADX send failed (status ${z.status})`);
  return json({ ok: false, status: "failed" });
});
