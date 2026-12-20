package com.ahmedsabry.alsalah

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.net.Uri
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * ويدجت "آية وذكر".
 *
 * التطبيق بيحفظ صفوف بأوقاتها (aw_ayat و aw_dhikr) من نفس قوايم التذكيرات،
 * والويدجت بيعرض آخر صف وقته جه، وبيصحّي نفسه على وقت الصف اللي بعده.
 * زرار "ذكر تاني" بيلف على الأذكار المختارة من غير ما التطبيق يتفتح.
 * النصوص زي ما التطبيق بعتها بالظبط، والويدجت ما بيغيرش فيها حاجة.
 */
class AyahDhikrWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val now = System.currentTimeMillis()
        val ayat = rows(widgetData.getString("aw_ayat", ""))
        val dhikr = rows(widgetData.getString("aw_dhikr", ""))
        val phrases = rows(widgetData.getString("aw_phrases", ""))
        val ayah = current(ayat, now)
        val base = current(dhikr, now)

        // "ذكر تاني": بنزوّد على الذكر الحالي، والزيادة بتتصفّر لما ييجي ذكر جديد.
        val baseKey = base?.getOrNull(0) ?: ""
        val shift = if (widgetData.getString(KEY_SHIFT_BASE, "") == baseKey) {
            widgetData.getInt(KEY_SHIFT, 0)
        } else {
            0
        }
        var dhikrIndex = base?.getOrNull(2) ?: phrases.firstOrNull()?.getOrNull(0) ?: ""
        var dhikrText = base?.getOrNull(1) ?: phrases.firstOrNull()?.getOrNull(1) ?: ""
        if (shift > 0 && phrases.isNotEmpty()) {
            val at = phrases.indexOfFirst { it.getOrNull(0) == dhikrIndex }.coerceAtLeast(0)
            val p = phrases[(at + shift) % phrases.size]
            dhikrIndex = p.getOrNull(0) ?: dhikrIndex
            dhikrText = p.getOrNull(1) ?: dhikrText
        }

        val empty = widgetData.getString("aw_empty", null)
        val dhikrTitle = widgetData.getString("aw_dhikr_title", null) ?: "اذكر الله"
        val more = widgetData.getString("aw_more", null) ?: "ذكر تاني"

        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.ayah_dhikr_widget).apply {
                if (ayah != null && ayah.size >= 4) {
                    setTextViewText(R.id.aw_ayah_title, ayah[1])
                    setViewVisibility(R.id.aw_ayah_title, View.VISIBLE)
                    setTextViewText(R.id.aw_ayah, ayah[2])
                    setOnClickPendingIntent(
                        R.id.aw_ayah_box,
                        launch(context, "alsalah://aya/${ayah[3]}"),
                    )
                } else {
                    setViewVisibility(R.id.aw_ayah_title, View.GONE)
                    if (empty != null) setTextViewText(R.id.aw_ayah, empty)
                    setOnClickPendingIntent(R.id.aw_ayah_box, launch(context, null))
                }
                setTextViewText(R.id.aw_dhikr_title, dhikrTitle)
                if (dhikrText.isNotEmpty()) setTextViewText(R.id.aw_dhikr, dhikrText)
                setOnClickPendingIntent(
                    R.id.aw_dhikr_box,
                    launch(context, if (dhikrIndex.isEmpty()) null else "alsalah://tasbih/$dhikrIndex"),
                )
                setContentDescription(R.id.aw_more, more)
                setOnClickPendingIntent(R.id.aw_more, nextDhikr(context))
            }
            appWidgetManager.updateAppWidget(id, views)
        }

        val next = listOf(nextAt(ayat, now), nextAt(dhikr, now)).filter { it > 0 }.minOrNull()
        if (next != null) scheduleRefresh(context, next + 1_000)
    }

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == ACTION_NEXT_DHIKR) {
            val data = HomeWidgetPlugin.getData(context)
            val base = current(rows(data.getString("aw_dhikr", "")), System.currentTimeMillis())
            val baseKey = base?.getOrNull(0) ?: ""
            val shift = if (data.getString(KEY_SHIFT_BASE, "") == baseKey) data.getInt(KEY_SHIFT, 0) else 0
            data.edit()
                .putString(KEY_SHIFT_BASE, baseKey)
                .putInt(KEY_SHIFT, shift + 1)
                .apply()
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, AyahDhikrWidgetProvider::class.java))
            onUpdate(context, manager, ids, data)
            return
        }
        super.onReceive(context, intent)
    }

    private fun launch(context: Context, uri: String?): PendingIntent =
        if (uri == null) {
            HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java)
        } else {
            HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse(uri))
        }

    private fun nextDhikr(context: Context): PendingIntent {
        val intent = Intent(context, AyahDhikrWidgetProvider::class.java).setAction(ACTION_NEXT_DHIKR)
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
        return PendingIntent.getBroadcast(context, 7102, intent, flags)
    }

    private fun scheduleRefresh(context: Context, at: Long) {
        val manager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val ids = AppWidgetManager.getInstance(context)
            .getAppWidgetIds(ComponentName(context, AyahDhikrWidgetProvider::class.java))
        if (ids.isEmpty()) return
        val intent = Intent(context, AyahDhikrWidgetProvider::class.java).apply {
            action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
            putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
        }
        var flags = PendingIntent.FLAG_UPDATE_CURRENT
        if (Build.VERSION.SDK_INT >= 23) flags = flags or PendingIntent.FLAG_IMMUTABLE
        val pending = PendingIntent.getBroadcast(context, 7101, intent, flags)
        if (Build.VERSION.SDK_INT >= 23) {
            manager.setAndAllowWhileIdle(AlarmManager.RTC, at, pending)
        } else {
            manager.set(AlarmManager.RTC, at, pending)
        }
    }

    companion object {
        const val ACTION_NEXT_DHIKR = "com.ahmedsabry.alsalah.widget.NEXT_DHIKR"
        private const val KEY_SHIFT = "aw_shift"
        private const val KEY_SHIFT_BASE = "aw_shift_base"
        private const val FIELD = '\u001F'
        private const val ROW = '\u001E'

        fun rows(raw: String?): List<List<String>> =
            if (raw.isNullOrEmpty()) emptyList() else raw.split(ROW).map { it.split(FIELD) }

        /** آخر صف وقته جه، ولو لسه مفيش ولا واحد جه بناخد الأول. */
        fun current(rows: List<List<String>>, now: Long): List<String>? {
            var best: List<String>? = null
            for (r in rows) {
                val at = r.getOrNull(0)?.toLongOrNull() ?: continue
                if (at <= now) best = r else break
            }
            return best ?: rows.firstOrNull()
        }

        fun nextAt(rows: List<List<String>>, now: Long): Long {
            for (r in rows) {
                val at = r.getOrNull(0)?.toLongOrNull() ?: continue
                if (at > now) return at
            }
            return 0
        }
    }
}
