package com.ahmedsabry.alsalah

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject

/**
 * مواعيد الأذان الكامل. التطبيق (Dart) بيبعت المواعيد هنا، وهنا بتتسجّل
 * كمنبّهات في AlarmManager وبتتحفظ عشان ترجع بعد ما الموبايل يعيد التشغيل.
 * وقت الأذان [AdhanReceiver] بيشغّل [AdhanService] اللي بيشغّل الأذان كامل.
 */
object AdhanAlarms {
    private const val PREFS = "alsalah_adhan"
    private const val KEY = "alarms"

    fun scheduleAll(context: Context, items: List<Map<String, Any?>>) {
        cancelAll(context)
        val arr = JSONArray()
        for (m in items) {
            arr.put(JSONObject().apply {
                put("id", (m["id"] as Number).toInt())
                put("at", (m["at"] as Number).toLong())
                put("title", m["title"] as String)
                put("body", m["body"] as String)
                put("file", m["file"] as String)
                put("stop", m["stop"] as? String ?: "إيقاف الأذان")
                put("hint", m["hint"] as? String ?: "دوسة على زرار الصوت توقف الأذان")
            })
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, arr.toString()).apply()
        restore(context)
    }

    /** بيسجّل المواعيد المحفوظة (اللي لسه ما جاتش) في AlarmManager. */
    fun restore(context: Context) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val now = System.currentTimeMillis()
        for (o in saved(context)) {
            val at = o.getLong("at")
            if (at <= now) continue
            val pi = pending(context, o)
            val exact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()
            if (exact) {
                am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            } else {
                am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            }
        }
    }

    fun cancelAll(context: Context) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (o in saved(context)) am.cancel(pending(context, o))
    }

    private fun saved(context: Context): List<JSONObject> {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null) ?: return emptyList()
        return try {
            val arr = JSONArray(raw)
            (0 until arr.length()).map { arr.getJSONObject(it) }
        } catch (_: Exception) {
            emptyList()
        }
    }

    private fun pending(context: Context, o: JSONObject): PendingIntent {
        val i = Intent(context, AdhanReceiver::class.java).apply {
            action = "com.ahmedsabry.alsalah.ADHAN"
            putExtra("id", o.getInt("id"))
            putExtra("title", o.getString("title"))
            putExtra("body", o.getString("body"))
            putExtra("file", o.getString("file"))
            putExtra("stop", o.optString("stop", "إيقاف الأذان"))
            putExtra("hint", o.optString("hint", "دوسة على زرار الصوت توقف الأذان"))
        }
        return PendingIntent.getBroadcast(
            context,
            70_000 + o.getInt("id"),
            i,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    /** لو أندرويد ما سمحش نشغّل الأذان كامل: إشعار عادي بصوت الأذان (زي الأول). */
    fun fallbackNotify(context: Context, id: Int, title: String, body: String, file: String) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        // ملف من الموبايل مينفعش يبقى صوت إشعار، فبنستخدم صوت الإشعار العادي.
        val custom = file.startsWith("/")
        val channel = if (custom) "adhan_fallback_custom" else "adhan_fallback_$file"
        val res = if (custom) 0 else context.resources.getIdentifier(file, "raw", context.packageName)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && nm.getNotificationChannel(channel) == null) {
            val c = NotificationChannel(channel, "الأذان", NotificationManager.IMPORTANCE_HIGH)
            if (res != 0) {
                val uri = Uri.parse("${ContentResolver.SCHEME_ANDROID_RESOURCE}://${context.packageName}/$res")
                c.setSound(uri, AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_NOTIFICATION).build())
            }
            nm.createNotificationChannel(c)
        }
        val n = NotificationCompat.Builder(context, channel)
            .setSmallIcon(R.drawable.ic_stat_notify)
            .setContentTitle(title)
            .setContentText(body)
            .setAutoCancel(true)
            .setContentIntent(AdhanService.openApp(context))
            .build()
        nm.notify(80_000 + id, n)
    }
}

/** وقت الأذان. */
class AdhanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra("id", 0)
        val title = intent.getStringExtra("title") ?: return
        val body = intent.getStringExtra("body") ?: ""
        val file = intent.getStringExtra("file") ?: return
        val svc = Intent(context, AdhanService::class.java).apply {
            putExtra("id", id)
            putExtra("title", title)
            putExtra("body", body)
            putExtra("file", file)
            putExtra("stop", intent.getStringExtra("stop"))
            putExtra("hint", intent.getStringExtra("hint"))
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(svc)
            } else {
                context.startService(svc)
            }
        } catch (_: Exception) {
            AdhanAlarms.fallbackNotify(context, id, title, body, file)
        }
    }
}

/** بعد إعادة تشغيل الموبايل أو تحديث التطبيق: نرجّع المواعيد. */
class AdhanBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        AdhanAlarms.restore(context)
    }
}
