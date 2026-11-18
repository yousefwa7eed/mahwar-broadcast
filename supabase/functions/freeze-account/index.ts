import { createClient } from "jsr:@supabase/supabase-js@2";

// تجميد الحساب: بديل الحذف النهائي. قابل للتراجع بالكامل (بيانات المستخدم
// وطلباته وتقييماته تفضل زي ما هي)، فالمخاطرة أقل من الحذف — لكن التحقق من
// ملكية الرقم يفضل إجباري بنفس نمط delete-account: كل الحسابات هاتفية، والرمز
// يُتحقق منه **على الخادم** ولا يُقبل أي «تم التحقق» قادم من العميل.
// بعد التحقق فقط ننادي public.freeze_account بنفس جلسة المستخدم (auth.uid).

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
};

const json = (status: number, payload: Record<string, unknown>) =>
  new Response(JSON.stringify(payload), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });

/** أول رمز قبل النقطتين في رسالة PostgREST/PL-pgSQL (مثل ACTIVE_ORDER_EXISTS). */
function rpcErrorCode(message: string | undefined): string {
  if (!message) return "FREEZE_FAILED";
  const code = message.split(":")[0].trim();
  return /^[A-Z_]{3,}$/.test(code) ? code : "FREEZE_FAILED";
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const authHeader = req.headers.get("Authorization");
    if (!authHeader) {
      return json(401, { error: "Missing authorization header" });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
    const supabase = createClient(
      supabaseUrl,
      Deno.env.get("SUPABASE_ANON_KEY") ?? "",
      { global: { headers: { Authorization: authHeader } } }
    );

    const {
      data: { user },
      error: userError,
    } = await supabase.auth.getUser();
    if (userError || !user) {
      return json(401, { error: "Unauthorized" });
    }

    // الرمز والسبب (السبب اختياري، لكن لو جه لازم يطابق قائمة الخادم).
    let otp: unknown;
    let reasonCode: unknown;
    let reasonText: unknown;
    try {
      const body = await req.json();
      otp = body?.otp;
      reasonCode = body?.reason_code;
      reasonText = body?.reason_text;
    } catch {
      otp = undefined;
    }

    if (typeof otp !== "string" || otp.trim().length === 0) {
      return json(400, {
        code: "OTP_REQUIRED",
        error: "Verification code is required",
      });
    }

    if (!user.phone) {
      return json(400, {
        code: "PHONE_VERIFICATION_UNAVAILABLE",
        error: "Phone verification is unavailable for this account",
      });
    }

    const phone = user.phone.startsWith("+") ? user.phone : `+${user.phone}`;

    // عميل معزول بلا جلسة: التحقق لا يمسّ جلسة الطلب الأصلية ولا يترك أثرًا.
    const verifyClient = createClient(
      supabaseUrl,
      Deno.env.get("SUPABASE_ANON_KEY") ?? "",
      { auth: { persistSession: false, autoRefreshToken: false } }
    );

    const { data: verified, error: verifyError } =
      await verifyClient.auth.verifyOtp({
        phone,
        token: otp.trim(),
        type: "sms",
      });

    if (verifyError) {
      console.error(
        "OTP verification error:",
        verifyError.status,
        verifyError.code
      );
      if (verifyError.status === 429) {
        return json(429, {
          code: "RATE_LIMITED",
          error: "Too many verification attempts",
        });
      }
      if (!verifyError.status || verifyError.status >= 500) {
        return json(503, {
          code: "VERIFICATION_UNAVAILABLE",
          error: "Verification temporarily unavailable",
        });
      }
      return json(403, {
        code: "INVALID_OTP",
        error: "Verification code is incorrect or expired",
      });
    }

    // الرقم فريد في auth.users — نتحقق صراحةً حتى لا يتحول أي خلل مستقبلي
    // إلى تجميد حساب بجلسة مستخدم آخر.
    if (!verified?.user || verified.user.id !== user.id) {
      console.error("OTP verified for a different user");
      return json(403, {
        code: "INVALID_OTP",
        error: "Verification code is incorrect or expired",
      });
    }

    // الاستدعاء بجلسة المستخدم نفسه: الدالة تعتمد auth.uid ولا تقبل معرّفًا.
    const { error: freezeError } = await supabase.rpc("freeze_account", {
      p_reason_code: typeof reasonCode === "string" ? reasonCode : null,
      p_reason_text: typeof reasonText === "string" ? reasonText : null,
    });

    if (freezeError) {
      const code = rpcErrorCode(freezeError.message);
      console.error("freeze_account error:", freezeError.message);
      return json(409, { code, error: freezeError.message });
    }

    return json(200, { message: "Account frozen successfully" });
  } catch (err) {
    console.error("Unexpected error:", err);
    return json(500, { error: "Internal server error" });
  }
});
