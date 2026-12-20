package com.ahmedsabry.alsalah

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** ويدجت الاختصارات: كل أيقونة بتفتح شاشتها في التطبيق على طول. */
class ShortcutsWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val cells = listOf(
            Triple(R.id.sc_quran, R.id.sc_quran_label, "alsalah://open/quran") to "sc_quran",
            Triple(R.id.sc_listen, R.id.sc_listen_label, "alsalah://player") to "sc_listen",
            Triple(R.id.sc_adhkar, R.id.sc_adhkar_label, "alsalah://open/adhkar") to "sc_adhkar",
            Triple(R.id.sc_qibla, R.id.sc_qibla_label, "alsalah://open/qibla") to "sc_qibla",
        )
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.shortcuts_widget).apply {
                for ((cell, key) in cells) {
                    val (box, label, uri) = cell
                    widgetData.getString(key, null)?.let { setTextViewText(label, it) }
                    setOnClickPendingIntent(
                        box,
                        HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java, Uri.parse(uri)),
                    )
                }
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
