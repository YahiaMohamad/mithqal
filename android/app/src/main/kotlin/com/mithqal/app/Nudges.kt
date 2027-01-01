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
import com.google.android.gms.tasks.CancellationTokenSource
import com.google.android.gms.location.Priority
import android.os.Looper
import android.os.Handler
import android.content.pm.PackageManager
import android.location.Location
import android.os.Build
import com.google.android.gms.location.Geofence
import com.google.android.gms.location.GeofencingEvent
import com.google.android.gms.location.GeofencingRequest
import com.google.android.gms.location.LocationServices
import org.json.JSONArray
import org.json.JSONObject

/**
 * The smart reminders. Dart decides what to say and when and hands over a plan;
 * this side keeps one alarm for the next item and watches the saved places.
 * Places stay in these preferences, which are left out of backups.
 */
object Nudges {
    private const val FIRE = "mithqal.NUDGE"
    const val GEOFENCE = "mithqal.GEOFENCE"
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
        ForsaWidget.draw(context)
        schedule(context)
        scheduleWatch(context)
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
            val keys = gone.flatMap { listOf("$it:home", "$it:mosque", "$it:home:near", "$it:mosque:near") }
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
                val mosque = at(context, "mosque")
                val title = e.optString(if (mosque) "mosqueTitle" else "title")
                val body = e.optString(if (mosque) "mosque" else "body")
                val card = e.optString(if (mosque) "mosqueCard" else "card")
                if (body.isNotEmpty()) show(context, 500, title, body, card)
            } else {
                // One at the mosque at the end of a prayer's time has prayed.
                if (kind == "salat" && at(context, "mosque")) continue
                val id = mapOf("sleep" to 501, "work" to 502, "daily" to 503, "third" to 506, "fast" to 508, "kin" to 509, "morningAzkar" to 510, "eveningAzkar" to 511, "salat" to 512, "tip" to 513)[kind] ?: 504
                show(context, id, e.getString("title"), e.getString("body"), e.optString("card"))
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
        scheduleWatch(context)
        val list = JSONArray(places(context))
        if (list.length() == 0 || !hasLocation(context) || !hasBackground(context)) return
        // Two circles a place: a wide one to greet on the way in, and a tight
        // one so that leaving is noticed early.
        val fences = (0 until list.length()).flatMap {
            val place = list.getJSONObject(it)
            val id = place.getString("id") + ":" + place.getString("type")
            listOf(fence(place, id, 100f), fence(place, "$id:near", 220f))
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

    private fun fence(place: JSONObject, id: String, radius: Float): Geofence = Geofence.Builder()
        .setRequestId(id)
        .setCircularRegion(place.getDouble("lat"), place.getDouble("lng"), radius)
        .setExpirationDuration(Geofence.NEVER_EXPIRE)
        .setNotificationResponsiveness(0)
        .setTransitionTypes(Geofence.GEOFENCE_TRANSITION_ENTER or Geofence.GEOFENCE_TRANSITION_EXIT)
        .build()

    /** `home` and `mosque` for the circles we are in, for the home screen. */
    fun insideTypes(c: Context): List<String> =
        inside(c).filter { !it.endsWith(":near") }.map { it.substringAfter(':') }.distinct()

    /** A place saved by standing in it: we are already inside, so say nothing. */
    fun markInside(context: Context, key: String) {
        prefs(context).edit().putStringSet("inside", inside(context) + key + "$key:near").apply()
    }

    /** A geofence only wakes us; where we are is judged by [check]. */
    private fun moved(context: Context, intent: Intent) {
        val event = GeofencingEvent.fromIntent(intent) ?: return
        if (event.hasError()) return
        check(context, event.triggeringLocation ?: return, silent = false)
    }

    /**
     * Compares a fix with the saved places, keeps what we are inside of, and
     * speaks on the way. Only the nearest place counts, so a home next to a
     * mosque is not the mosque. Returns the metres to it, or null when the fix
     * is too rough to judge by.
     */
    @Synchronized
    fun check(context: Context, here: Location, silent: Boolean): Float? {
        val list = JSONArray(places(context))
        if (list.length() == 0 || (here.hasAccuracy() && here.accuracy > 100f)) return null
        val old = inside(context)
        val (key, metres) = (0 until list.length()).map {
            val place = list.getJSONObject(it)
            val out = FloatArray(1)
            Location.distanceBetween(
                here.latitude, here.longitude, place.getDouble("lat"), place.getDouble("lng"), out,
            )
            "${place.getString("id")}:${place.getString("type")}" to out[0]
            // The one we are already at keeps a small head start.
        }.minBy { it.second - if (it.first in old || "${it.first}:near" in old) 20f else 0f }
        val now = mutableSetOf<String>()
        if (metres <= if (key in old) 100f else 80f) now += key
        if (metres <= if ("$key:near" in old) 220f else 180f) now += "$key:near"
        if (now == old) return metres
        val p = prefs(context)
        p.edit().putStringSet("inside", now).apply()
        if (silent || System.currentTimeMillis() < p.getLong("quietUntil", 0)) return metres
        // The tight circle speaks on the way out, the wide one on the way in.
        for (left in (old - now).filter { !it.endsWith(":near") }) {
            val type = left.substringAfter(':')
            // A late "you left home" is noise once the mosque is reached.
            if (type == "home" && at(context, "mosque")) continue
            say(context, type, false)
        }
        for (come in (now - old).filter { it.endsWith(":near") }) {
            say(context, come.removeSuffix(":near").substringAfter(':'), true)
        }
        return metres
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
        val wait = if (name == "leaveHome" || name == "enterHome") 30 else 60
        if (now - p.getLong("said_$name", 0) < wait * MINUTE) return
        val message = messages.optJSONObject(name) ?: return
        p.edit().putLong("said_$name", now).apply()
        show(context, 505, message.getString("title"), message.getString("body"))
    }

    private fun show(context: Context, id: Int, title: String, body: String, card: String = "") {
        val manager = context.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, context.getString(R.string.channel_nudges), NotificationManager.IMPORTANCE_DEFAULT),
            )
        }
        // A tap opens what was said, in full. One slot a kind, so each keeps its own.
        val full = card.ifEmpty {
            JSONObject().put("title", title).put("text", body).put("ref", "").toString()
        }
        val open = PendingIntent.getActivity(
            context, 400 + id,
            Intent(context, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                .putExtra("card", full),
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
        manager.notify(id, builder.build())
    }

    const val WINDOW = "mithqal.WINDOW"
    private const val LINGER = 30 * MINUTE

    private fun windows(context: Context): List<Pair<Long, Long>> {
        val list = JSONObject(prefs(context).getString("plan", "{}")!!).optJSONArray("watch") ?: return emptyList()
        return (0 until list.length()).map {
            val span = list.getJSONArray(it)
            span.getLong(0) to span.getLong(1)
        }
    }

    /**
     * Whether to follow the places closely right now: inside one of the plan's
     * windows, or a little past it while still at the mosque.
     */
    fun wantsLive(context: Context): Boolean {
        if (JSONArray(places(context)).length() == 0 || !hasLocation(context) || !hasBackground(context)) return false
        val now = System.currentTimeMillis()
        val linger = if (at(context, "mosque")) LINGER else 0
        return windows(context).any { now >= it.first && now < it.second + linger }
    }

    private const val LOOK_EVERY = 3 * MINUTE

    /**
     * One alarm for the next look at where we are: a few minutes ahead inside a
     * window, else when the next one opens. No service, so no standing notice.
     */
    fun scheduleWatch(context: Context) {
        val pending = broadcast(context, WINDOW, 302)
        alarms(context).cancel(pending)
        val now = System.currentTimeMillis()
        val next = if (wantsLive(context)) {
            now + LOOK_EVERY
        } else {
            windows(context).map { it.first }.filter { it > now }.minOrNull() ?: return
        }
        val alarms = alarms(context)
        if (Build.VERSION.SDK_INT < 31 || alarms.canScheduleExactAlarms()) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, pending)
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next, pending)
        }
    }

    /** Looks once, if it is a time worth looking, and books the next look. */
    private fun look(context: Context, done: () -> Unit) {
        scheduleWatch(context)
        if (!wantsLive(context)) return done()
        try {
            val stop = CancellationTokenSource()
            // A receiver has about ten seconds; give the fix most of them.
            Handler(Looper.getMainLooper()).postDelayed({ stop.cancel() }, 8000)
            LocationServices.getFusedLocationProviderClient(context)
                .getCurrentLocation(Priority.PRIORITY_HIGH_ACCURACY, stop.token)
                .addOnCompleteListener {
                    if (it.isSuccessful) it.result?.let { here -> check(context, here, silent = false) }
                    done()
                }
        } catch (_: SecurityException) {
            done()
        }
    }

    fun handle(context: Context, intent: Intent, done: () -> Unit = {}) {
        if (intent.action == WINDOW) return look(context, done)
        // The standing notice of 0.5 and 0.6 is gone, and so is its kind.
        if (Build.VERSION.SDK_INT >= 26) {
            context.getSystemService(NotificationManager::class.java).deleteNotificationChannel("places")
        }
        when (intent.action) {
            FIRE -> {
                fire(context)
                scheduleWatch(context) // In case the phone dropped it.
            }
            GEOFENCE -> moved(context, intent)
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
    override fun onReceive(context: Context, intent: Intent) {
        // A look at the location finishes after onReceive returns.
        if (intent.action == Nudges.WINDOW) {
            val pending = goAsync()
            Nudges.handle(context, intent) { pending.finish() }
        } else {
            Nudges.handle(context, intent)
        }
    }
}
