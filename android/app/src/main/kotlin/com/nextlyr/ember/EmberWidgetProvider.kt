package com.nextlyr.ember

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetBackgroundIntent

/**
 * Native Today list. Keep the old row IDs and logging intents, but adapt the
 * visible rows to the launcher's available height and the user's font scale.
 */
class EmberWidgetProvider : AppWidgetProvider() {
    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        widgetId: Int,
        newOptions: Bundle,
    ) {
        onUpdate(context, manager, intArrayOf(widgetId))
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        val prefs = context.getSharedPreferences("HomeWidgetPreferences", Context.MODE_PRIVATE)
        val rowIds = intArrayOf(
            R.id.ember_row0, R.id.ember_row1, R.id.ember_row2,
            R.id.ember_row3, R.id.ember_row4, R.id.ember_row5,
        )
        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
        val open = launch?.let {
            PendingIntent.getActivity(
                context, 0, it,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
        val total = prefs.getString("ember_summary_total", null)?.toIntOrNull()?.coerceAtLeast(0)
        val done = prefs.getString("ember_summary_done", null)?.toIntOrNull() ?: 0
        val rows = rowIds.indices.filter { !(prefs.getString("ember_row$it", "") ?: "").isBlank() }
        val realRows = rows.filter { (prefs.getString("ember_id$it", "0")?.toIntOrNull() ?: 0) > 0 }

        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.ember_widget)
            val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
            val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 180).takeIf { it > 0 } ?: 180
            val scale = context.resources.configuration.fontScale.coerceAtLeast(1f)
            val compact = height < 150 * scale
            val headerHeight = if (compact) 44 else 72
            // Use the minimum size the host reports. Reserve an overflow row
            // rather than letting the launcher clip text at the bottom.
            val slots = ((height - headerHeight * scale - 20) / (32 * scale)).toInt().coerceIn(1, rowIds.size)
            views.setViewVisibility(R.id.ember_brand, if (compact) View.GONE else View.VISIBLE)
            views.setTextViewText(
                R.id.ember_summary,
                prefs.getString("ember_summary", context.emberString(R.string.ember_start)) ?: "",
            )
            views.setProgressBar(R.id.ember_progress, (total ?: 0).coerceAtLeast(1),
                done.coerceIn(0, (total ?: 0).coerceAtLeast(1)), false)
            views.setViewVisibility(R.id.ember_progress, if (total != null && total > 0) View.VISIBLE else View.GONE)

            val needsOverflow = total != null && total > slots && slots > 1
            val visible = if (total == null) rows.take(slots)
                else realRows.take(if (needsOverflow) slots - 1 else slots)
            val hidden = (total ?: 0) - visible.size

            for ((i, id) in rowIds.withIndex()) {
                val source = visible.getOrNull(i)
                val overflow = needsOverflow && i == visible.size && hidden > 0
                if (source == null && !overflow) {
                    views.setViewVisibility(id, View.GONE)
                    continue
                }
                views.setViewVisibility(id, View.VISIBLE)
                if (overflow) {
                    views.setTextViewText(id, context.emberString(R.string.ember_widget_more, hidden))
                    views.setTextColor(id, context.getColor(R.color.ember_widget_accent_text))
                    if (open != null) views.setOnClickPendingIntent(id, open)
                    continue
                }
                val index = source ?: continue
                val text = prefs.getString("ember_row$index", "") ?: ""
                val completed = prefs.getString("ember_done$index", "0") == "1"
                views.setTextViewText(id, text)
                views.setTextColor(id, context.getColor(
                    if (completed) R.color.ember_widget_muted else R.color.ember_widget_text,
                ))
                val kind = prefs.getString("ember_kind$index", "open")
                val habitId = prefs.getString("ember_id$index", "0") ?: "0"
                if (kind == "tap" && !completed) {
                    views.setOnClickPendingIntent(
                        id,
                        HomeWidgetBackgroundIntent.getBroadcast(context, Uri.parse("ember://tap?id=$habitId")),
                    )
                } else if (open != null) {
                    views.setOnClickPendingIntent(id, open)
                }
            }
            if (open != null) views.setOnClickPendingIntent(R.id.ember_widget_root, open)
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
