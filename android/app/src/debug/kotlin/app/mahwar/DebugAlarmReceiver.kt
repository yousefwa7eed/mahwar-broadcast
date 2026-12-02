package app.mahwar

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/**
 * نسخ debug فقط: يسمح بإطلاق مسار المنبّه الحقيقي (AlarmIntake ←
 * NewOrderAlarmService) من adb بلا دفعة FCM، لاختبار الصوت والإشعار وفتح
 * الشاشة على جهاز فعلي. غير موجود في نسخ release (src/debug فقط).
 *
 *   adb shell am broadcast -a app.mahwar.DEBUG_ALARM \
 *     -n app.mahwar/.DebugAlarmReceiver --es type new_order \
 *     --es order_id test-0001 --es title "طلب جديد" --es body "..."
 *
 *   adb shell am broadcast -a app.mahwar.DEBUG_STOP \
 *     -n app.mahwar/.DebugAlarmReceiver --es order_id test-0001
 */
class DebugAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_STOP) {
            val orderId = intent.getStringExtra("order_id").orEmpty()
            if (orderId.isNotEmpty()) {
                NewOrderAlarmService.stop(
                    context,
                    orderId,
                    intent.getBooleanExtra("sos", false),
                )
            }
            return
        }
        val extras = intent.extras ?: return
        AlarmIntake.onPush(context, extras)
    }

    companion object {
        private const val ACTION_STOP = "app.mahwar.DEBUG_STOP"
    }
}
