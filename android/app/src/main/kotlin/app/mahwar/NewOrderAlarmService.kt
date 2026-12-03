package app.mahwar

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.os.VibrationEffect
import android.os.Vibrator
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import java.io.File

/**
 * منبّه الطلب الجديد الحقيقي — خدمة أمامية (Foreground Service) تعمل بنفس
 * طريقة تطبيقات المكالمات والمنبّهات:
 *
 *  - الصوت لا يأتي من Dart ولا من نغمة إشعار لمرة واحدة: `MediaPlayer` في
 *    العملية نفسها يعيد تشغيل `res/raw/mahwar_alarm.wav` في حلقة على مسار
 *    `AudioAttributes.USAGE_ALARM` (مسار المنبّه، لا يخضع لكتم الإشعارات).
 *  - `PARTIAL_WAKE_LOCK` + نوع الخدمة mediaPlayback يمنعان النظام من قتل
 *    الصوت أثناء قفل الشاشة أو النوم العميق.
 *  - الإشعار `ongoing` ويحمل full-screen intent (نافذة الواردة) وزرّي
 *    «تفاصيل الطلب» و«إغلاق المنبّه». أندرويد 14+ يحتاج إذن الشاشة الكاملة؛
 *    إن رُفض يبقى الرنين قائماً وإشعار الرأس ظاهراً.
 *  - ينتهي وحده بعد 5 دقائق (130 ثانية للنجدة)، والإعادة التالية من الخادم
 *    تعيد تشغيله ما دام الطلب بانتظار ردّ المزوّد.
 *
 * سبب وجوده أصلياً: أي مؤقّت أو مشغّل صوت داخل Dart يتوقف/يُقتل مع التطبيق،
 * ونغمة قناة الإشعار تُشغَّل مرة واحدة فقط وقد تقطعها بعض الشركات المصنعة.
 * هذه الخدمة هي الضمانة الوحيدة التي تعمل والتطبيق مقفل أو مقتول.
 */
class NewOrderAlarmService : Service() {

    private data class Ring(
        val isSos: Boolean,
        val title: String,
        val body: String,
        val userId: String,
    )

    private val handler = Handler(Looper.getMainLooper())
    private val rings = LinkedHashMap<String, Ring>()
    private val stopRunnables = HashMap<String, Runnable>()

    private var player: MediaPlayer? = null
    private var vibrator: Vibrator? = null
    private var wakeLock: PowerManager.WakeLock? = null
    private var focusRequest: AudioFocusRequest? = null
    private var isForeground = false

    private val alarmAttributes: AudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ALARM)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            val orderId = intent.getStringExtra(EXTRA_ORDER_ID).orEmpty()
            if (orderId.isNotEmpty()) removeRing(orderId)
            if (rings.isEmpty()) stopEverything()
            return START_NOT_STICKY
        }

        val orderId = intent?.getStringExtra(EXTRA_ORDER_ID).orEmpty()
        if (orderId.isEmpty()) {
            stopEverything()
            return START_NOT_STICKY
        }
        addRing(orderId, intent!!)
        ensureForeground()
        startRinging()
        return START_NOT_STICKY
    }

    private fun addRing(orderId: String, intent: Intent) {
        if (rings.containsKey(orderId)) {
            updateNotification()
            return
        }
        val isSos = intent.getBooleanExtra(EXTRA_SOS, false)
        rings[orderId] = Ring(
            isSos = isSos,
            title = intent.getStringExtra(EXTRA_TITLE).orEmpty(),
            body = intent.getStringExtra(EXTRA_BODY).orEmpty(),
            userId = intent.getStringExtra(EXTRA_USER_ID).orEmpty(),
        )
        val timeout = if (isSos) SOS_MAX_MS else ORDER_MAX_MS
        val stop = Runnable {
            removeRing(orderId)
            if (rings.isEmpty()) stopEverything()
        }
        stopRunnables[orderId] = stop
        handler.postDelayed(stop, timeout)
        updateNotification()
    }

    private fun removeRing(orderId: String) {
        rings.remove(orderId)
        stopRunnables.remove(orderId)?.let { handler.removeCallbacks(it) }
        if (rings.isEmpty()) stopEverything() else updateNotification()
    }

    // ---------------------------------------------------------------------
    // الإشعار (يُبنى أصلياً: full-screen intent + زرّان)
    // ---------------------------------------------------------------------

    private fun ensureForeground() {
        createChannels()
        val notification = buildNotification()
        if (isForeground) {
            getSystemService(NotificationManager::class.java).notify(NOTIFICATION_ID, notification)
            return
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
        isForeground = true
    }

    private fun updateNotification() {
        if (!isForeground) return
        try {
            getSystemService(NotificationManager::class.java)
                .notify(NOTIFICATION_ID, buildNotification())
        } catch (t: Throwable) {
            Log.w(TAG, "notify failed", t)
        }
    }

    private fun buildNotification(): Notification {
        // الإشعار يخصّ أول طلب وصل (الأقدم) حتى لا تقفز النافذة بين الطلبات
        // إذا وصل أكثر من طلب قبل الردّ.
        val primaryId = rings.keys.firstOrNull().orEmpty()
        val primary = rings[primaryId]
        val isSos = primary?.isSos == true
        val title = primary?.title?.takeIf { it.isNotBlank() }
            ?: getString(if (isSos) R.string.sos_channel_name else R.string.new_order_channel_name)
        val body = primary?.body.orEmpty()
        val userId = primary?.userId.orEmpty()
        val open = if (isSos) OPEN_SOS else OPEN_INCOMING
        val contentIntent = openIntent(primaryId, open, userId)
        val channel = if (isSos) CHANNEL_SOS else CHANNEL_NEW_ORDER

        val builder = NotificationCompat.Builder(this, channel)
            .setSmallIcon(R.drawable.ic_stat_mahwar)
            .setColor(ContextCompat.getColor(this, R.color.notification_accent))
            .setContentTitle(title)
            .setContentText(body.ifBlank { getString(R.string.new_order_channel_name) })
            .setStyle(NotificationCompat.BigTextStyle().bigText(body.ifBlank { title }))
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_CALL)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setAutoCancel(false)
            .setOnlyAlertOnce(true)
            .setShowWhen(false)
            .setContentIntent(contentIntent)
            .setFullScreenIntent(contentIntent, true)

        if (primaryId.isNotEmpty()) {
            builder.addAction(
                0,
                getString(R.string.alarm_action_details),
                openIntent(primaryId, if (isSos) OPEN_SOS else OPEN_QUOTE, userId),
            )
            builder.addAction(
                0,
                getString(R.string.alarm_action_stop),
                stopIntent(primaryId, isSos),
            )
        }
        return builder.build()
    }

    private fun openIntent(orderId: String, open: String, userId: String): PendingIntent {
        val intent = Intent(this, MainActivity::class.java).apply {
            action = "app.mahwar.alarm.OPEN"
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
            putExtra(EXTRA_ALARM_ORDER_ID, orderId)
            putExtra(EXTRA_OPEN, open)
            putExtra(EXTRA_ALARM_USER_ID, userId)
        }
        return PendingIntent.getActivity(
            this,
            orderId.hashCode() * 31 + open.hashCode(),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun stopIntent(orderId: String, isSos: Boolean): PendingIntent {
        val intent = Intent(this, NewOrderAlarmService::class.java).apply {
            action = ACTION_STOP
            putExtra(EXTRA_ORDER_ID, orderId)
            putExtra(EXTRA_SOS, isSos)
        }
        return PendingIntent.getService(
            this,
            orderId.hashCode() * 37 + 7,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    private fun createChannels() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val sound = android.net.Uri.parse("android.resource://$packageName/raw/mahwar_alarm")
        listOf(
            CHANNEL_NEW_ORDER to getString(R.string.new_order_channel_name),
            CHANNEL_SOS to getString(R.string.sos_channel_name),
        ).forEach { (id, name) ->
            val channel = NotificationChannel(
                id,
                name,
                NotificationManager.IMPORTANCE_MAX,
            ).apply {
                setSound(sound, alarmAttributes)
                // الاهتزاز المتكرر يشغّله Vibrator هنا (قناة الإشعار تهتز مرة).
                enableVibration(false)
                setShowBadge(true)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            }
            manager.createNotificationChannel(channel)
        }
    }

    // ---------------------------------------------------------------------
    // الرنين: صوت + اهتزاز + إبقاء المعالج صاحياً
    // ---------------------------------------------------------------------

    private fun startRinging() {
        acquireWakeLock()
        startVibration()
        requestAudioFocus()
        if (player != null) return
        try {
            val mp = MediaPlayer()
            mp.setAudioAttributes(alarmAttributes)
            mp.setWakeMode(applicationContext, PowerManager.PARTIAL_WAKE_LOCK)
            mp.setDataSource(alarmSoundFile().absolutePath)
            mp.isLooping = true
            mp.setOnErrorListener { _, what, extra ->
                Log.e(TAG, "MediaPlayer error what=$what extra=$extra")
                true
            }
            mp.prepare()
            mp.start()
            player = mp
        } catch (t: Throwable) {
            // الصوت الثانوي (نغمة القناة) سبق تشغيله مع الإشعار؛ لا نُسقط الخدمة.
            Log.e(TAG, "siren start failed", t)
            try {
                player?.release()
            } catch (_: Throwable) {
            }
            player = null
        }
    }

    private fun stopRinging() {
        releaseAudioFocus()
        try {
            vibrator?.cancel()
        } catch (_: Throwable) {
        }
        try {
            player?.let {
                if (it.isPlaying) it.stop()
                it.release()
            }
        } catch (_: Throwable) {
        }
        player = null
        releaseWakeLock()
    }

    private fun alarmSoundFile(): File {
        val file = File(cacheDir, "mahwar_alarm.wav")
        if (file.exists() && file.length() > 0L) return file
        resources.openRawResource(R.raw.mahwar_alarm).use { input ->
            file.outputStream().use { output -> input.copyTo(output) }
        }
        return file
    }

    private fun startVibration() {
        val v = getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator ?: return
        vibrator = v
        val pattern = longArrayOf(0, 700, 300, 700, 300, 700, 900)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                v.vibrate(VibrationEffect.createWaveform(pattern, 0))
            } else {
                @Suppress("DEPRECATION")
                v.vibrate(pattern, 0)
            }
        } catch (t: Throwable) {
            Log.w(TAG, "vibration failed", t)
        }
    }

    private fun acquireWakeLock() {
        if (wakeLock?.isHeld == true) return
        try {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "mahwar:new_order_alarm")
                .apply {
                    setReferenceCounted(false)
                    acquire((ORDER_MAX_MS + 30_000L))
                }
        } catch (t: Throwable) {
            Log.w(TAG, "wakelock failed", t)
        }
    }

    private fun releaseWakeLock() {
        try {
            if (wakeLock?.isHeld == true) wakeLock?.release()
        } catch (_: Throwable) {
        }
        wakeLock = null
    }

    private fun requestAudioFocus() {
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                if (focusRequest != null) return
                val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                    .setAudioAttributes(alarmAttributes)
                    .setWillPauseWhenDucked(true)
                    .setOnAudioFocusChangeListener { }
                    .build()
                focusRequest = request
                am.requestAudioFocus(request)
            } else {
                @Suppress("DEPRECATION")
                am.requestAudioFocus(
                    { },
                    AudioManager.STREAM_ALARM,
                    AudioManager.AUDIOFOCUS_GAIN_TRANSIENT,
                )
            }
        } catch (t: Throwable) {
            Log.w(TAG, "audio focus failed", t)
        }
    }

    private fun releaseAudioFocus() {
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                focusRequest?.let { am.abandonAudioFocusRequest(it) }
            } else {
                @Suppress("DEPRECATION")
                am.abandonAudioFocus { }
            }
        } catch (_: Throwable) {
        }
        focusRequest = null
    }

    private fun stopEverything() {
        handler.removeCallbacksAndMessages(null)
        stopRunnables.clear()
        rings.clear()
        stopRinging()
        if (isForeground) {
            try {
                stopForeground(STOP_FOREGROUND_REMOVE)
            } catch (_: Throwable) {
            }
        }
        isForeground = false
        stopSelf()
    }

    override fun onDestroy() {
        stopRinging()
        super.onDestroy()
    }

    companion object {
        private const val TAG = "MahwarAlarm"

        /** قناتا المنبّه v4: معرّف جديد مقصود (لا تحديث لـv2/v3 المجمّدة على
         * أجهزة المزوّدين بعد التجارب السابقة). راجع MahwarApplication.kt. */
        const val CHANNEL_NEW_ORDER = "mahwar_new_order_v4"
        const val CHANNEL_SOS = "mahwar_sos_v4"

        const val ACTION_START = "app.mahwar.alarm.START"
        const val ACTION_STOP = "app.mahwar.alarm.STOP"

        const val EXTRA_ORDER_ID = "order_id"
        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
        const val EXTRA_SOS = "sos"
        const val EXTRA_USER_ID = "user_id"

        const val EXTRA_ALARM_ORDER_ID = "mahwar_alarm_order_id"
        const val EXTRA_ALARM_USER_ID = "mahwar_alarm_user_id"
        const val EXTRA_OPEN = "mahwar_alarm_open"

        const val OPEN_INCOMING = "incoming"
        const val OPEN_QUOTE = "quote"
        const val OPEN_SOS = "sos_incoming"

        /** معرّف ثابت لخدمة واحدة تعرض أول طلب نشط. */
        private const val NOTIFICATION_ID = 0x4D48574E

        private const val ORDER_MAX_MS = 5 * 60 * 1000L
        private const val SOS_MAX_MS = 130 * 1000L

        /** `false` عندما يرفض النظام بدء الخدمة (قيود خلفية) — عندها فقط
         *  يُسمح لإشعار Dart البديل بالعمل، فمنع الاثنين يعني منبّهاً صامتاً. */
        fun start(
            context: Context,
            orderId: String,
            title: String?,
            body: String?,
            isSos: Boolean,
            userId: String?,
        ): Boolean {
            val intent = Intent(context, NewOrderAlarmService::class.java).apply {
                action = ACTION_START
                putExtra(EXTRA_ORDER_ID, orderId)
                putExtra(EXTRA_TITLE, title.orEmpty())
                putExtra(EXTRA_BODY, body.orEmpty())
                putExtra(EXTRA_SOS, isSos)
                putExtra(EXTRA_USER_ID, userId.orEmpty())
            }
            return try {
                // FCM عالي الأولوية يمنح الإعفاء المطلوب لبدء خدمة أمامية من
                // الخلفية (أندرويد 12+).
                ContextCompat.startForegroundService(context, intent)
                true
            } catch (t: Throwable) {
                Log.e(TAG, "start service failed", t)
                false
            }
        }

        fun stop(context: Context, orderId: String, isSos: Boolean) {
            val intent = Intent(context, NewOrderAlarmService::class.java).apply {
                action = ACTION_STOP
                putExtra(EXTRA_ORDER_ID, orderId)
                putExtra(EXTRA_SOS, isSos)
            }
            try {
                context.startService(intent)
            } catch (t: Throwable) {
                // بدء خدمة من الخلفية ممنوع في بعض الحالات؛ الإيقاف الكامل بديل
                // آمن (لا يترك صوتاً يعمل بلا شاشة تُسيطر عليه).
                Log.w(TAG, "stop via startService failed, forcing stop", t)
                try {
                    context.stopService(Intent(context, NewOrderAlarmService::class.java))
                } catch (_: Throwable) {
                }
            }
        }
    }
}
