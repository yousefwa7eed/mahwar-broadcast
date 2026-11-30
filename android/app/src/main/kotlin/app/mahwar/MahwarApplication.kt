package app.mahwar

import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build

/**
 * ينشئ قنوات الإشعارات عند بدء العملية (حتى لو كان الاستدعاء من FCM والتطبيق
 * مغلق)، فلا حاجة لأي كود Dart قبل أول إشعار:
 *
 *  - CHANNEL_ID ("mahwar_alerts"): القناة العامة لكل الإشعارات.
 *  - SOS_CHANNEL_ID ("mahwar_sos_v2"): نداء النجدة الفوري — أقصى أهمية، نغمة
 *    «منبّه» (USAGE_ALARM) واهتزاز متكرر ليعمل كالمنبّه حتى يستجيب المزوّد.
 *    المعرّف v2 مقصود: القناة القديمة (mahwar_sos) أُنشئت على أجهزة
 *    المستخدمين بنغمة إشعار افتراضية، وأندرويد لا يحدّث القناة بعد إنشائها
 *    مهما تغيّر الكود — معرّف جديد يضمن قناة بصوت المنبّه من أول مرة.
 *  - NEW_ORDER_CHANNEL_ID ("mahwar_new_order"): طلب جديد للمزوّد. منبّه حقيقي:
 *    أقصى أهمية ونغمة «منبّه» (USAGE_ALARM) لا نغمة إشعار، فترنّ حتى لو خُفّضت
 *    قنوات الإشعارات العادية. التكرار يأتي من الخادم (إعادة دفع كل دقيقة حتى
 *    يستجيب المزوّد أو تنتهي مهلة الرد).
 */
class MahwarApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java)

            val channel = NotificationChannel(
                CHANNEL_ID,
                "Mahwar",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply { enableVibration(true) }
            manager.createNotificationChannel(channel)

            // نغمة «منبّه» من النظام نفسها (TYPE_ALARM) مع USAGE_ALARM، فتتجاوز
            // خفض صوت الإشعارات وترنّ بمستوى المنبّه. بعض الأجهزة بلا نغمة
            // منبّه افتراضية — null يعني نغمة القناة الافتراضية بدل صمت.
            val alarmSound = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)

            val sosChannel = NotificationChannel(
                SOS_CHANNEL_ID,
                getString(R.string.sos_channel_name),
                NotificationManager.IMPORTANCE_MAX,
            ).apply {
                description = getString(R.string.sos_channel_description)
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 700, 350, 700, 350, 700)
                enableLights(true)
                lockscreenVisibility =
                    android.app.Notification.VISIBILITY_PUBLIC
                // نغمة المنبّه نفسها على قناة النجدة — نداء النجدة أهم من
                // طلب عادي، فصوته لا يقل عن منبّه الطلب الجديد.
                setSound(
                    alarmSound,
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(
                            AudioAttributes.CONTENT_TYPE_SONIFICATION,
                        )
                        .build(),
                )
            }
            manager.createNotificationChannel(sosChannel)

            val newOrderChannel = NotificationChannel(
                NEW_ORDER_CHANNEL_ID,
                getString(R.string.new_order_channel_name),
                NotificationManager.IMPORTANCE_MAX,
            ).apply {
                description = getString(R.string.new_order_channel_description)
                enableVibration(true)
                vibrationPattern = longArrayOf(0, 800, 300, 800, 300, 800)
                enableLights(true)
                lightColor = 0xFFFF7A00.toInt()
                lockscreenVisibility =
                    android.app.Notification.VISIBILITY_PUBLIC
                setSound(
                    alarmSound,
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_ALARM)
                        .setContentType(
                            AudioAttributes.CONTENT_TYPE_SONIFICATION,
                        )
                        .build(),
                )
            }
            manager.createNotificationChannel(newOrderChannel)
        }
    }

    companion object {
        const val CHANNEL_ID = "mahwar_alerts"
        const val SOS_CHANNEL_ID = "mahwar_sos_v2"
        const val NEW_ORDER_CHANNEL_ID = "mahwar_new_order"
    }
}
