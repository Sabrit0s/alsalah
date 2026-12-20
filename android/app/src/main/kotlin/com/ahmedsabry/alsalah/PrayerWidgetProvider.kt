package com.ahmedsabry.alsalah

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.SystemClock
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * ويدجت "الصلاة الجاية" على الشاشة الرئيسية.
 *
 * التطبيق بيحفظ مواعيد الصلوات لكام يوم قدام (المفتاح "prayers": وقت|اسم|الساعة؛...)،
 * والويدجت بيختار أول صلاة لسه ما جاتش، وبيصحّي نفسه بعد معادها عشان يتحدث.
 * مفيش إنترنت ولا حساب على الويدجت: كله من اللي التطبيق حسبه.
 */
class PrayerWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val now = System.currentTimeMillis()
        var nextAt = 0L
        var label = "افتح التطبيق وحدّد موقعك"
        val raw = widgetData.getString("prayers", "") ?: ""
        for (item in raw.split(";")) {
            val p = item.split("|")
            if (p.size != 3) continue
            val at = p[0].toLongOrNull() ?: continue
            if (at > now) {
                nextAt = at
                label = "${p[1]}  ${p[2]}"
                break
            }
        }
        val hijri = widgetData.getString("hijri", "") ?: ""
        val city = widgetData.getString("city", "") ?: ""

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.prayer_widget).apply {
                setTextViewText(R.id.widget_title, if (city.isEmpty()) "الصلاة الجاية" else "الصلاة الجاية • $city")
                setTextViewText(R.id.widget_next, label)
                setTextViewText(R.id.widget_hijri, hijri)
                // عدّ تنازلي حي للصلاة الجاية، بيعدّ لوحده من غير ما التطبيق يشتغل.
                if (nextAt > 0 && Build.VERSION.SDK_INT >= 24) {
                    val format = widgetData.getString("countdown_format", null) ?: "باقي %s"
                    setChronometer(
                        R.id.widget_countdown,
                        SystemClock.elapsedRealtime() + (nextAt - now),
                        format,
                        true,
                    )
                    setChronometerCountDown(R.id.widget_countdown, true)
                    setViewVisibility(R.id.widget_countdown, View.VISIBLE)
                } else {
                    setViewVisibility(R.id.widget_countdown, View.GONE)
                }
                setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java),
                )
            }
            appWidgetManager.updateAppWidget(id, views)
        }

        if (nextAt > 0) scheduleRefresh(context, nextAt + 1_000)
    }

    /** يحدّث الويدجت بعد ما الصلاة الحالية تيجي، عشان يعرض اللي بعدها. */
    private fun scheduleRefresh(context: Context, at: Long) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val ids = AppWidgetManager.getInstance(context)
            .getAppWidgetIds(ComponentName(context, PrayerWidgetProvider::class.java))
        val intent = Intent(context, PrayerWidgetProvider::class.java).apply {
            action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
        val pending = PendingIntent.getBroadcast(context, 7001, intent, flags)
        if (Build.VERSION.SDK_INT >= 23) {
            manager.setAndAllowWhileIdle(AlarmManager.RTC, at, pending)
        } else {
            manager.set(AlarmManager.RTC, at, pending)
        }
    }
}
