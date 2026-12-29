package com.mithqal.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.Looper
import com.google.android.gms.location.LocationCallback
import com.google.android.gms.location.LocationRequest
import com.google.android.gms.location.LocationResult
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.Priority

/**
 * Watches the saved places ourselves. Geofences alone come late, or never on
 * phones that save battery hard, so around the prayers and the work hours this
 * keeps the location coming: often near a place, rarely far from all of them.
 */
class PlaceService : Service() {
    private var pace = 0L

    private val heard = object : LocationCallback() {
        override fun onLocationResult(result: LocationResult) {
            if (!Nudges.wantsLive(this@PlaceService)) {
                stopSelf()
                return
            }
            val here = result.lastLocation ?: return
            val metres = Nudges.check(this@PlaceService, here, silent = false) ?: return
            listen(if (metres > 800f) 120_000L else 20_000L)
        }
    }

    private fun listen(every: Long) {
        if (every == pace) return
        pace = every
        val request = LocationRequest.Builder(Priority.PRIORITY_HIGH_ACCURACY, every)
            .setMinUpdateIntervalMillis(every / 2)
            .build()
        try {
            LocationServices.getFusedLocationProviderClient(this)
                .requestLocationUpdates(request, heard, Looper.getMainLooper())
        } catch (_: SecurityException) {
            stopSelf()
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        try {
            if (Build.VERSION.SDK_INT >= 29) {
                startForeground(ID, notice(), ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION)
            } else {
                startForeground(ID, notice())
            }
        } catch (_: Exception) {
            stopSelf()
            return START_NOT_STICKY
        }
        if (!Nudges.wantsLive(this)) {
            stopSelf()
            return START_NOT_STICKY
        }
        listen(if (pace == 0L) 20_000L else pace)
        return START_STICKY
    }

    override fun onDestroy() {
        pace = 0L
        LocationServices.getFusedLocationProviderClient(this).removeLocationUpdates(heard)
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    private fun notice(): Notification {
        if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL, getString(R.string.channel_places), NotificationManager.IMPORTANCE_MIN),
            )
        }
        val open = PendingIntent.getActivity(
            this, 401, Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CHANNEL) else Notification.Builder(this)
        return builder.setSmallIcon(R.drawable.ic_stat)
            .setContentTitle(getString(R.string.places_notice))
            .setContentIntent(open)
            .setOngoing(true)
            .build()
    }

    companion object {
        private const val CHANNEL = "places"
        private const val ID = 700

        /** Starts or stops the service to match what was chosen. */
        fun sync(context: Context) {
            Nudges.scheduleWatch(context)
            val intent = Intent(context, PlaceService::class.java)
            if (!Nudges.wantsLive(context)) {
                context.stopService(intent)
                return
            }
            try {
                if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(intent) else context.startService(intent)
            } catch (_: Exception) {
                // Android refused a start from the background; the next one tries again.
            }
        }
    }
}
