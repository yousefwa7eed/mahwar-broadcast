package app.mahwar

import android.content.Context
import android.content.Intent
import android.util.Log
import io.flutter.plugins.firebase.messaging.FlutterFirebaseMessagingReceiver

/**
 * مستقبل FCM الأصلي: ننفّذ المنبّه **قبل** `super` حتى يبدأ الرنين في نفس
 * لحظة وصول الرسالة، بلا انتظار ولادة محرك Flutter الخلفي (الذي قد يتأخر أو
 * يُقتل على بعض أجهزة الشركات المصنعة). ثم نُمرّر الرسالة إلى FlutterFire كما
 * هي ليستمر `onMessage`/معالج الخلفية في العمل لباقي أنواع الإشعارات.
 *
 * لماذا هنا وليس في خدمة FirebaseMessagingService؟ لأن FlutterFire يلتقط
 * البثّ في هذا المستقبل مباشرة (خدمة FirebaseMessagingService لديه فارغة)،
 * وهذا الملف هو أول كود يملكه التطبيق قبل أي Dart.
 */
class MahwarMessagingReceiver : FlutterFirebaseMessagingReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            intent.extras?.let { AlarmIntake.onPush(context, it) }
        } catch (t: Throwable) {
            Log.e("MahwarAlarm", "native intake failed", t)
        }
        super.onReceive(context, intent)
    }
}
