package app.sakina.quran

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject

/**
 * Home-screen widget: the day's five prayers with the next one marked, the
 * place and the Hijri date. It reads what the app saved under
 * `flutter.prayer_widget_v1` in its own SharedPreferences and picks the
 * day and the next prayer from the current time. It is redrawn by the app
 * after a change, by the system every 30 minutes, and by itself soon after
 * each prayer, so the marked prayer is never the one that has passed.
 */
class PrayerTimesWidget : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        updateAll(context)
    }

    override fun onDisabled(context: Context) {
        alarms(context).cancel(redrawIntent(context))
    }

    companion object {
        private const val PREFS = "FlutterSharedPreferences"
        private const val KEY = "flutter.prayer_widget_v1"

        private val nameIds = intArrayOf(
            R.id.prayer_name_0, R.id.prayer_name_1, R.id.prayer_name_2,
            R.id.prayer_name_3, R.id.prayer_name_4,
        )
        private val timeIds = intArrayOf(
            R.id.prayer_time_0, R.id.prayer_time_1, R.id.prayer_time_2,
            R.id.prayer_time_3, R.id.prayer_time_4,
        )
        private val rowIds = intArrayOf(
            R.id.prayer_row_0, R.id.prayer_row_1, R.id.prayer_row_2,
            R.id.prayer_row_3, R.id.prayer_row_4,
        )

        /** Redraws every placed widget (called by the app after a change). */
        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, PrayerTimesWidget::class.java))
            if (ids.isEmpty()) return
            val data = read(context)
            val now = System.currentTimeMillis()
            val views = build(context, data, now)
            for (id in ids) manager.updateAppWidget(id, views)
            // Without waking the phone: nobody looks at a widget on a phone
            // that sleeps. Ten minutes is the shortest window Android keeps.
            data.next(now)?.let { (day, index) ->
                alarms(context).setWindow(
                    AlarmManager.RTC,
                    day.prayers[index].at + 1000,
                    10 * 60_000L,
                    redrawIntent(context),
                )
            }
        }

        private fun alarms(context: Context) =
            context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        private fun redrawIntent(context: Context): PendingIntent {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, PrayerTimesWidget::class.java))
            return PendingIntent.getBroadcast(
                context, 1,
                Intent(context, PrayerTimesWidget::class.java)
                    .setAction(AppWidgetManager.ACTION_APPWIDGET_UPDATE)
                    .putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }

        private data class Prayer(val name: String, val at: Long, val label: String)

        private data class Day(val hijri: String, val prayers: List<Prayer>)

        private data class Data(val place: String, val days: List<Day>) {
            /** The day and position of the next prayer, or null when the data ran out. */
            fun next(now: Long): Pair<Day, Int>? {
                for (day in days) {
                    val index = day.prayers.indexOfFirst { it.at > now }
                    if (index >= 0) return day to index
                }
                return null
            }
        }

        private fun read(context: Context): Data {
            val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)
                ?: return Data("", emptyList())
            fun prayers(list: JSONArray) = (0 until list.length()).map {
                val p = list.getJSONObject(it)
                Prayer(p.getString("name"), p.getLong("at"), p.getString("label"))
            }
            return try {
                val json = JSONObject(raw)
                val stored = json.optJSONArray("days")
                val days = if (stored != null) {
                    (0 until stored.length()).map {
                        val day = stored.getJSONObject(it)
                        Day(day.optString("hijri"), prayers(day.getJSONArray("prayers")))
                    }
                } else {
                    // Written by a version before 1.1: two days in one list.
                    prayers(json.getJSONArray("prayers")).chunked(5)
                        .map { Day(json.optString("hijri"), it) }
                }
                Data(json.optString("place"), days.filter { it.prayers.size == 5 })
            } catch (_: Exception) {
                Data("", emptyList())
            }
        }

        private fun build(context: Context, data: Data, now: Long): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.prayer_widget)
            val open = Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            views.setOnClickPendingIntent(
                R.id.prayer_widget_root,
                PendingIntent.getActivity(
                    context, 0, open,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )

            views.setTextViewText(R.id.prayer_place, data.place)
            val next = data.next(now)
            views.setViewVisibility(R.id.prayer_list, if (next == null) View.GONE else View.VISIBLE)
            views.setViewVisibility(R.id.prayer_empty, if (next == null) View.VISIBLE else View.GONE)
            if (next == null) {
                views.setTextViewText(R.id.prayer_hijri, "")
                return views
            }
            val (day, nextIndex) = next
            views.setTextViewText(R.id.prayer_hijri, day.hijri)
            for ((i, p) in day.prayers.withIndex()) {
                views.setTextViewText(nameIds[i], p.name)
                views.setTextViewText(timeIds[i], p.label)
                views.setInt(
                    rowIds[i], "setBackgroundResource",
                    if (i == nextIndex) R.drawable.prayer_widget_next else android.R.color.transparent,
                )
            }
            return views
        }
    }
}
