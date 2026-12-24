package com.kikoday.app.kikoday

import android.Manifest
import android.annotation.SuppressLint
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.graphics.BitmapFactory
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject
import java.util.Locale
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.max
import kotlin.math.min
import kotlin.math.sin
import kotlin.math.sqrt

/**
 * Strava-grade on-device Run & Walk GPS Foreground Service:
 * - Real native GPS (`LocationManager.GPS_PROVIDER` + `NETWORK_PROVIDER` fallback)
 * - Smart anti-drift, accuracy (`<= 28m`), and anti-teleport (`<= 12 m/s`) filtering
 * - Supports `run` (LARI) and `walk` (JALAN) modes with steps & per-km splits
 * - Stores last 20 completed routes strictly on-device (`balay_local_history`) -> ZERO DB bloat!
 * - Styled RemoteViews card + `setLargeIcon` Balay logo + monochrome `ic_stat_balay`
 */
class BalayRunService : Service(), LocationListener {
    companion object {
        const val CH_RUN = "balay_run"
        const val NOTIF_ID = 8201

        const val ACTION_START = "com.kikoday.app.kikoday.RUN_START"
        const val ACTION_PAUSE = "com.kikoday.app.kikoday.RUN_PAUSE"
        const val ACTION_RESUME = "com.kikoday.app.kikoday.RUN_RESUME"
        const val ACTION_STOP = "com.kikoday.app.kikoday.RUN_STOP"
        const val ACTION_TOGGLE = "com.kikoday.app.kikoday.RUN_TOGGLE"
        const val ACTION_SET_MODE = "com.kikoday.app.kikoday.RUN_SET_MODE"

        private const val PREF_NAME = "balay_run_state"
        private const val HISTORY_PREF = "balay_local_history"
        private const val MAX_TRACK_POINTS = 240

        private var rustLoaded: Boolean = false

        init {
            rustLoaded = try {
                System.loadLibrary("balay_core")
                nativeCoreApiLevel() >= 13
            } catch (_: Throwable) {
                false
            }
        }

        @JvmStatic private external fun nativeHaversineM(lat1: Double, lon1: Double, lat2: Double, lon2: Double): Double
        @JvmStatic private external fun nativeGpsStepDeltaM(prevLat: Double, prevLng: Double, prevMs: Long, lat: Double, lng: Double, curMs: Long, accM: Double, isWalk: Int): Double
        @JvmStatic private external fun nativeEstimateCalories(distanceM: Double, isWalk: Int): Int
        @JvmStatic private external fun nativeEstimateSteps(distanceM: Double, isWalk: Int): Int
        @JvmStatic private external fun nativePaceSecPerKm(elapsedSec: Int, distanceM: Double, speedMs: Double): Int
        @JvmStatic private external fun nativeCoreApiLevel(): Int

        @Volatile
        var listener: ((Map<String, Any>) -> Unit)? = null

        fun readState(ctx: Context): Map<String, Any> {
            val sp = ctx.getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE)
            val running = sp.getBoolean("running", false)
            val paused = sp.getBoolean("paused", false)
            val accumSec = sp.getInt("accum_sec", 0)
            val startedAt = sp.getLong("started_at_elapsed", 0L)
            val elapsedSec = if (running && !paused && startedAt > 0L) {
                accumSec + ((SystemClock.elapsedRealtime() - startedAt) / 1000L).toInt().coerceAtLeast(0)
            } else accumSec
            return buildSnapshot(
                runId = sp.getString("run_id", "") ?: "",
                title = sp.getString("title", "Sesi Lari") ?: "Sesi Lari",
                mode = sp.getString("mode", "run") ?: "run",
                targetKm = sp.getFloat("target_km", 4.0f).toDouble(),
                targetMin = sp.getInt("target_min", 25).coerceAtLeast(1),
                elapsedSec = elapsedSec,
                distanceMeters = sp.getFloat("distance_m", 0f).toDouble(),
                gpsStatus = sp.getString("gps_status", "Mencari GPS...") ?: "Mencari GPS...",
                accuracyM = sp.getFloat("accuracy_m", -1f).toDouble(),
                speedMs = sp.getFloat("speed_ms", 0f).toDouble(),
                trackJson = sp.getString("track_json", "[]") ?: "[]",
                splitsJson = sp.getString("splits_json", "[]") ?: "[]",
                running = running,
                paused = paused
            )
        }

        fun readLocalHistory(ctx: Context): String {
            val sp = ctx.getSharedPreferences(HISTORY_PREF, Context.MODE_PRIVATE)
            return sp.getString("items_json", "[]") ?: "[]"
        }

        private fun saveToLocalHistory(
            ctx: Context,
            title: String,
            mode: String,
            elapsedSec: Int,
            distanceMeters: Double,
            calories: Int,
            steps: Int,
            trackJson: String,
            splitsJson: String
        ) {
            if (elapsedSec < 5 && distanceMeters < 10.0) return
            try {
                val sp = ctx.getSharedPreferences(HISTORY_PREF, Context.MODE_PRIVATE)
                val arr = JSONArray(sp.getString("items_json", "[]") ?: "[]")
                val entry = JSONObject().apply {
                    put("id", System.currentTimeMillis().toString())
                    put("title", title)
                    put("mode", mode)
                    put("elapsedSeconds", elapsedSec)
                    put("distanceKm", String.format(Locale.US, "%.2f", distanceMeters / 1000.0).toDouble())
                    put("calories", calories)
                    put("steps", steps)
                    put("createdAt", System.currentTimeMillis())
                    put("trackJson", trackJson)
                    put("splitsJson", splitsJson)
                }
                val next = JSONArray()
                next.put(entry)
                for (i in 0 until min(19, arr.length())) next.put(arr.get(i))
                sp.edit().putString("items_json", next.toString()).apply()
            } catch (_: Exception) {}
        }

        private fun buildSnapshot(
            runId: String,
            title: String,
            mode: String,
            targetKm: Double,
            targetMin: Int,
            elapsedSec: Int,
            distanceMeters: Double,
            gpsStatus: String,
            accuracyM: Double,
            speedMs: Double,
            trackJson: String,
            splitsJson: String,
            running: Boolean,
            paused: Boolean
        ): Map<String, Any> {
            val distKm = distanceMeters / 1000.0
            val progress = min(1.0, distKm / max(0.1, targetKm))
            val isWalkInt = if (mode == "walk") 1 else 0
            val calories = if (rustLoaded) {
                nativeEstimateCalories(distanceMeters, isWalkInt)
            } else {
                (distKm * if (mode == "walk") 46.0 else 62.0).toInt()
            }
            val steps = if (rustLoaded) {
                nativeEstimateSteps(distanceMeters, isWalkInt)
            } else {
                (distKm * if (mode == "walk") 1320.0 else 1120.0).toInt()
            }
            val paceSecPerKm = if (rustLoaded) {
                nativePaceSecPerKm(elapsedSec.coerceAtLeast(0), distanceMeters, speedMs)
            } else {
                when {
                    distKm >= 0.02 -> (elapsedSec / distKm).toInt().coerceIn(150, 1800)
                    speedMs > 0.6 -> (1000.0 / speedMs).toInt().coerceIn(150, 1800)
                    else -> 0
                }
            }
            return mapOf(
                "runId" to runId,
                "title" to title,
                "mode" to mode,
                "targetKm" to targetKm,
                "targetMinutes" to targetMin,
                "elapsedSeconds" to elapsedSec,
                "distanceKm" to String.format(Locale.US, "%.2f", distKm).toDouble(),
                "calories" to calories,
                "steps" to steps,
                "paceSecPerKm" to paceSecPerKm,
                "progress" to progress,
                "gpsStatus" to gpsStatus,
                "accuracyM" to accuracyM,
                "speedMs" to speedMs,
                "trackJson" to trackJson,
                "splitsJson" to splitsJson,
                "running" to running,
                "paused" to paused,
                "rustEngine" to rustLoaded
            )
        }

        private fun haversineMeters(lat1: Double, lon1: Double, lat2: Double, lon2: Double): Double {
            val r = 6_371_000.0
            val dLat = Math.toRadians(lat2 - lat1)
            val dLon = Math.toRadians(lon2 - lon1)
            val a = sin(dLat / 2) * sin(dLat / 2) +
                cos(Math.toRadians(lat1)) * cos(Math.toRadians(lat2)) *
                sin(dLon / 2) * sin(dLon / 2)
            return r * (2 * atan2(sqrt(a), sqrt(1 - a)))
        }

        fun ensureChannel(ctx: Context) {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
            val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val ch = NotificationChannel(CH_RUN, "Lari & Jalan Aktif (GPS)", NotificationManager.IMPORTANCE_LOW).apply {
                description = "Live timer, jarak GPS OpenStreetMap, pace, kalori & tombol Jeda/Selesai"
                setShowBadge(false)
                enableVibration(false)
                setSound(null, null)
                lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
            }
            nm.createNotificationChannel(ch)
        }
    }

    private val handler = Handler(Looper.getMainLooper())
    private var locManager: LocationManager? = null
    private var lastValidLoc: Location? = null
    private val trackPoints = mutableListOf<Pair<Double, Double>>()
    private val splitsList = JSONArray()
    private var lastSplitKm = 0
    private var lastSplitElapsedSec = 0

    private var runId = ""
    private var title = "Sesi Lari"
    private var mode = "run" // run | walk
    private var targetKm = 4.0
    private var targetMin = 25
    private var accumSec = 0
    private var startedAtElapsed = 0L
    private var distanceMeters = 0.0
    private var gpsStatus = "Mencari GPS..."
    private var lastAccuracyM = -1.0
    private var lastSpeedMs = 0.0
    private var running = false
    private var paused = false

    private val ticker = object : Runnable {
        override fun run() {
            if (!running) return
            val snap = currentSnapshot()
            updateNotification(snap)
            listener?.invoke(snap)
            if (!paused) handler.postDelayed(this, 1000L)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        ensureChannel(this)
        when (intent?.action) {
            ACTION_START -> {
                runId = intent.getStringExtra("run_id") ?: ""
                title = intent.getStringExtra("title") ?: "Sesi Lari"
                mode = intent.getStringExtra("mode") ?: "run"
                targetKm = intent.getDoubleExtra("target_km", 4.0).coerceAtLeast(0.5)
                targetMin = intent.getIntExtra("target_min", 25).coerceAtLeast(1)
                accumSec = intent.getIntExtra("initial_sec", 0).coerceAtLeast(0)
                if (accumSec == 0) {
                    distanceMeters = 0.0
                    lastValidLoc = null
                    trackPoints.clear()
                    while (splitsList.length() > 0) splitsList.remove(0)
                    lastSplitKm = 0
                    lastSplitElapsedSec = 0
                }
                startedAtElapsed = SystemClock.elapsedRealtime()
                running = true
                paused = false
                startGpsUpdates()
                persist()
                startAsForeground(currentSnapshot())
                handler.removeCallbacks(ticker)
                handler.post(ticker)
            }

            ACTION_SET_MODE -> {
                mode = intent.getStringExtra("mode") ?: "run"
                persist()
                val snap = currentSnapshot()
                if (running) updateNotification(snap)
                listener?.invoke(snap)
            }

            ACTION_PAUSE -> pauseInternal()
            ACTION_RESUME -> resumeInternal()
            ACTION_TOGGLE -> {
                if (!running) return START_NOT_STICKY
                if (paused) resumeInternal() else pauseInternal()
            }

            ACTION_STOP -> {
                val finalElapsed = elapsedNow()
                val snap = buildSnapshot(
                    runId, title, mode, targetKm, targetMin, finalElapsed, distanceMeters,
                    gpsStatus, lastAccuracyM, lastSpeedMs, encodeTrackJson(), splitsList.toString(),
                    false, false
                )
                saveToLocalHistory(
                    this,
                    title,
                    mode,
                    finalElapsed,
                    distanceMeters,
                    (snap["calories"] as? Int) ?: 0,
                    (snap["steps"] as? Int) ?: 0,
                    encodeTrackJson(),
                    splitsList.toString()
                )
                accumSec = finalElapsed
                startedAtElapsed = 0L
                running = false
                paused = false
                stopGpsUpdates()
                persist()
                handler.removeCallbacks(ticker)
                listener?.invoke(snap)
                ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
                stopSelf()
                return START_NOT_STICKY
            }
        }
        return START_STICKY
    }

    private fun pauseInternal() {
        if (running && !paused) {
            accumSec = elapsedNow()
            startedAtElapsed = 0L
            paused = true
            lastSpeedMs = 0.0
            stopGpsUpdates()
            persist()
            handler.removeCallbacks(ticker)
            val snap = currentSnapshot()
            updateNotification(snap)
            listener?.invoke(snap)
        }
    }

    private fun resumeInternal() {
        if (running && paused) {
            startedAtElapsed = SystemClock.elapsedRealtime()
            paused = false
            lastValidLoc = null
            startGpsUpdates()
            persist()
            handler.removeCallbacks(ticker)
            handler.post(ticker)
        }
    }

    @SuppressLint("MissingPermission")
    private fun startGpsUpdates() {
        val fineOk = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
        val coarseOk = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_COARSE_LOCATION) == PackageManager.PERMISSION_GRANTED
        if (!fineOk && !coarseOk) {
            gpsStatus = "Izin Lokasi nonaktif"
            return
        }
        gpsStatus = "Mencari GPS..."
        try {
            val lm = getSystemService(Context.LOCATION_SERVICE) as LocationManager
            locManager = lm
            if (fineOk && lm.isProviderEnabled(LocationManager.GPS_PROVIDER)) {
                lm.requestLocationUpdates(LocationManager.GPS_PROVIDER, 1000L, 1.5f, this, Looper.getMainLooper())
            }
            if (lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER)) {
                lm.requestLocationUpdates(LocationManager.NETWORK_PROVIDER, 3000L, 4.0f, this, Looper.getMainLooper())
            }
        } catch (_: Exception) {
            gpsStatus = "GPS tidak tersedia"
        }
    }

    private fun stopGpsUpdates() {
        try { locManager?.removeUpdates(this) } catch (_: Exception) {}
    }

    override fun onLocationChanged(location: Location) {
        if (!running || paused) return
        val acc = location.accuracy.toDouble()
        lastAccuracyM = acc
        if (acc <= 0.0 || acc > 28.0) {
            gpsStatus = "GPS Lemah (±${acc.toInt()}m)"
            return
        }
        gpsStatus = if (acc <= 10.0) "GPS Akurat (±${acc.toInt()}m)" else "GPS Stabil (±${acc.toInt()}m)"

        val prev = lastValidLoc
        if (prev != null) {
            val isWalkInt = if (mode == "walk") 1 else 0
            val deltaM = if (rustLoaded) {
                nativeGpsStepDeltaM(
                    prev.latitude, prev.longitude, prev.time,
                    location.latitude, location.longitude, location.time,
                    acc, isWalkInt
                )
            } else {
                val rawD = haversineMeters(prev.latitude, prev.longitude, location.latitude, location.longitude)
                val dtSec = ((location.time - prev.time) / 1000.0).coerceAtLeast(0.5)
                val maxSpd = if (mode == "walk") 6.0 else 12.0
                if (rawD < max(2.2, acc * 0.42) || (rawD / dtSec) > maxSpd) -1.0 else rawD
            }
            if (deltaM < 0.0) return

            val dtSec = ((location.time - prev.time) / 1000.0).coerceAtLeast(0.5)
            val calcSpeed = deltaM / dtSec
            distanceMeters += deltaM
            lastSpeedMs = if (location.hasSpeed() && location.speed > 0.35f) location.speed.toDouble() else calcSpeed

            // Automatic per-km split marker saved locally!
            val currentKmInt = (distanceMeters / 1000.0).toInt()
            if (currentKmInt > lastSplitKm) {
                val nowElapsed = elapsedNow()
                val splitSec = nowElapsed - lastSplitElapsedSec
                lastSplitKm = currentKmInt
                lastSplitElapsedSec = nowElapsed
                splitsList.put(JSONObject().apply {
                    put("km", currentKmInt)
                    put("sec", splitSec)
                    put("lat", location.latitude)
                    put("lng", location.longitude)
                })
            }
        }

        lastValidLoc = location
        appendTrackPoint(location.latitude, location.longitude)
        persist()
    }

    private fun appendTrackPoint(lat: Double, lng: Double) {
        trackPoints.add(Pair(lat, lng))
        if (trackPoints.size > MAX_TRACK_POINTS) {
            val compact = mutableListOf<Pair<Double, Double>>()
            for (i in trackPoints.indices step 2) compact.add(trackPoints[i])
            if (compact.last() != trackPoints.last()) compact.add(trackPoints.last())
            trackPoints.clear()
            trackPoints.addAll(compact)
        }
    }

    private fun encodeTrackJson(): String {
        val arr = JSONArray()
        for (p in trackPoints) {
            val pt = JSONArray()
            pt.put(String.format(Locale.US, "%.5f", p.first).toDouble())
            pt.put(String.format(Locale.US, "%.5f", p.second).toDouble())
            arr.put(pt)
        }
        return arr.toString()
    }

    override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) {}
    override fun onProviderEnabled(provider: String) {}
    override fun onProviderDisabled(provider: String) {
        if (provider == LocationManager.GPS_PROVIDER) gpsStatus = "GPS mati — aktifkan lokasi"
    }

    private fun elapsedNow(): Int =
        if (running && !paused && startedAtElapsed > 0L) {
            accumSec + ((SystemClock.elapsedRealtime() - startedAtElapsed) / 1000L).toInt().coerceAtLeast(0)
        } else accumSec

    private fun currentSnapshot(): Map<String, Any> = buildSnapshot(
        runId, title, mode, targetKm, targetMin, elapsedNow(), distanceMeters,
        gpsStatus, lastAccuracyM, lastSpeedMs, encodeTrackJson(), splitsList.toString(),
        running, paused
    )

    private fun persist() {
        getSharedPreferences(PREF_NAME, Context.MODE_PRIVATE).edit()
            .putString("run_id", runId)
            .putString("title", title)
            .putString("mode", mode)
            .putFloat("target_km", targetKm.toFloat())
            .putInt("target_min", targetMin)
            .putInt("accum_sec", accumSec)
            .putLong("started_at_elapsed", startedAtElapsed)
            .putFloat("distance_m", distanceMeters.toFloat())
            .putString("gps_status", gpsStatus)
            .putFloat("accuracy_m", lastAccuracyM.toFloat())
            .putFloat("speed_ms", lastSpeedMs.toFloat())
            .putString("track_json", encodeTrackJson())
            .putString("splits_json", splitsList.toString())
            .putBoolean("running", running)
            .putBoolean("paused", paused)
            .apply()
    }

    private fun formatTime(sec: Int): String {
        val h = sec / 3600
        val m = (sec % 3600) / 60
        val s = sec % 60
        return if (h > 0) String.format(Locale.US, "%d:%02d:%02d", h, m, s)
        else String.format(Locale.US, "%02d:%02d", m, s)
    }

    private fun buildNotification(snap: Map<String, Any>): android.app.Notification {
        val elapsed = (snap["elapsedSeconds"] as? Int) ?: 0
        val dist = (snap["distanceKm"] as? Double) ?: 0.0
        val cal = (snap["calories"] as? Int) ?: 0
        val paceSec = (snap["paceSecPerKm"] as? Int) ?: 0
        val rawPct = (((snap["progress"] as? Double) ?: 0.0) * 100.0).toInt()
        val progressPct = if (running && rawPct < 4) 4 else rawPct.coerceIn(0, 100)
        val paceText = if (paceSec > 0) "${paceSec / 60}:${String.format(Locale.US, "%02d", paceSec % 60)} /km" else "--:-- /km"
        val distText = String.format(Locale.US, "%.2f / %.1f km", dist, targetKm)
        val modePrefix = if (mode == "walk") "JALAN" else "LARI"
        val statusTitle = if (paused) "$modePrefix • $title (Jeda)" else "$modePrefix • $title"

        val openIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NEW_TASK
            putExtra("balay_action", "open_run")
            putExtra("run_id", runId)
        }
        val contentPi = PendingIntent.getActivity(
            this, NOTIF_ID, openIntent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val togglePi = PendingIntent.getService(
            this, NOTIF_ID + 1,
            Intent(this, BalayRunService::class.java).apply { action = ACTION_TOGGLE },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val stopPi = PendingIntent.getService(
            this, NOTIF_ID + 2,
            Intent(this, BalayRunService::class.java).apply { action = ACTION_STOP },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val compact = RemoteViews(packageName, R.layout.notif_run_compact).apply {
            setTextViewText(R.id.nr_title, statusTitle)
            setTextViewText(R.id.nr_timer, formatTime(elapsed))
            setProgressBar(R.id.nr_progress, 100, progressPct, false)
            setTextViewText(R.id.nr_sub, "$distText • $gpsStatus")
        }

        val expanded = RemoteViews(packageName, R.layout.notif_run_expanded).apply {
            setTextViewText(R.id.nre_title, statusTitle)
            setTextViewText(R.id.nre_gps, if (paused) "Dijeda" else gpsStatus)
            setTextViewText(R.id.nre_timer, formatTime(elapsed))
            setProgressBar(R.id.nre_progress, 100, progressPct, false)
            setTextViewText(R.id.nre_dist, distText)
            setTextViewText(R.id.nre_pace, paceText)
            setTextViewText(R.id.nre_cal, "$cal kkal")
            setTextViewText(R.id.nre_btn_toggle, if (paused) "Lanjut" else "Jeda")
            setOnClickPendingIntent(R.id.nre_btn_toggle, togglePi)
            setOnClickPendingIntent(R.id.nre_btn_stop, stopPi)
        }

        val logoBmp = try {
            BitmapFactory.decodeResource(resources, R.drawable.balay_notif_logo)
        } catch (_: Exception) { null }

        return NotificationCompat.Builder(this, CH_RUN)
            .setSmallIcon(R.drawable.ic_stat_balay)
            .setLargeIcon(logoBmp)
            .setColor(0xFF6C5CE7.toInt())
            .setBadgeIconType(NotificationCompat.BADGE_ICON_LARGE)
            .setCustomContentView(compact)
            .setCustomBigContentView(expanded)
            .setCustomHeadsUpContentView(expanded)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setCategory(NotificationCompat.CATEGORY_WORKOUT)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setContentIntent(contentPi)
            .build()
    }

    private fun startAsForeground(snap: Map<String, Any>) {
        val notif = buildNotification(snap)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
                ServiceCompat.startForeground(this, NOTIF_ID, notif, ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
            } else {
                startForeground(NOTIF_ID, notif)
            }
        } catch (_: Exception) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(NOTIF_ID, notif)
        }
    }

    private fun updateNotification(snap: Map<String, Any>) {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(NOTIF_ID, buildNotification(snap))
    }

    override fun onDestroy() {
        handler.removeCallbacks(ticker)
        stopGpsUpdates()
        super.onDestroy()
    }
}
