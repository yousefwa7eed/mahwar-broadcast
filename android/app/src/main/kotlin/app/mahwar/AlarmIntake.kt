package app.mahwar

import android.content.Context
import android.os.Bundle
import android.util.Log

/**
 * نقطة الدخول الواحدة لمنبّه الطلب/النجدة، تصل إليها الرسالة من مستقبل FCM
 * الأصلي (قبل ولادة أي isolate في Dart) ومن مستقبل التشخيص في نسخ debug.
 *
 * كل الحارس هنا بسيط ومحلي: نوع الرسالة، وجود معرّف الطلب، مطابقة الحساب،
 * ثم إن كان المزوّد فتح عرض السعر الآن أو ضغط «إغلاق المنبّه».
 */
object AlarmIntake {
    private const val TAG = "MahwarAlarm"

    fun onPush(context: Context, extras: Bundle) {
        val type = extras.getString("type").orEmpty()
        if (type != "new_order" && type != "sos_request") return

        val orderId = extras.getString("order_id").orEmpty()
        if (orderId.isBlank()) return

        // من هنا يملك المسار الأصلي هذه الدفعة: العلامة تكتم إشعار معالج Dart
        // الخلفي لنفس الطلب (كان يظهر إشعارين يعملان معاً). الحارس المحلي
        // أدق من نظيره في Dart (يعرف الكتم)، فقراره هو المرجع.
        AlarmPrefs.markNativeSeen(context, orderId)

        val userId = extras.getString("user_id").orEmpty()
        if (!AlarmPrefs.targetsDevice(context, userId)) {
            Log.i(TAG, "skip $type for another account")
            return
        }
        if (AlarmPrefs.isDecisionOpen(context, orderId)) {
            Log.i(TAG, "skip $type: decision screen open")
            return
        }
        if (AlarmPrefs.isMuted(context, orderId)) {
            Log.i(TAG, "skip $type: muted by provider")
            return
        }

        val started = NewOrderAlarmService.start(
            context = context,
            orderId = orderId,
            title = extras.getString("title"),
            body = extras.getString("body"),
            isSos = type == "sos_request",
            userId = userId,
        )
        if (!started) {
            // النظام رفض الخدمة الأمامية (قيود خلفية نادرة): اترك الإشعار
            // البديل في Dart يعمل بدل منبّه صامت.
            AlarmPrefs.clearNativeSeen(context, orderId)
        }
    }
}
