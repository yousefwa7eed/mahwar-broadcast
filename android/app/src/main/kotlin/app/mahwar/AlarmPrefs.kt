package app.mahwar

import android.content.Context
import android.util.Log

/**
 * يقرأ الحارسين اللذين يكتبهما تطبيق Dart في ملف SharedPreferences الخاص
 * بإضافة shared_preferences (الاسم "FlutterSharedPreferences" والمفاتيح
 * مسبوقة بـ "flutter."). القراءة من نفس الملف مقصودة: معالج FCM الأصلي قد
 * يعمل قبل أن يستيقظ محرك Flutter أو بدونه، فلا يوجد قناة أو ذاكرة مشتركة
 * نعتمد عليها بينهما.
 *
 * - `alarm_target_user_id`: الجهاز مسجّل الآن لحساب معيّن. إشعار حساب سابق
 *   (توكن قديم لم يُحذف بعد) لا يرنّ فوق حساب آخر. غياب القيمة (تثبيت جديد)
 *   لا يمنع الرنين: الصمت الكامل أسوأ من رنة زائدة، والتحقق الثاني عند فتح
 *   الشاشة يمنع عرض بيانات حساب آخر.
 * - `alarm_decision_open_<orderId>`: المزوّد يكتب عرض السعر الآن (يُجدَّد كل
 *   45 ثانية). حديث = لا رنين ليصمت المنبّه أثناء الكتابة.
 * - `alarm_muted_<orderId>`: المزوّد ضغط «إغلاق المنبّه» — يُكتم هذا الطلب
 *   حتى يفتح تفاصيله أو ينتهي الطلب.
 */
object AlarmPrefs {
    private const val TAG = "MahwarAlarm"
    private const val FILE = "FlutterSharedPreferences"
    private const val PREFIX = "flutter."

    private const val KEY_TARGET_USER = "alarm_target_user_id"
    private const val KEY_DECISION_PREFIX = "alarm_decision_open_"
    private const val KEY_MUTED_PREFIX = "alarm_muted_"

    /** إقرار «التفاصيل مفتوحة» يبقى صالحاً 90 ثانية (هامش تجديد الـ45ث). */
    private const val DECISION_FRESH_MS = 90_000L

    private fun prefs(context: Context) =
        context.getSharedPreferences(FILE, Context.MODE_PRIVATE)

    fun targetsDevice(context: Context, userId: String): Boolean {
        if (userId.isBlank()) return true
        return try {
            val stored = prefs(context).getString(PREFIX + KEY_TARGET_USER, null)
            stored == null || stored == userId
        } catch (t: Throwable) {
            Log.w(TAG, "target check failed", t)
            true
        }
    }

    fun isDecisionOpen(context: Context, orderId: String): Boolean {
        return try {
            val at = prefs(context).getLong(PREFIX + KEY_DECISION_PREFIX + orderId, 0L)
            if (at <= 0L) return false
            val age = System.currentTimeMillis() - at
            age in 0..DECISION_FRESH_MS
        } catch (t: Throwable) {
            Log.w(TAG, "decision check failed", t)
            false
        }
    }

    fun isMuted(context: Context, orderId: String): Boolean {
        return try {
            prefs(context).getBoolean(PREFIX + KEY_MUTED_PREFIX + orderId, false)
        } catch (t: Throwable) {
            Log.w(TAG, "mute check failed", t)
            false
        }
    }
}
