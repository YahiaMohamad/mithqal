package com.mithqal.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar

/** One quiet notification a day per set, inexact, only if the person said yes. */
object Reminders {
    private const val FIRE = "mithqal.FIRE"
    private const val SNOOZE = "mithqal.SNOOZE"
    private const val CHANNEL = "reminder"
    val slots = listOf("morning", "evening")

    private fun prefs(c: Context) = c.getSharedPreferences("reminders", Context.MODE_PRIVATE)

    fun save(context: Context, slot: String, on: Boolean, minute: Int, title: String, body: String, category: Int) {
        prefs(context).edit()
            .putBoolean("on_$slot", on).putInt("minute_$slot", minute)
            .putString("title_$slot", title).putString("body_$slot", body)
            .putInt("category_$slot", category).apply()
        if (on) schedule(context, slot) else alarms(context).cancel(intent(context, FIRE, slot, 0))
    }

    private fun alarms(context: Context) = context.getSystemService(AlarmManager::class.java)

    private fun intent(context: Context, action: String, slot: String, extra: Int): PendingIntent =
        PendingIntent.getBroadcast(
            context, slots.indexOf(slot) * 10 + extra,
            Intent(context, ReminderReceiver::class.java).setAction(action).putExtra("slot", slot),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

    private fun schedule(context: Context, slot: String) {
        val minute = prefs(context).getInt("minute_$slot", 0)
        val at = Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, minute / 60)
            set(Calendar.MINUTE, minute % 60)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
            if (timeInMillis <= System.currentTimeMillis() + 1000) add(Calendar.DAY_OF_YEAR, 1)
        }.timeInMillis
        alarms(context).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, intent(context, FIRE, slot, 0))
    }

    fun rescheduleAll(context: Context) =
        slots.filter { prefs(context).getBoolean("on_$it", false) }.forEach { schedule(context, it) }

    fun cancelShown(context: Context, category: Int) =
        context.getSystemService(NotificationManager::class.java).cancel(category)

    fun handle(context: Context, action: String?, slot: String?) {
        if (slot == null || slot !in slots) return rescheduleAll(context)
        val p = prefs(context)
        val category = p.getInt("category_$slot", 0)
        if (action == SNOOZE) {
            cancelShown(context, category)
            // A separate request code so the daily alarm stays in place.
            alarms(context).setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + 60 * 60 * 1000,
                intent(context, FIRE, slot, 1),
            )
            return
        }
        if (!p.getBoolean("on_$slot", false)) return
        schedule(context, slot)
        show(context, slot, category)
    }

    private fun show(context: Context, slot: String, category: Int) {
        val manager = context.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, context.getString(R.string.channel_reminder), NotificationManager.IMPORTANCE_DEFAULT),
            )
        }
        val p = prefs(context)
        val open = PendingIntent.getActivity(
            context, 200 + category, MainActivity.open(context, category),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL) else Notification.Builder(context)
        @Suppress("DEPRECATION")
        builder.setSmallIcon(R.drawable.ic_stat)
            .setColor(context.getColor(R.color.pine))
            .setContentTitle(p.getString("title_$slot", ""))
            .setContentText(p.getString("body_$slot", ""))
            .setContentIntent(open)
            .setAutoCancel(true)
            .addAction(Notification.Action.Builder(null, "يلا نبدأ", open).build())
            .addAction(Notification.Action.Builder(null, "بعد ساعة", intent(context, SNOOZE, slot, 2)).build())
        manager.notify(category, builder.build())
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) =
        Reminders.handle(context, intent.action, intent.getStringExtra("slot"))
}
