package com.ahmedsabry.alsalah

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import android.support.v4.media.MediaBrowserCompat
import android.support.v4.media.session.MediaControllerCompat
import android.support.v4.media.session.PlaybackStateCompat
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * ويدجت التلاوة على الشاشة الرئيسية: اسم السورة والشيخ، وأزرار
 * الآية السابقة والتشغيل/الإيقاف والآية التالية.
 *
 * التطبيق بيحفظ حالة التلاوة (rec_active, rec_title, rec_sub, rec_playing).
 * الأزرار بتكلم جلسة الصوت بتاعة التطبيق (AudioService) مباشرة عن طريق
 * MediaBrowser، فالتحكم بيشتغل من غير ما التطبيق يتفتح. لو مفيش تلاوة شغالة،
 * الضغط بيفتح شاشة التلاوة في التطبيق.
 */
class RecitationWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val active = widgetData.getBoolean("rec_active", false)
        val playing = widgetData.getBoolean("rec_playing", false)
        val title = widgetData.getString("rec_title", null)
        val sub = widgetData.getString("rec_sub", null)
        val idle = widgetData.getString("rec_idle", null) ?: "اضغط هنا واختار تلاوة"
        val idleTitle = widgetData.getString("rec_idle_title", null) ?: "التلاوة"

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.recitation_widget).apply {
                setTextViewText(R.id.rec_title, if (active && title != null) title else idleTitle)
                setTextViewText(R.id.rec_sub, if (active && sub != null) sub else idle)
                setImageViewResource(
                    R.id.rec_play,
                    if (active && playing) R.drawable.ic_widget_pause else R.drawable.ic_widget_play,
                )
                val openPlayer = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("alsalah://player"),
                )
                setOnClickPendingIntent(R.id.rec_root, openPlayer)
                if (active) {
                    setOnClickPendingIntent(R.id.rec_prev, control(context, ACTION_PREV))
                    setOnClickPendingIntent(R.id.rec_play, control(context, ACTION_TOGGLE))
                    setOnClickPendingIntent(R.id.rec_next, control(context, ACTION_NEXT))
                } else {
                    setOnClickPendingIntent(R.id.rec_prev, openPlayer)
                    setOnClickPendingIntent(R.id.rec_play, openPlayer)
                    setOnClickPendingIntent(R.id.rec_next, openPlayer)
                }
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            ACTION_PREV, ACTION_TOGGLE, ACTION_NEXT -> sendToPlayer(context, intent.action!!)
            else -> super.onReceive(context, intent)
        }
    }

    private fun control(context: Context, action: String): PendingIntent {
        val intent = Intent(context, RecitationWidgetProvider::class.java).setAction(action)
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(context, action.hashCode(), intent, flags)
    }

    /** بيوصل لجلسة الصوت ويبعتلها الأمر، وبعدين يقفل الاتصال. */
    private fun sendToPlayer(context: Context, action: String) {
        val pending = goAsync()
        val app = context.applicationContext
        var browser: MediaBrowserCompat? = null
        var done = false
        fun finish() {
            if (done) return
            done = true
            try {
                browser?.disconnect()
            } catch (_: Exception) {
            }
            pending.finish()
        }
        browser = MediaBrowserCompat(
            app,
            ComponentName(app, "com.ryanheise.audioservice.AudioService"),
            object : MediaBrowserCompat.ConnectionCallback() {
                override fun onConnected() {
                    try {
                        val controller = MediaControllerCompat(app, browser!!.sessionToken)
                        val state = controller.playbackState?.state ?: PlaybackStateCompat.STATE_NONE
                        val hasSession = controller.metadata != null &&
                            state != PlaybackStateCompat.STATE_NONE &&
                            state != PlaybackStateCompat.STATE_STOPPED &&
                            state != PlaybackStateCompat.STATE_ERROR
                        if (!hasSession) {
                            markIdle(app)
                        } else {
                            val c = controller.transportControls
                            when (action) {
                                ACTION_PREV -> c.skipToPrevious()
                                ACTION_NEXT -> c.skipToNext()
                                else -> if (state == PlaybackStateCompat.STATE_PLAYING ||
                                    state == PlaybackStateCompat.STATE_BUFFERING
                                ) c.pause() else c.play()
                            }
                        }
                    } catch (_: Exception) {
                        markIdle(app)
                    }
                    finish()
                }

                override fun onConnectionFailed() {
                    markIdle(app)
                    finish()
                }

                override fun onConnectionSuspended() {
                    finish()
                }
            },
            null,
        )
        try {
            browser.connect()
        } catch (_: Exception) {
            markIdle(app)
            finish()
        }
    }

    /** التطبيق اتقفل والتلاوة وقفت: الويدجت يرجع يفتح التطبيق بدل التحكم. */
    private fun markIdle(context: Context) {
        HomeWidgetPlugin.getData(context).edit()
            .putBoolean("rec_active", false)
            .putBoolean("rec_playing", false)
            .apply()
        val manager = AppWidgetManager.getInstance(context)
        val ids = manager.getAppWidgetIds(ComponentName(context, RecitationWidgetProvider::class.java))
        onUpdate(context, manager, ids, HomeWidgetPlugin.getData(context))
    }

    companion object {
        const val ACTION_PREV = "com.ahmedsabry.alsalah.recitation.PREV"
        const val ACTION_TOGGLE = "com.ahmedsabry.alsalah.recitation.TOGGLE"
        const val ACTION_NEXT = "com.ahmedsabry.alsalah.recitation.NEXT"
    }
}
