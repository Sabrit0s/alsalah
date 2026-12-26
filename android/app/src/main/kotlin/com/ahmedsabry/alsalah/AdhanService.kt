package com.ahmedsabry.alsalah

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
import android.media.VolumeProvider
import android.media.session.MediaSession
import android.media.session.PlaybackState
import android.os.Build
import android.os.IBinder
import androidx.core.app.NotificationCompat

/**
 * بيشغّل الأذان كامل لحد آخره (زي المنبّه)، وبيقف لو:
 * - المستخدم داس على زرار الصوت (حتى والشاشة مقفولة)،
 * - أو داس "إيقاف الأذان" في الإشعار،
 * - أو جت مكالمة أو أي صوت تاني أخد الأولوية.
 * لو الموبايل صامت أو هزاز، مفيش صوت: إشعار واهتزاز بس.
 */
class AdhanService : Service() {
    private var player: MediaPlayer? = null
    private var session: MediaSession? = null
    private var focus: AudioFocusRequest? = null

    companion object {
        const val CHANNEL = "adhan_player"
        const val ACTION_STOP = "com.ahmedsabry.alsalah.ADHAN_STOP"
        private const val NOTIF_ID = 79_001

        /** الأذان شغال دلوقتي؟ (للتجربة على المحاكي.) */
        @Volatile
        var playing = false
            private set

        fun openApp(context: Context): PendingIntent {
            val i = context.packageManager.getLaunchIntentForPackage(context.packageName)
                ?: Intent(context, MainActivity::class.java)
            i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            return PendingIntent.getActivity(context, 79_002, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopAdhan()
            return START_NOT_STICKY
        }
        val title = intent?.getStringExtra("title") ?: "الأذان"
        val body = intent?.getStringExtra("body") ?: ""
        val file = intent?.getStringExtra("file")
        val stopLabel = intent?.getStringExtra("stop") ?: "إيقاف الأذان"
        val hint = intent?.getStringExtra("hint") ?: "دوسة على زرار الصوت توقف الأذان"
        startForegroundCompat(notification(title, body, stopLabel, hint))
        stopPlayer()
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        // ملف من موبايل المستخدم (مسار كامل جوه ملفات التطبيق)، أو تسجيل جوه التطبيق (res/raw).
        val path = if (file != null && file.startsWith("/") && java.io.File(file).canRead()) file else null
        val res = if (file == null || file.startsWith("/")) 0 else resources.getIdentifier(file, "raw", packageName)
        if (am.ringerMode != AudioManager.RINGER_MODE_NORMAL || (res == 0 && path == null)) {
            // صامت أو هزاز: الإشعار بيفضل، والخدمة تقفل.
            stopForegroundCompat(detach = true)
            stopSelf()
            return START_NOT_STICKY
        }
        try {
            play(res, path, am)
        } catch (_: Exception) {
            // ملف تالف أو صيغة مش مدعومة: الإشعار بيفضل، والخدمة تقفل.
            stopAdhan()
        }
        return START_NOT_STICKY
    }

    private fun play(res: Int, path: String?, am: AudioManager) {
        val attrs = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val f = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT)
                .setAudioAttributes(attrs)
                .setOnAudioFocusChangeListener { change ->
                    if (change == AudioManager.AUDIOFOCUS_LOSS || change == AudioManager.AUDIOFOCUS_LOSS_TRANSIENT) stopAdhan()
                }
                .build()
            focus = f
            am.requestAudioFocus(f)
        }
        val mp = MediaPlayer()
        mp.setAudioAttributes(attrs)
        if (path != null) {
            mp.setDataSource(path)
        } else {
            val afd = resources.openRawResourceFd(res)
            mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            afd.close()
        }
        mp.setOnCompletionListener { stopAdhan() }
        mp.setOnErrorListener { _, _, _ -> stopAdhan(); true }
        mp.prepare()
        mp.start()
        player = mp
        playing = true
        startVolumeKeys()
    }

    /** زراير الصوت بتروح للـ session دي وقت الأذان، فأي دوسة بتوقفه. */
    private fun startVolumeKeys() {
        val s = MediaSession(this, "AlSalahAdhan")
        s.setPlaybackToRemote(object : VolumeProvider(VOLUME_CONTROL_RELATIVE, 10, 5) {
            override fun onAdjustVolume(direction: Int) {
                stopAdhan()
            }
        })
        s.setPlaybackState(
            PlaybackState.Builder()
                .setState(PlaybackState.STATE_PLAYING, 0, 1f)
                .setActions(PlaybackState.ACTION_STOP or PlaybackState.ACTION_PAUSE)
                .build()
        )
        s.setCallback(object : MediaSession.Callback() {
            override fun onStop() = stopAdhan()
            override fun onPause() = stopAdhan()
        })
        s.isActive = true
        session = s
    }

    private fun notification(title: String, body: String, stopLabel: String, hint: String): android.app.Notification {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && nm.getNotificationChannel(CHANNEL) == null) {
            val c = NotificationChannel(CHANNEL, "الأذان الكامل", NotificationManager.IMPORTANCE_HIGH)
            c.description = "الأذان بيشتغل كامل، ويقف بزرار الصوت أو زرار الإيقاف"
            c.setSound(null, null)
            c.enableVibration(true)
            nm.createNotificationChannel(c)
        }
        val stop = PendingIntent.getService(
            this, 79_003,
            Intent(this, AdhanService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        return NotificationCompat.Builder(this, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_notify)
            .setContentTitle(title)
            .setContentText(body)
            .setSubText(hint)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(openApp(this))
            .setDeleteIntent(stop)
            .addAction(0, stopLabel, stop)
            .setAutoCancel(true)
            .build()
    }

    private fun startForegroundCompat(n: android.app.Notification) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIF_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
        } else {
            startForeground(NOTIF_ID, n)
        }
    }

    private fun stopForegroundCompat(detach: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(if (detach) STOP_FOREGROUND_DETACH else STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(!detach)
        }
    }

    private fun stopPlayer() {
        playing = false
        player?.run {
            try { if (isPlaying) stop() } catch (_: Exception) {}
            release()
        }
        player = null
        session?.run { isActive = false; release() }
        session = null
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) focus?.let { am.abandonAudioFocusRequest(it) }
        focus = null
    }

    /** الإشعار بيفضل (الصلاة دخلت)، بس الصوت يقف. */
    private fun stopAdhan() {
        stopPlayer()
        stopForegroundCompat(detach = true)
        stopSelf()
    }

    override fun onDestroy() {
        stopPlayer()
        super.onDestroy()
    }
}
