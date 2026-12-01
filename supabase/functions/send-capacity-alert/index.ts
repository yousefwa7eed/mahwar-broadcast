// =============================================================================
// send-capacity-alert — يرسل تنبيه سعة واحد إلى رقم المالك عبر ZADX.
//
// يُستدعى من public.evaluate_capacity_alerts() (pg_cron كل 5 دقائق) عبر pg_net
// fire-and-forget، بنفس عقد بقية دوال الأحداث: x-order-event-secret المطابق
// لـ ORDER_EVENT_SECRET. لا فاعل بشري هنا — القرار كله في SQL (capacity_alerts).
//
// الجسم: { alert_id } — الدالة تقرأ الصف بنفسها بـ service role:
//   * capacity_alerts (layer, band, value, limit_value, sent)
//   * runtime_config('capacity_alert').phone — رقم المالك (غير معرض لأي عميل)
// إذا كان sent=true مسبقًا تُرجع skipped (إعادة تشغيل pg_net بعد 24 ساعة لا
// تكرر الإرسال). Idempotency-Key = capacity-alert-<id> يمنع التكرار على ZADX.
//
// ZADX: نفس المسار والجسم المثبتين في send-provider-alert-sms
//   POST {ZADX_BASE_URL}/sms/send  headers X-Api-Key/X-Api-Secret/Idempotency-Key
//   body { to: "01xxxxxxxxx", message }
//
// قواعد صارمة: لا يُسجل الرقم ولا نص الرسالة ولا أي سر. لا إعادة محاولة.
// =============================================================================

import { createClient } from "jsr:@supabase/supabase-js@2";

const ZADX_API_KEY = Deno.env.get("ZADX_API_KEY") ?? "";
const ZADX_API_SECRET = Deno.env.get("ZADX_API_SECRET") ?? "";
const ZADX_BASE_URL = (Deno.env.get("ZADX_BASE_URL") ?? "https://smsapi.zadx.net/api/v1").replace(/\/+$/, "");
const ZADX_SMS_URL = `${ZADX_BASE_URL}/sms/send`;
const SUPABASE_URL = Deno.env.get("SUPABASE_URL") ?? "";
const SUPABASE_SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

const LAYER_LABEL: Record<string, string> = {
  db_size_bytes: "قاعدة البيانات",
  realtime_connections: "الاتصالات اللحظية",
  db_connections: "اتصالات القاعدة",
  storage_bytes: "الملفات",
  edge_invocations_month: "الدوال",
  egress_bytes_month: "الترافيك",
};

const BAND_LABEL: Record<string, string> = {
  yellow: "انتباه",
  orange: "قرب الحد",
  red: "خطر",
};

function json(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

/** "01xxxxxxxxx" or "+20..." -> local "01xxxxxxxxx"; null when not Egyptian mobile. */
function toLocalForm(raw: string): string | null {
  let s = (raw ?? "").replace(/[\s\-().]/g, "");
  if (s.startsWith("00")) s = s.slice(2);
  if (s.startsWith("+")) s = s.slice(1);
  if (s.startsWith("20") && s.length === 12) s = s.slice(2);
  else if (s.startsWith("0") && s.length === 11) s = s.slice(1);
  if (!/^1[0125][0-9]{8}$/.test(s)) return null;
  return "0" + s;
}

function zadxErrorCode(status: number): string {
  if (status === 429) return "zadx_rate_limited";
  if (status === 402) return "zadx_insufficient_credits";
  if (status >= 500) return "zadx_provider_error";
  return `zadx_http_${status}`;
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const expected = Deno.env.get("ORDER_EVENT_SECRET");
  if (!expected || req.headers.get("x-order-event-secret") !== expected) {
    console.warn("[send-capacity-alert] unauthorized call (missing/mismatched secret)");
    return json({ error: "unauthorized" }, 403);
  }
  if (!ZADX_API_KEY || !ZADX_API_SECRET || !SUPABASE_URL || !SUPABASE_SERVICE_ROLE_KEY) {
    console.error("[send-capacity-alert] env missing");
    return json({ error: "server_not_configured" }, 500);
  }

  let alertId = 0;
  try {
    const body = await req.json();
    alertId = Number(body?.alert_id);
  } catch {
    return json({ error: "invalid_json" }, 400);
  }
  if (!Number.isInteger(alertId) || alertId <= 0) return json({ error: "invalid_alert_id" }, 400);

  const admin = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  const { data: alert, error: alertErr } = await admin
    .from("capacity_alerts")
    .select("id, layer, band, value, limit_value, sent")
    .eq("id", alertId)
    .single();
  if (alertErr || !alert) return json({ error: "alert_not_found" }, 404);
  if (alert.sent) return json({ ok: true, skipped: "already_sent" });

  const { data: cfgRow } = await admin
    .from("runtime_config")
    .select("value")
    .eq("key", "capacity_alert")
    .single();
  const cfg = (cfgRow?.value ?? {}) as { phone?: string };
  const phoneLocal = toLocalForm(String(cfg.phone ?? ""));
  if (!phoneLocal) {
    console.error("[send-capacity-alert] alert phone unavailable/invalid");
    await admin.from("capacity_alerts").update({ note: "phone_unavailable" }).eq("id", alertId);
    return json({ error: "phone_unavailable" }, 409);
  }

  const layer = LAYER_LABEL[String(alert.layer)] ?? String(alert.layer);
  const band = BAND_LABEL[String(alert.band)] ?? String(alert.band);
  const pct = alert.limit_value ? Math.round((Number(alert.value) / Number(alert.limit_value)) * 100) : null;
  const message = `محور: سعة ${layer}${pct != null ? ` ${pct}%` : ""} (${band})`;
  const idempotencyKey = `capacity-alert-${alertId}`;

  let res: Response;
  try {
    res = await fetch(ZADX_SMS_URL, {
      method: "POST",
      signal: AbortSignal.timeout(8000),
      headers: {
        "Content-Type": "application/json",
        "X-Api-Key": ZADX_API_KEY,
        "X-Api-Secret": ZADX_API_SECRET,
        "Idempotency-Key": idempotencyKey,
      },
      body: JSON.stringify({ to: phoneLocal, message }),
    });
  } catch {
    await admin.from("capacity_alerts").update({ note: "zadx_unreachable" }).eq("id", alertId);
    return json({ error: "failed" }, 502);
  }

  // 409 = ZADX already accepted this idempotency key -> treat as delivered.
  if (res.ok || res.status === 409) {
    await admin
      .from("capacity_alerts")
      .update({ sent: true, note: res.status === 409 ? "zadx_idempotent_replay" : null })
      .eq("id", alertId);
    console.info(`[send-capacity-alert] sent alert #${alertId} (${alert.layer}/${alert.band})`);
    return json({ ok: true });
  }

  const errorCode = zadxErrorCode(res.status);
  void res.text().catch(() => "");
  await admin.from("capacity_alerts").update({ note: errorCode }).eq("id", alertId);
  console.error(`[send-capacity-alert] ZADX send failed (${errorCode})`);
  return json({ error: "failed" }, 502);
});
