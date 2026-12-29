package com.mithqal.app

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONObject

/** «فرصتك دلوقتي» on the home screen, from the week the app worked out ahead. */
class ForsaWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = draw(context)

    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == NEXT) draw(context) else super.onReceive(context, intent)
    }

    companion object {
        private const val NEXT = "mithqal.WIDGET"

        fun draw(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, ForsaWidget::class.java))
            if (ids.isEmpty()) return
            val plan = context.getSharedPreferences("nudges", Context.MODE_PRIVATE).getString("plan", "{}")!!
            val list = JSONObject(plan).optJSONArray("widget") ?: return
            val all = (0 until list.length()).map { list.getJSONObject(it) }
            val now = System.currentTimeMillis()
            val shown = all.lastOrNull { it.getLong("t") <= now } ?: all.firstOrNull() ?: return
            val views = RemoteViews(context.packageName, R.layout.forsa_widget)
            views.setTextViewText(R.id.title, shown.getString("title"))
            views.setTextViewText(R.id.text, shown.getString("text"))
            views.setTextViewText(R.id.reference, shown.getString("ref"))
            views.setOnClickPendingIntent(
                R.id.root,
                PendingIntent.getActivity(
                    context, 402, Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
            manager.updateAppWidget(ids, views)
            val next = all.firstOrNull { it.getLong("t") > now } ?: return
            // Not worth waking a sleeping phone for; it redraws when it wakes.
            context.getSystemService(AlarmManager::class.java).set(
                AlarmManager.RTC, next.getLong("t"),
                PendingIntent.getBroadcast(
                    context, 303, Intent(context, ForsaWidget::class.java).setAction(NEXT),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
        }
    }
}
