package com.mithqal.app

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import com.google.android.gms.location.Geofence
import com.google.android.gms.location.GeofencingEvent
import com.google.android.gms.location.GeofencingRequest
import com.google.android.gms.location.LocationServices
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * The smart reminders. Dart decides what to say and when and hands over a plan;
 * this side keeps one alarm for the next item and watches the saved places.
 * Places stay in these preferences, which are left out of backups.
 */
object Nudges {
    private const val FIRE = "mithqal.NUDGE"
    const val GEOFENCE = "mithqal.GEOFENCE"
    private const val MUTE = "mithqal.MUTE"
    private const val CHANNEL = "nudges"
    private const val MINUTE = 60_000L

    private fun prefs(c: Context) = c.getSharedPreferences("nudges", Context.MODE_PRIVATE)

    fun places(context: Context): String = prefs(context).getString("places", "[]")!!

    /** Keeps the plan and the places, then arms both. */
    fun save(context: Context, plan: String) {
        val p = prefs(context)
        // The first plan must not replay what has just passed.
        if (!p.contains("done")) p.edit().putLong("done", System.currentTimeMillis()).apply()
        p.edit().putString("plan", plan).apply()
        schedule(context)
    }

    fun savePlaces(context: Context, places: String) {
        val p = prefs(context)
        val ids = ids(places)
        val gone = ids(places(context)) - ids
        p.edit().putString("places", places)
            // Forget where we were for places that no longer exist.
            .putStringSet("inside", inside(context).filter { it.substringBefore(':') in ids }.toSet())
            .apply()
        if (gone.isNotEmpty()) {
            val keys = gone.flatMap { listOf("$it:home", "$it:mosque") }
            LocationServices.getGeofencingClient(context).removeGeofences(keys)
        }
        watch(context)
    }

    private fun ids(places: String): Set<String> {
        val list = JSONArray(places)
        return (0 until list.length()).map { list.getJSONObject(it).getString("id") }.toSet()
    }

    private fun alarms(c: Context) = c.getSystemService(AlarmManager::class.java)

    private fun broadcast(context: Context, action: String, code: Int, mutable: Boolean = false): PendingIntent =
        PendingIntent.getBroadcast(
            context, code, Intent(context, NudgeReceiver::class.java).setAction(action),
            PendingIntent.FLAG_UPDATE_CURRENT or when {
                !mutable -> PendingIntent.FLAG_IMMUTABLE
                Build.VERSION.SDK_INT >= 31 -> PendingIntent.FLAG_MUTABLE
                else -> 0
            },
        )

    private fun events(context: Context): List<JSONObject> {
        val plan = JSONObject(prefs(context).getString("plan", "{}")!!)
        val list = plan.optJSONArray("events") ?: return emptyList()
        return (0 until list.length()).map { list.getJSONObject(it) }
    }

    fun schedule(context: Context) {
        val pending = broadcast(context, FIRE, 300)
        alarms(context).cancel(pending)
        val now = System.currentTimeMillis()
        val after = maxOf(prefs(context).getLong("done", 0), now - 15 * MINUTE)
        val next = events(context).map { it.getLong("t") }.filter { it > after }.minOrNull() ?: return
        val alarms = alarms(context)
        if (Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, pending)
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, pending)
        }
    }

    private fun fire(context: Context) {
        val p = prefs(context)
        val now = System.currentTimeMillis()
        // Anything more than a quarter of an hour late has lost its moment.
        val from = maxOf(p.getLong("done", 0), now - 15 * MINUTE)
        val due = events(context).filter { it.getLong("t") in (from + 1)..(now + MINUTE) }
        p.edit().putLong("done", maxOf(now, due.maxOfOrNull { it.getLong("t") } ?: now)).apply()
        for (e in due) {
            val kind = e.getString("kind")
            if (kind == "adhan") {
                if (at(context, "mosque")) continue
                val body = if (at(context, "home")) e.optString("body") else e.optString("away")
                if (body.isNotEmpty()) show(context, 500, e.getString("title"), body)
            } else {
                val id = mapOf("sleep" to 501, "work" to 502, "daily" to 503)[kind] ?: 504
                show(context, id, e.getString("title"), e.getString("body"))
            }
        }
        schedule(context)
    }

    private fun inside(c: Context): Set<String> = prefs(c).getStringSet("inside", emptySet())!!

    private fun at(context: Context, type: String) = inside(context).any { it.substringAfter(':') == type }

    fun hasLocation(context: Context) =
        context.checkSelfPermission(Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED

    fun hasBackground(context: Context) = Build.VERSION.SDK_INT < 29 ||
        context.checkSelfPermission(Manifest.permission.ACCESS_BACKGROUND_LOCATION) == PackageManager.PERMISSION_GRANTED

    /**
     * (Re)registers the saved places; the system drops them on every reboot.
     * Adding an id again replaces it.
     */
    fun watch(context: Context) {
        val list = JSONArray(places(context))
        if (list.length() == 0 || !hasLocation(context) || !hasBackground(context)) return
        val fences = (0 until list.length()).map {
            val place = list.getJSONObject(it)
            val type = place.getString("type")
            Geofence.Builder()
                .setRequestId(place.getString("id") + ":" + type)
                .setCircularRegion(place.getDouble("lat"), place.getDouble("lng"), if (type == "home") 100f else 80f)
                .setExpirationDuration(Geofence.NEVER_EXPIRE)
                .setNotificationResponsiveness(60_000)
                .setTransitionTypes(Geofence.GEOFENCE_TRANSITION_ENTER or Geofence.GEOFENCE_TRANSITION_EXIT)
                .build()
        }
        val request = GeofencingRequest.Builder()
            .setInitialTrigger(GeofencingRequest.INITIAL_TRIGGER_ENTER)
            .addGeofences(fences)
            .build()
        try {
            LocationServices.getGeofencingClient(context)
                .addGeofences(request, broadcast(context, GEOFENCE, 301, mutable = true))
        } catch (_: SecurityException) {
            // The permission was taken back; the app asks again from its screen.
        }
    }

    /** A place saved by standing in it: we are already inside, so say nothing. */
    fun markInside(context: Context, key: String) {
        prefs(context).edit().putStringSet("inside", inside(context) + key).apply()
    }

    private fun moved(context: Context, intent: Intent) {
        val event = GeofencingEvent.fromIntent(intent) ?: return
        if (event.hasError()) return
        val entered = event.geofenceTransition == Geofence.GEOFENCE_TRANSITION_ENTER
        for (fence in event.triggeringGeofences ?: return) {
            val key = fence.requestId
            val now = inside(context)
            if (entered == (key in now)) continue // No change, no message.
            prefs(context).edit().putStringSet("inside", if (entered) now + key else now - key).apply()
            if (System.currentTimeMillis() < prefs(context).getLong("quietUntil", 0)) continue
            say(context, key.substringAfter(':'), entered)
        }
    }

    private fun say(context: Context, type: String, entered: Boolean) {
        val plan = JSONObject(prefs(context).getString("plan", "{}")!!)
        val messages = plan.optJSONObject("places") ?: return
        val now = System.currentTimeMillis()
        val prayer = events(context).firstOrNull {
            it.getString("kind") == "adhan" && now >= it.getLong("t") - 12 * MINUTE && now <= it.optLong("until")
        }
        val name = when {
            type == "home" && entered -> "enterHome"
            type == "home" -> if (prayer != null) "leaveToPray" else "leaveHome"
            entered -> if (prayer != null) "enterMosqueBetween" else "enterMosque"
            else -> "leaveMosque"
        }
        // Not the same words twice within a few hours.
        val p = prefs(context)
        val wait = if (name == "leaveToPray" || name.startsWith("enterMosque")) 60 else 180
        if (now - p.getLong("said_$name", 0) < wait * MINUTE) return
        val message = messages.optJSONObject(name) ?: return
        p.edit().putLong("said_$name", now).apply()
        show(context, 505, message.getString("title"), message.getString("body"))
    }

    private fun today() = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())

    private fun show(context: Context, id: Int, title: String, body: String) {
        if (prefs(context).getString("muted", "") == today()) return
        val manager = context.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, context.getString(R.string.channel_nudges), NotificationManager.IMPORTANCE_DEFAULT),
            )
        }
        val open = PendingIntent.getActivity(
            context, 400, Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL) else Notification.Builder(context)
        @Suppress("DEPRECATION")
        builder.setSmallIcon(R.drawable.ic_stat)
            .setColor(context.getColor(R.color.pine))
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setContentIntent(open)
            .setAutoCancel(true)
            .addAction(Notification.Action.Builder(null, "كفاية النهارده", broadcast(context, MUTE, 302)).build())
        manager.notify(id, builder.build())
    }

    fun handle(context: Context, intent: Intent) {
        when (intent.action) {
            FIRE -> fire(context)
            GEOFENCE -> moved(context, intent)
            MUTE -> {
                prefs(context).edit().putString("muted", today()).apply()
                val manager = context.getSystemService(NotificationManager::class.java)
                (500..505).forEach { manager.cancel(it) }
            }
            else -> {
                if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
                    // We may have moved while off: find out again, silently.
                    prefs(context).edit().remove("inside")
                        .putLong("quietUntil", System.currentTimeMillis() + 5 * MINUTE).apply()
                }
                schedule(context)
                watch(context)
            }
        }
    }
}

class NudgeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) = Nudges.handle(context, intent)
}
