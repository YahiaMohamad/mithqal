package com.mithqal.app

import android.Manifest
import android.content.ActivityNotFoundException
import android.provider.MediaStore
import kotlin.concurrent.thread
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import com.google.android.gms.location.LocationServices
import com.google.android.gms.location.Priority
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var launchCategory: Int? = null
    private var launchCard: String? = null
    private var permissionResult: MethodChannel.Result? = null
    private val account by lazy { Account(this) }
    private var imageResult: MethodChannel.Result? = null

    /** The system picker: no storage permission needed. */
    private fun pickImage(result: MethodChannel.Result) {
        imageResult?.success(null)
        imageResult = result
        val intent = if (Build.VERSION.SDK_INT >= 33) {
            Intent(MediaStore.ACTION_PICK_IMAGES)
        } else {
            Intent(Intent.ACTION_GET_CONTENT).addCategory(Intent.CATEGORY_OPENABLE)
        }
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent.setType("image/*"), PICK_IMAGE)
        } catch (_: ActivityNotFoundException) {
            imageResult = null
            result.success(null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK_IMAGE) {
            @Suppress("DEPRECATION")
            return super.onActivityResult(requestCode, resultCode, data)
        }
        val result = imageResult ?: return
        imageResult = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) return result.success(null)
        thread {
            val encoded = Pictures.shrink(this, uri)
            runOnUiThread { result.success(encoded) }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        launchCategory = category(intent)
        launchCard = card(intent)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "mithqal/native")
        channel?.setMethodCallHandler(::handle)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        category(intent)?.let { channel?.invokeMethod("openCategory", it) }
        card(intent)?.let { channel?.invokeMethod("openCard", it) }
    }

    /** What a tapped reminder said. */
    private fun card(intent: Intent?): String? {
        if (intent == null || intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        return intent.getStringExtra("card").also { intent.removeExtra("card") }
    }

    /** Shortcuts pass the extra as text, the widget and reminders as a number. */
    @Suppress("DEPRECATION")
    private fun category(intent: Intent?): Int? {
        // Coming back from "recents" must not reopen the old shortcut.
        if (intent == null || intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return null
        val id = intent.extras?.get("category")?.toString()?.toIntOrNull()
        id?.let { Reminders.cancelShown(this, it) }
        return id
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "takeLaunchCard" -> result.success(launchCard.also { launchCard = null })
            "takeLaunchCategory" -> result.success(launchCategory.also { launchCategory = null })
            "keepScreenOn" -> {
                val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                if (call.arguments == true) window.addFlags(flag) else window.clearFlags(flag)
                result.success(null)
            }
            "share" -> {
                val send = Intent(Intent.ACTION_SEND).setType("text/plain")
                    .putExtra(Intent.EXTRA_TEXT, call.arguments as String)
                start(Intent.createChooser(send, null))
                result.success(null)
            }
            "shareImage" -> {
                val dir = File(cacheDir, "share").apply { mkdirs() }
                val png = File(dir, "mithqal.png").apply { writeBytes(call.arguments as ByteArray) }
                val uri = FileProvider.getUriForFile(this, "$packageName.files", png)
                val send = Intent(Intent.ACTION_SEND).setType("image/png")
                    .putExtra(Intent.EXTRA_STREAM, uri)
                    .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                send.clipData = android.content.ClipData.newRawUri(null, uri)
                start(Intent.createChooser(send, null).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
                result.success(null)
            }
            "openUrl" -> {
                view(call.arguments as String)
                result.success(null)
            }
            "openApp" -> {
                val launch = packageManager.getLaunchIntentForPackage(call.argument<String>("package")!!)
                if (launch != null) start(launch) else view(call.argument<String>("url")!!)
                result.success(null)
            }
            "appVersion" -> result.success(versionOf(call.arguments as String))
            "account" -> result.success(account.state())
            "signIn" -> account.signIn { result.success(it) }
            "signOut" -> {
                account.signOut()
                result.success(null)
            }
            "filesDir" -> result.success(filesDir.path)
            "device" -> result.success(
                "${Build.MANUFACTURER} ${Build.MODEL}, Android ${Build.VERSION.RELEASE}",
            )
            "phoneId" -> thread {
                val id = FamilyId.get(applicationContext)
                runOnUiThread { result.success(id) }
            }
            "pickImage" -> pickImage(result)
            "shrinkImage" -> thread {
                val encoded = Pictures.shrink(call.arguments as ByteArray)
                runOnUiThread { result.success(encoded) }
            }
            "versionName" -> result.success(packageManager.getPackageInfo(packageName, 0).versionName)
            "requestNotifications" -> requestNotifications(result)
            "locationState" -> result.success(locationState())
            "requestLocation" -> requestLocation(result, call.arguments == true)
            "currentLocation" -> currentLocation(result)
            "places" -> result.success(Nudges.places(this))
            "inside" -> inside(result)
            "allowBattery" -> {
                start(
                    Intent(
                        Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                        Uri.parse("package:$packageName"),
                    ),
                )
                result.success(null)
            }
            "setPlaces" -> {
                call.argument<String>("inside")?.let { Nudges.markInside(this, it) }
                Nudges.savePlaces(this, call.argument("places")!!)
                result.success(null)
            }
            "setNudges" -> {
                Nudges.save(this, call.arguments as String)
                result.success(null)
            }
            "setReminder" -> {
                Reminders.save(
                    this, call.argument("slot")!!, call.argument("on")!!, call.argument("minute")!!,
                    call.argument("title")!!, call.argument("body")!!, call.argument("category")!!,
                )
                result.success(true)
            }
            "versionCode" -> result.success(versionOf(packageName))
            "canInstall" -> result.success(Build.VERSION.SDK_INT < 26 || packageManager.canRequestPackageInstalls())
            "openInstallSettings" -> {
                if (Build.VERSION.SDK_INT >= 26) {
                    start(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:$packageName")))
                }
                result.success(null)
            }
            "download" -> download(
                call.argument("url")!!, call.argument("sha256")!!, call.argument<Number>("size")!!.toLong(),
                call.argument<String>("package"), result,
            )
            "install" -> {
                val apk = File(call.arguments as String)
                val uri = FileProvider.getUriForFile(this, "$packageName.files", apk)
                start(
                    Intent(Intent.ACTION_VIEW)
                        .setDataAndType(uri, "application/vnd.android.package-archive")
                        .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION),
                )
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun start(intent: Intent) {
        try {
            startActivity(intent)
        } catch (_: Exception) {
            // No app can handle it; there is nothing useful to do.
        }
    }

    /** Null when not installed. Needs the package listed in <queries>. */
    private fun versionOf(name: String): Int? = try {
        val info = packageManager.getPackageInfo(name, 0)
        @Suppress("DEPRECATION")
        if (Build.VERSION.SDK_INT >= 28) info.longVersionCode.toInt() else info.versionCode
    } catch (_: PackageManager.NameNotFoundException) {
        null
    }

    private fun view(url: String) = start(Intent(Intent.ACTION_VIEW, Uri.parse(url)))

    private fun notificationsEnabled() =
        getSystemService(NotificationManager::class.java).areNotificationsEnabled()

    private fun requestNotifications(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 33 ||
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        ) {
            result.success(notificationsEnabled())
            return
        }
        permissionResult?.success(false)
        permissionResult = result
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7)
    }

    private var locationResult: MethodChannel.Result? = null

    private fun locationState() =
        mapOf(
            "fine" to Nudges.hasLocation(this),
            "background" to Nudges.hasBackground(this),
            "battery" to getSystemService(PowerManager::class.java).isIgnoringBatteryOptimizations(packageName),
        )

    /** Android wants the two asked apart: first while open, then always. */
    private fun requestLocation(result: MethodChannel.Result, background: Boolean) {
        val wanted = if (!background) {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION)
        } else if (Build.VERSION.SDK_INT >= 29) {
            arrayOf(Manifest.permission.ACCESS_BACKGROUND_LOCATION)
        } else {
            return result.success(locationState())
        }
        locationResult?.success(locationState())
        locationResult = result
        requestPermissions(wanted, 8)
    }

    /** Where we are now, not where the last geofence event left us. */
    private fun inside(result: MethodChannel.Result) {
        Nudges.watch(this) // The system drops geofences now and then.
        fun answer() = result.success(Nudges.insideTypes(this))
        if (!Nudges.hasLocation(this)) return answer()
        try {
            LocationServices.getFusedLocationProviderClient(this)
                .getCurrentLocation(Priority.PRIORITY_HIGH_ACCURACY, null)
                .addOnCompleteListener {
                    if (it.isSuccessful) it.result?.let { here -> Nudges.check(this, here, silent = true) }
                    answer()
                }
        } catch (_: SecurityException) {
            answer()
        }
    }

    private fun currentLocation(result: MethodChannel.Result) {
        if (!Nudges.hasLocation(this)) return result.success(null)
        try {
            LocationServices.getFusedLocationProviderClient(this)
                .getCurrentLocation(Priority.PRIORITY_HIGH_ACCURACY, null)
                .addOnCompleteListener {
                    val here = if (it.isSuccessful) it.result else null
                    result.success(here?.let { l -> mapOf("lat" to l.latitude, "lng" to l.longitude) })
                }
        } catch (_: SecurityException) {
            result.success(null)
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 8) {
            Nudges.watch(this)
            locationResult?.success(locationState())
            locationResult = null
            return
        }
        if (requestCode != 7) return
        permissionResult?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        permissionResult = null
    }

    /**
     * Downloads a release and checks its hash. Without [app] it is our own
     * update; with it, one of our other apps, whose package must match too.
     */
    private fun download(url: String, sha256: String, size: Long, app: String?, result: MethodChannel.Result) {
        if (app != null &&
            (!url.startsWith("https://github.com/YahiaMohamad/") || !app.matches(Regex("[A-Za-z0-9_.]+")))
        ) {
            result.error("source", null, null)
            return
        }
        val updates = File(cacheDir, "updates")
        val dir = if (app == null) updates else File(updates, "family")
        dir.mkdirs()
        if (app == null) dir.listFiles()?.forEach { if (it.isFile) it.delete() }
        val out = File(dir, if (app == null) "mithqal.apk" else "$app.apk")
        if (app != null) out.delete()
        if (size > 0 && dir.usableSpace < size * 2) {
            result.error("space", null, null)
            return
        }
        Thread {
            var failure: String? = null
            try {
                val digest = MessageDigest.getInstance("SHA-256")
                val connection = URL(url).openConnection() as HttpURLConnection
                connection.connectTimeout = 15_000
                connection.readTimeout = 30_000
                try {
                    if (connection.responseCode !in 200..299) throw IOException("HTTP")
                    val total = connection.contentLength.toLong().takeIf { it > 0 } ?: size
                    connection.inputStream.use { input ->
                        out.outputStream().use { output ->
                            val buffer = ByteArray(64 * 1024)
                            var done = 0L
                            var shown = 0.0
                            while (true) {
                                val n = input.read(buffer)
                                if (n < 0) break
                                output.write(buffer, 0, n)
                                digest.update(buffer, 0, n)
                                done += n
                                val progress = if (total > 0) (done.toDouble() / total).coerceAtMost(1.0) else 0.0
                                if (progress - shown >= 0.01) {
                                    shown = progress
                                    runOnUiThread {
                                        if (app == null) {
                                            channel?.invokeMethod("downloadProgress", progress)
                                        } else {
                                            channel?.invokeMethod(
                                                "familyProgress",
                                                mapOf("id" to app, "progress" to progress),
                                            )
                                        }
                                    }
                                }
                            }
                        }
                    }
                } finally {
                    connection.disconnect()
                }
                val got = digest.digest().joinToString("") { "%02x".format(it) }
                if (!got.equals(sha256, ignoreCase = true)) {
                    failure = "hash"
                } else if (app != null && packageManager.getPackageArchiveInfo(out.path, 0)?.packageName != app) {
                    failure = "package"
                }
            } catch (_: Exception) {
                failure = "network"
            }
            runOnUiThread {
                if (failure == null) {
                    result.success(out.path)
                } else {
                    out.delete()
                    result.error(failure!!, null, null)
                }
            }
        }.start()
    }

    companion object {
        private const val PICK_IMAGE = 4101

        fun open(context: Context, category: Int): Intent =
            Intent(context, MainActivity::class.java)
                .setAction("mithqal.OPEN.$category")
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
                .putExtra("category", category)
    }
}
