package app.mahwar

import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build

/**
 * ينشئ قنوات الإشعارات عند بدء العملية (حتى لو كان الاستدعاء من FCM والتطبيق
 * مغلق)، فلا حاجة لأي كود Dart قبل أول إشعار:
 *
 *  - CHANNEL_ID ("mahwar_alerts"): القناة العامة لكل الإشعارات.
 *  - SOS_CHANNEL_ID ("mahwar_sos_v3"): نداء النجدة الفوري.
 *  - NEW_ORDER_CHANNEL_ID ("mahwar_new_order_v2"): طلب جديد للمزوّد.
 *
 * قناتا المنبّه تستخدمان صوتاً مدمجاً في التطبيق نفسه
 * (res/raw/mahwar_alarm.wav — صفارة إنذار متصاعدة) بدل نغمة المنبّه
 * الافتراضية للجهاز: نغمة المنبّه الافتراضية غائبة على بعض الأجهزة
 * (فأُنشئت قنوات صامتة)، وقد تكون رنة إشعار قصيرة على غيرها. الصوت المدمج
 * واحد على كل الأجهزة، وبالاهتزاز وأقصى أهمية يرن حتى لو خُفّضت قنوات
 * الإشعارات العادية.
 *
 * المعرّفات v2/v3/v4 مقصودة: أندرويد لا يحدّث قناة بعد إنشائها مهما تغيّر
 * الكود (الصوت والإعدادات مجمّدة على جهاز المستخدم)، فكل تعديل جوهري في
 * الصوت يحتاج معرّفاً جديداً لضمان إنشاء قناة بالإعدادات الجديدة من أول مرة.
 * يجب أن تطابق هذه المعرّفات OrderAlarmService.dart ودالة send-push-notification.
 *
 * v4 هي قناتا خدمة المنبّه الأصلية (NewOrderAlarmService): إشعارها يجلس على
 * شاشة القفل best-effort ويُبقي الخدمة حيّة، والاهتزاز المتكرر يشغّله
 * Vibrator داخل الخدمة — لذا الاتجاه enableVibration=false هنا مقصود.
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

            // صوت المنبّه المدمج في التطبيق — واحد على كل الأجهزة ولا يعتمد
            // على نغمة المنبّه الافتراضية في النظام.
            val alarmSound = Uri.parse("android.resource://$packageName/raw/mahwar_alarm")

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

            // v3: قناة المنبّه كامل الشاشة. معرّف جديد لا تحديثاً لـ v2 —
            // أندرويد يجمّد إعدادات القناة بعد إنشائها، والمزوّد قد يكون خفّض
            // صوت v2 أو كتمها؛ v3 تبدأ بإعدادات المصنع (أقصى أهمية/صفارة
            // المنبّه) لأي تعديل جوهري في تجربة الرنين.
            val newOrderAlarmChannel = NotificationChannel(
                NEW_ORDER_ALARM_CHANNEL_ID,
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
            manager.createNotificationChannel(newOrderAlarmChannel)

            // v4: قناتا الخدمة الأمامية للمنبّه (NewOrderAlarmService). تُنشأ
            // هنا أيضاً كي توجد القناة قبل أول إشعار حتى لو بدأت العملية من
            // مستقبِل FCM وليس من واجهة التطبيق.
            listOf(
                NewOrderAlarmService.CHANNEL_NEW_ORDER to
                    getString(R.string.new_order_channel_name),
                NewOrderAlarmService.CHANNEL_SOS to
                    getString(R.string.sos_channel_name),
            ).forEach { (id, name) ->
                val v4 = NotificationChannel(
                    id,
                    name,
                    NotificationManager.IMPORTANCE_MAX,
                ).apply {
                    description = getString(R.string.new_order_channel_description)
                    enableVibration(false)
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
                manager.createNotificationChannel(v4)
            }
        }
    }

    companion object {
        const val CHANNEL_ID = "mahwar_alerts"
        const val SOS_CHANNEL_ID = "mahwar_sos_v3"
        const val NEW_ORDER_CHANNEL_ID = "mahwar_new_order_v2"
        const val NEW_ORDER_ALARM_CHANNEL_ID = "mahwar_new_order_v3"
    }
}
