package com.nextlyr.ember

import android.app.Activity
import android.app.AlertDialog
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.res.Configuration
import java.util.Locale
import android.content.Intent
import android.graphics.BitmapFactory
import android.graphics.Color
import android.net.Uri
import android.os.Bundle
import android.widget.RemoteViews
import android.view.View
import es.antonborri.home_widget.HomeWidgetBackgroundIntent

/**
 * Card-style home-screen widgets (streak, ring, week, trend, month, grid).
 * The app draws each card as a PNG and stores where they are; these classes
 * only choose the right picture and a background and show them.
 */
private const val PREFS = "HomeWidgetPreferences"

// Use the language of the last widget refresh without changing other apps.
internal fun Context.emberString(id: Int, vararg args: Any): String {
    val code = getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("ember_language", null)
        ?: return getString(id, *args)
    val config = Configuration(resources.configuration).apply { setLocale(Locale(code)) }
    return createConfigurationContext(config).getString(id, *args)
}

class EmberHabit(
    val id: Int,
    val name: String,
    val color: Int,
    val tappable: Boolean,
    val done: Boolean,
    private val descriptions: List<String> = emptyList(),
) {
    fun description(kind: String): String {
        val index = listOf("streak", "ring", "week", "trend", "month").indexOf(kind)
        return listOfNotNull(name, descriptions.getOrNull(index)?.takeIf { it.isNotBlank() }).joinToString(" · ")
    }
}

object EmberCards {
    fun habits(context: Context): List<EmberHabit> {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString("ember_habits", "") ?: ""
        return raw.split("\n").mapNotNull { line ->
            val p = line.split("\t")
            val id = p.getOrNull(0)?.toIntOrNull()
            val color = p.getOrNull(2)?.toLongOrNull()
            if (id == null || color == null || p.size < 4) null
            else EmberHabit(id, p[1], color.toInt(), p[3] == "1", p.getOrNull(4) == "1", p.drop(5))
        }
    }

    fun update(context: Context, manager: AppWidgetManager, widgetId: Int, kind: String) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val style = prefs.getString("ember_w${widgetId}_style", "dark") ?: "dark"
        val habitId = prefs.getString("ember_w${widgetId}_habit", "0")?.toIntOrNull() ?: 0
        val habit = habits(context).firstOrNull { it.id == habitId }
        val views = RemoteViews(context.packageName, R.layout.ember_card)

        // Preserve the two existing PNG variants; the light style adds a
        // third. Older widgets and saved preferences remain compatible.
        val ink = when (style) {
            "light" -> "l"
            "glass", "color" -> "w"
            else -> "c"
        }
        val dir = prefs.getString("ember_img_dir", "") ?: ""
        val file = if (kind == "grid") "ember_grid_$ink.png" else "ember_${kind}_${habitId}_$ink.png"
        val bitmap = if (dir.isEmpty() || (habit == null && kind != "grid")) null
            else BitmapFactory.decodeFile("$dir/$file")

        // Keep white marks readable even over a very bright wallpaper or a
        // pale habit colour. Hue is retained, but colour surfaces are darker.
        val dark = Color.rgb(32, 26, 24)
        val accent = habit?.color ?: Color.rgb(255, 120, 72)
        fun mix(base: Int, tint: Int): Int = (base * 0.68 + tint * 0.32).toInt()
        val (tint, alpha) = when (style) {
            "light" -> Pair(Color.rgb(255, 247, 240), 255)
            "glass" -> Pair(dark, 225)
            "color" -> Pair(Color.rgb(
                mix(32, Color.red(accent)), mix(26, Color.green(accent)), mix(24, Color.blue(accent)),
            ), 255)
            else -> Pair(dark, 255)
        }
        views.setInt(R.id.ember_card_bg, "setColorFilter", tint)
        views.setInt(R.id.ember_card_bg, "setImageAlpha", alpha)

        if (bitmap != null) {
            views.setImageViewBitmap(R.id.ember_card_image, bitmap)
            views.setViewVisibility(R.id.ember_card_image, View.VISIBLE)
            views.setViewVisibility(R.id.ember_card_empty, View.GONE)
        } else {
            views.setImageViewResource(R.id.ember_card_image, android.R.color.transparent)
            views.setViewVisibility(R.id.ember_card_image, View.GONE)
            views.setViewVisibility(R.id.ember_card_empty, View.VISIBLE)
            views.setTextViewText(R.id.ember_card_empty, context.emberString(R.string.ember_widget_refresh))
            views.setTextColor(R.id.ember_card_empty, if (style == "light") Color.rgb(48, 35, 30) else Color.WHITE)
        }

        val description = if (bitmap == null) context.emberString(R.string.ember_widget_refresh)
            else if (kind == "grid") prefs.getString("ember_grid_desc", null)
                ?: context.emberString(R.string.ember_label_habits)
            else habit?.description(kind) ?: context.emberString(R.string.ember_start)
        views.setContentDescription(R.id.ember_card_root, description)

        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName)
        if (bitmap != null && kind == "ring" && habit != null && habit.tappable && !habit.done) {
            // Tapping the ring logs the habit without opening the app.
            views.setOnClickPendingIntent(
                R.id.ember_card_root,
                HomeWidgetBackgroundIntent.getBroadcast(context, Uri.parse("ember://tap?id=${habit.id}")),
            )
        } else if (launch != null) {
            views.setOnClickPendingIntent(
                R.id.ember_card_root,
                PendingIntent.getActivity(
                    context, 0, launch,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
        }
        manager.updateAppWidget(widgetId, views)
    }
}

open class EmberCardProvider(private val kind: String) : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        for (id in ids) EmberCards.update(context, manager, id, kind)
    }

    override fun onDeleted(context: Context, ids: IntArray) {
        val edit = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
        for (id in ids) {
            edit.remove("ember_w${id}_habit")
            edit.remove("ember_w${id}_style")
        }
        edit.apply()
    }
}

class EmberStreakWidget : EmberCardProvider("streak")
class EmberRingWidget : EmberCardProvider("ring")
class EmberWeekWidget : EmberCardProvider("week")
class EmberTrendWidget : EmberCardProvider("trend")
class EmberMonthWidget : EmberCardProvider("month")
class EmberGridWidget : EmberCardProvider("grid")

/** Asks which habit and which look a new card widget should use. */
class EmberWidgetConfigActivity : Activity() {
    private var widgetId = AppWidgetManager.INVALID_APPWIDGET_ID

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        setResult(RESULT_CANCELED)
        widgetId = intent?.extras?.getInt(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        ) ?: AppWidgetManager.INVALID_APPWIDGET_ID
        if (widgetId == AppWidgetManager.INVALID_APPWIDGET_ID) {
            finish()
            return
        }
        val provider = AppWidgetManager.getInstance(this).getAppWidgetInfo(widgetId)?.provider?.className ?: ""
        if (provider.endsWith("EmberGridWidget")) {
            chooseStyle(0)
            return
        }
        val habits = EmberCards.habits(this)
        if (habits.isEmpty()) {
            AlertDialog.Builder(this)
                .setMessage(emberString(R.string.ember_add_first))
                .setPositiveButton(emberString(R.string.ember_ok), null)
                .setOnDismissListener { finish() }
                .show()
            return
        }
        AlertDialog.Builder(this)
            .setTitle(emberString(R.string.ember_habit))
            .setItems(habits.map { it.name }.toTypedArray()) { _, which -> chooseStyle(habits[which].id) }
            .setOnCancelListener { finish() }
            .show()
    }

    private fun chooseStyle(habitId: Int) {
        val names = arrayOf(emberString(R.string.ember_dark), emberString(R.string.ember_light), emberString(R.string.ember_glass), emberString(R.string.ember_color))
        val styles = arrayOf("dark", "light", "glass", "color")
        AlertDialog.Builder(this)
            .setTitle(emberString(R.string.ember_look))
            .setItems(names) { _, which -> finishWith(habitId, styles[which]) }
            .setOnCancelListener { finish() }
            .show()
    }

    private fun finishWith(habitId: Int, style: String) {
        getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            .putString("ember_w${widgetId}_habit", habitId.toString())
            .putString("ember_w${widgetId}_style", style)
            .apply()
        val manager = AppWidgetManager.getInstance(this)
        val provider = manager.getAppWidgetInfo(widgetId)?.provider?.className ?: ""
        val kind = when {
            provider.endsWith("EmberStreakWidget") -> "streak"
            provider.endsWith("EmberRingWidget") -> "ring"
            provider.endsWith("EmberWeekWidget") -> "week"
            provider.endsWith("EmberTrendWidget") -> "trend"
            provider.endsWith("EmberMonthWidget") -> "month"
            else -> "grid"
        }
        EmberCards.update(this, manager, widgetId, kind)
        setResult(RESULT_OK, Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, widgetId))
        finish()
    }
}
