package com.example.mahwar

import android.app.Application
import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build

/**
 * ينشئ قناتين للإشعارات عند بدء العملية (حتى لو كان الاستدعاء من FCM والتطبيق
 * مغلق)، فلا حاجة لأي كود Dart قبل أول إشعار:
 *
 *  - CHANNEL_ID ("mahwar_alerts"): القناة العامة لكل الإشعارات.
 *  - SOS_CHANNEL_ID ("mahwar_sos"): نداء النجدة الفوري — أقصى أهمية واهتزاز
 *    متكرر ليعمل كالمنبّه حتى يستجيب المزوّد. نغمة النظام الافتراضية هي
 *    المستخدمة (لا نغمة مخصّصة داخل التطبيق).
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
            }
            manager.createNotificationChannel(sosChannel)
        }
    }

    companion object {
        const val CHANNEL_ID = "mahwar_alerts"
        const val SOS_CHANNEL_ID = "mahwar_sos"
    }
}
