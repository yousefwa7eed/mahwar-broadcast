package app.mahwar

import android.app.Activity
import android.content.Intent
import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

/**
 * جسر صغير بين الواجهة والخدمة الأصلية:
 *  - `start/stop`: الرنين يبدأ من Dart أيضاً (زر إعادة الرنين، أو فتح نافذة
 *    الواردة بعد إغلاقها) — الخدمة تعرف إن كانت ترنّ أصلاً فلا يتكرر الصوت.
 *  - `setShowOnLock`: شاشة الواردة تُظهر نفسها فوق شاشة القفل وتُشعل الشاشة،
 *    ثم تلغي ذلك عند مغادرتها كي لا يظهر التطبيق فوق القفل لاحقاً.
 *  - `getLaunchIntent` + EventChannel: نقر إشعار/إطلاق full-screen intent
 *    يفتح MainActivity ببيانات الطلب، فنوجّه من Dart إلى الشاشة الصحيحة.
 */
object AlarmBridge {
    private const val METHOD_CHANNEL = "app.mahwar/alarm"
    private const val EVENT_CHANNEL = "app.mahwar/alarm/events"

    private var initialIntent: Map<String, String>? = null
    private var pendingIntent: Map<String, String>? = null
    private var sink: EventChannel.EventSink? = null
    private var activityRef: WeakReference<Activity>? = null
    private var wiredMessenger: Any? = null

    /** يُستدعى من onCreate قبل super (شاشة الإقلاع الباردة من full-screen). */
    fun captureInitial(intent: Intent?) {
        initialIntent = parseAndConsume(intent)
    }

    fun attach(activity: Activity, engine: FlutterEngine) {
        activityRef = WeakReference(activity)
        val messenger = engine.dartExecutor.binaryMessenger
        // النشاط يُعاد إنشاؤه فوق محرّك مخزَّن؛ القنوات تُربط مرة واحدة لكل
        // محرّك وإلا استُبدل مستقبِل الدفق ومات الاشتراك القائم في Dart.
        if (wiredMessenger === messenger) return
        wiredMessenger = messenger

        MethodChannel(messenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getLaunchIntent" -> {
                    val value = initialIntent
                    initialIntent = null
                    result.success(value)
                }

                "start" -> {
                    val orderId = call.argument<String>("orderId").orEmpty()
                    val activity = activityRef?.get()
                    if (orderId.isEmpty() || activity == null) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    NewOrderAlarmService.start(
                        context = activity.applicationContext,
                        orderId = orderId,
                        title = call.argument<String>("title"),
                        body = call.argument<String>("body"),
                        isSos = call.argument<Boolean>("sos") ?: false,
                        userId = call.argument<String>("userId"),
                    )
                    result.success(null)
                }

                "stop" -> {
                    val orderId = call.argument<String>("orderId").orEmpty()
                    val activity = activityRef?.get()
                    if (orderId.isNotEmpty() && activity != null) {
                        NewOrderAlarmService.stop(
                            activity.applicationContext,
                            orderId,
                            call.argument<Boolean>("sos") ?: false,
                        )
                    }
                    result.success(null)
                }

                "setShowOnLock" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    activityRef?.get()?.let { applyShowOnLock(it, enabled) }
                    result.success(null)
                }

                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, EVENT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    sink = events
                    pendingIntent?.let {
                        events?.success(it)
                        pendingIntent = null
                    }
                }

                override fun onCancel(arguments: Any?) {
                    sink = null
                }
            },
        )
    }

    /** إطلاق جديد فوق نشاط حيّ (إشعار/Fsi أثناء تشغيل التطبيق). */
    fun deliver(intent: Intent?) {
        val parsed = parseAndConsume(intent) ?: return
        val events = sink
        android.util.Log.d("AlarmBridge", "deliver wired=${events != null} data=$parsed")
        if (events != null) events.success(parsed) else pendingIntent = parsed
    }

    fun applyShowOnLock(activity: Activity, enabled: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            activity.setShowWhenLocked(enabled)
            activity.setTurnScreenOn(enabled)
            return
        }
        val window = activity.window ?: return
        val flags = WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
            WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
        if (enabled) window.addFlags(flags) else window.clearFlags(flags)
    }

    private fun parseAndConsume(intent: Intent?): Map<String, String>? {
        if (intent == null) return null
        val orderId = intent.getStringExtra(NewOrderAlarmService.EXTRA_ALARM_ORDER_ID)
        if (orderId.isNullOrBlank()) return null
        val open = intent.getStringExtra(NewOrderAlarmService.EXTRA_OPEN)
            ?: NewOrderAlarmService.OPEN_INCOMING
        val userId = intent.getStringExtra(NewOrderAlarmService.EXTRA_ALARM_USER_ID).orEmpty()
        intent.removeExtra(NewOrderAlarmService.EXTRA_ALARM_ORDER_ID)
        intent.removeExtra(NewOrderAlarmService.EXTRA_OPEN)
        intent.removeExtra(NewOrderAlarmService.EXTRA_ALARM_USER_ID)
        return mapOf(
            "orderId" to orderId,
            "open" to open,
            "userId" to userId,
        )
    }
}
