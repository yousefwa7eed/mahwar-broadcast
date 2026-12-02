package app.mahwar

import android.content.Context
import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache

class MainActivity : FlutterActivity() {

    /**
     * يعيد محرك Flutter واحداً قابلاً لإعادة الاستخدام بدل إنشاء محرك جديد مع كل
     * نشاط: يُنشأ المحرك ويُخزَّن في FlutterEngineCache عند أول عملية تشغيل،
     * فإذا أُعيد إنشاء النشاط (إعدادات «Don't keep activities»/ضغط الذاكرة)
     * يظل المحرك وisolate دارت حيَّين وتُحفظ حالة التنقل والنماذج دون إعادة
     * تشغيل بارد إلى شاشة البداية.
     */
    override fun provideFlutterEngine(context: Context): FlutterEngine {
        val engineCache = FlutterEngineCache.getInstance()
        engineCache.get(CACHE_ENGINE_ID)?.let { return it }

        // FlutterEngine(context) يسجّل المكونات الإضافية تلقائياً عند الإنشاء
        // (automaticallyRegisterPlugins=true)، وconfigureFlutterEngine يتخطّى
        // التسجيل للمحركات المقدَّمة من المضيف — فلا يتكرر التسجيل.
        val engine = FlutterEngine(context.applicationContext)
        engineCache.put(CACHE_ENGINE_ID, engine)
        return engine
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // قنوات المنبّه تُسجَّل هنا (محرّك مقدَّم من المضيف لا يمرّ على
        // GeneratedPluginRegistrant، لكن قنواتنا المحلية تُربط يدوياً).
        AlarmBridge.attach(this, flutterEngine)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        // إطلاق بارد من full-screen intent: نلتقط بيانات الطلب قبل super كي
        // يجدها Dart جاهزة عند أول سؤال، ولا نُعيد التقاطها عند إعادة إنشاء
        // النشاط (دوران الشاشة) لأنها استُهلكت.
        val alarmLaunch =
            savedInstanceState == null && intent?.hasExtra(NewOrderAlarmService.EXTRA_ALARM_ORDER_ID) == true
        if (savedInstanceState == null) {
            AlarmBridge.captureInitial(intent)
        }
        super.onCreate(savedInstanceState)
        if (alarmLaunch) {
            // فوق شاشة القفل مثل نافذة مكالمة؛ تُلغى من Dart عند مغادرة الشاشة.
            AlarmBridge.applyShowOnLock(this, true)
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        android.util.Log.d(
            "AlarmBridge",
            "onNewIntent action=${intent.action} extras=${intent.extras?.keySet()}",
        )
        if (intent.hasExtra(NewOrderAlarmService.EXTRA_ALARM_ORDER_ID)) {
            AlarmBridge.applyShowOnLock(this, true)
            AlarmBridge.deliver(intent)
        }
    }

    companion object {
        private const val CACHE_ENGINE_ID = "main_engine"
    }
}
