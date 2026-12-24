package com.kikoday.app.kikoday

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.provider.Settings
import android.view.ViewGroup
import android.webkit.JavascriptInterface
import android.webkit.MimeTypeMap
import android.webkit.PermissionRequest
import android.webkit.WebChromeClient
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val updaterChannel = "balay/updater"
    private val updaterEvents = "balay/updater_progress"
    private val notifyChannel = "balay/notify"
    private val callChannel = "balay/call"
    private val callEvents = "balay/call_events"
    private val runChannel = "balay/run"
    private val runEvents = "balay/run_events"
    private val filesChannel = "balay/files"

    private val executor = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var progressSink: EventChannel.EventSink? = null
    private var callSink: EventChannel.EventSink? = null
    private var runSink: EventChannel.EventSink? = null
    private var callWebView: WebView? = null
    private var pendingCallUrl: String? = null
    private var pendingRunIntent: Intent? = null
    private var pendingActionMap: Map<String, Any>? = null
    private var pendingFileResult: MethodChannel.Result? = null
    private var pendingUploadUrl: String = ""
    private var pendingUploadToken: String = ""

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        BalayNotifyHelper.ensureChannels(this)
        captureIntentAction(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureIntentAction(intent)
    }

    private fun captureIntentAction(intent: Intent?) {
        val action = intent?.getStringExtra("balay_action") ?: return
        val map = mutableMapOf<String, Any>("action" to action)
        if (action == "call_accept") {
            map["callId"] = intent.getIntExtra("call_id", 0)
            map["callerName"] = intent.getStringExtra("caller_name") ?: "Teman"
            map["callerColor"] = intent.getStringExtra("caller_color") ?: "#98DCF5"
            BalayNotifyHelper.cancelNotification(this, 7700 + (intent.getIntExtra("call_id", 0) % 100))
        } else if (action == "open_thread") {
            map["threadId"] = intent.getIntExtra("thread_id", 0)
        } else if (action == "open_run") {
            map["runId"] = intent.getStringExtra("run_id") ?: ""
        }
        pendingActionMap = map
        mainHandler.post { callSink?.success(map) }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        flutterEngine.platformViewsController.registry
            .registerViewFactory("balay/osm_map", BalayOsmMapFactory(flutterEngine.dartExecutor.binaryMessenger))

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, updaterEvents)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) { progressSink = events }
                override fun onCancel(arguments: Any?) { progressSink = null }
            })

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, callEvents)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) { callSink = events }
                override fun onCancel(arguments: Any?) { callSink = null }
            })

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, runEvents)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    runSink = events
                    BalayRunService.listener = { snap ->
                        mainHandler.post { runSink?.success(snap) }
                    }
                    runSink?.success(BalayRunService.readState(this@MainActivity))
                }
                override fun onCancel(arguments: Any?) {
                    runSink = null
                    BalayRunService.listener = null
                }
            })

        // 0. Background Foreground Run Workout Service Channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, runChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startRun" -> {
                        val i = Intent(this, BalayRunService::class.java).apply {
                            action = BalayRunService.ACTION_START
                            putExtra("run_id", call.argument<String>("runId") ?: "")
                            putExtra("title", call.argument<String>("title") ?: "Sesi Lari")
                            putExtra("mode", call.argument<String>("mode") ?: "run")
                            putExtra("target_km", (call.argument<Number>("targetKm")?.toDouble()) ?: 4.0)
                            putExtra("target_min", (call.argument<Number>("targetMinutes")?.toInt()) ?: 25)
                            putExtra("initial_sec", (call.argument<Number>("initialSeconds")?.toInt()) ?: 0)
                        }
                        val hasLoc = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
                        if (!hasLoc) {
                            pendingRunIntent = i
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION),
                                4040
                            )
                        } else {
                            startRunServiceIntent(i)
                        }
                        result.success(true)
                    }
                    "pauseRun" -> {
                        val i = Intent(this, BalayRunService::class.java).apply { action = BalayRunService.ACTION_PAUSE }
                        startService(i)
                        result.success(true)
                    }
                    "resumeRun" -> {
                        val i = Intent(this, BalayRunService::class.java).apply { action = BalayRunService.ACTION_RESUME }
                        startService(i)
                        result.success(true)
                    }
                    "stopRun" -> {
                        val snap = BalayRunService.readState(this)
                        val i = Intent(this, BalayRunService::class.java).apply { action = BalayRunService.ACTION_STOP }
                        startService(i)
                        result.success(snap)
                    }
                    "getRunState" -> {
                        result.success(BalayRunService.readState(this))
                    }
                    "setMode" -> {
                        val m = call.argument<String>("mode") ?: "run"
                        val i = Intent(this, BalayRunService::class.java).apply {
                            action = BalayRunService.ACTION_SET_MODE
                            putExtra("mode", m)
                        }
                        startService(i)
                        result.success(true)
                    }
                    "getLocalHistory" -> {
                        result.success(BalayRunService.readLocalHistory(this))
                    }
                    else -> result.notImplemented()
                }
            }

        // 1. Auto-Updater Channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, updaterChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getAppVersion" -> {
                        try {
                            val pm = packageManager
                            val pInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                                pm.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(0))
                            } else {
                                @Suppress("DEPRECATION")
                                pm.getPackageInfo(packageName, 0)
                            }
                            val vCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                pInfo.longVersionCode.toInt()
                            } else {
                                @Suppress("DEPRECATION")
                                pInfo.versionCode
                            }
                            result.success(
                                mapOf(
                                    "versionName" to (pInfo.versionName ?: "7.0.0"),
                                    "versionCode" to vCode,
                                    "packageName" to packageName
                                )
                            )
                        } catch (e: Exception) {
                            result.error("VERSION_ERR", e.message, null)
                        }
                    }

                    "canInstallPackages" -> {
                        val ok = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            packageManager.canRequestPackageInstalls()
                        } else true
                        result.success(ok)
                    }

                    "openInstallPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                        }
                        result.success(true)
                    }

                    "downloadAndInstall" -> {
                        val apkUrl = call.argument<String>("url") ?: ""
                        if (!apkUrl.startsWith("https://")) {
                            result.error("INVALID_URL", "URL update harus HTTPS.", null)
                            return@setMethodCallHandler
                        }
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                            !packageManager.canRequestPackageInstalls()
                        ) {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success("need_permission")
                            return@setMethodCallHandler
                        }
                        downloadApkAndInstall(apkUrl, result)
                    }

                    else -> result.notImplemented()
                }
            }

        // 2. Real Android System Notifications & Alarms Channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, notifyChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestPermissions" -> {
                        val perms = mutableListOf<String>()
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
                            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                        ) {
                            perms.add(Manifest.permission.POST_NOTIFICATIONS)
                        }
                        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                            perms.add(Manifest.permission.RECORD_AUDIO)
                        }
                        if (perms.isNotEmpty()) {
                            ActivityCompat.requestPermissions(this, perms.toTypedArray(), 2026)
                        }
                        result.success(true)
                    }

                    "hasNotificationPermission" -> {
                        val ok = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
                        } else true
                        result.success(ok)
                    }

                    "showNotification" -> {
                        val ch = call.argument<String>("channel") ?: BalayNotifyHelper.CH_REMINDERS
                        val id = call.argument<Int>("id") ?: (System.currentTimeMillis() % 10000).toInt()
                        val title = call.argument<String>("title") ?: "Balay"
                        val body = call.argument<String>("body") ?: ""
                        val isCall = call.argument<Boolean>("isCall") ?: false
                        val callId = call.argument<Int>("callId") ?: 0
                        val callerName = call.argument<String>("callerName") ?: ""
                        val callerColor = call.argument<String>("callerColor") ?: "#98DCF5"
                        val threadId = call.argument<Int>("threadId") ?: 0
                        BalayNotifyHelper.showNotification(
                            this, ch, id, title, body, isCall, callId, callerName, callerColor, threadId
                        )
                        result.success(true)
                    }

                    "cancelNotification" -> {
                        val id = call.argument<Int>("id") ?: 0
                        BalayNotifyHelper.cancelNotification(this, id)
                        result.success(true)
                    }

                    "scheduleReminder" -> {
                        val id = call.argument<Int>("id") ?: 500
                        val title = call.argument<String>("title") ?: "Pengingat Balay"
                        val body = call.argument<String>("body") ?: ""
                        val triggerMillis = (call.argument<Number>("triggerMillis")?.toLong()) ?: (System.currentTimeMillis() + 5000L)
                        BalayNotifyHelper.scheduleReminder(this, id, title, body, triggerMillis)
                        result.success(true)
                    }

                    "cancelReminder" -> {
                        val id = call.argument<Int>("id") ?: 0
                        BalayNotifyHelper.cancelReminder(this, id)
                        result.success(true)
                    }

                    "startBackgroundPoll" -> {
                        BalayNotifyHelper.scheduleNextPoll(this, 60_000L)
                        result.success(true)
                    }

                    "consumeInitialAction" -> {
                        val a = pendingActionMap
                        pendingActionMap = null
                        result.success(a)
                    }

                    else -> result.notImplemented()
                }
            }

        // 3. Embedded Headless WebRTC Audio Engine Channel
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, callChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startCallEngine" -> {
                        val url = call.argument<String>("url") ?: ""
                        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                            pendingCallUrl = url
                            ActivityCompat.requestPermissions(this, arrayOf(Manifest.permission.RECORD_AUDIO), 3030)
                            result.success("requesting_mic")
                        } else {
                            mainHandler.post { launchCallWebView(url) }
                            result.success("started")
                        }
                    }

                    "toggleMute" -> {
                        mainHandler.post {
                            callWebView?.evaluateJavascript("window.toggleMute && window.toggleMute()", null)
                        }
                        result.success(true)
                    }

                    "setSpeaker" -> {
                        val on = call.argument<Boolean>("on") ?: false
                        setSpeakerMode(on)
                        result.success(on)
                    }

                    "stopCallEngine" -> {
                        mainHandler.post { destroyCallWebView() }
                        result.success(true)
                    }

                    else -> result.notImplemented()
                }
            }

        // 4. Native 10 MB Photo & File Picker + Multipart Uploader
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, filesChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickAndUpload" -> {
                        val kind = call.argument<String>("kind") ?: "image"
                        pendingUploadUrl = call.argument<String>("uploadUrl")
                            ?: "https://humble-lavenderblush-eagle-95.hostingersite.com/api/uploads"
                        pendingUploadToken = call.argument<String>("token") ?: ""
                        pendingFileResult = result
                        val intent = Intent(Intent.ACTION_GET_CONTENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = if (kind == "image") "image/*" else "*/*"
                        }
                        try {
                            @Suppress("DEPRECATION")
                            startActivityForResult(
                                Intent.createChooser(intent, if (kind == "image") "Pilih Foto (Maks 10 MB)" else "Pilih File (Maks 10 MB)"),
                                5050
                            )
                        } catch (e: Exception) {
                            pendingFileResult = null
                            result.error("PICK_ERR", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 5050) {
            val res = pendingFileResult ?: return
            pendingFileResult = null
            val uri = data?.data
            if (resultCode != RESULT_OK || uri == null) {
                res.success(mapOf("ok" to false, "cancelled" to true))
                return
            }
            val uploadUrl = pendingUploadUrl
            val token = pendingUploadToken
            executor.execute {
                try {
                    val maxBytes = 10L * 1024L * 1024L
                    var name = "lampiran"
                    var size = -1L
                    contentResolver.query(uri, null, null, null, null)?.use { c ->
                        if (c.moveToFirst()) {
                            val ni = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                            val si = c.getColumnIndex(OpenableColumns.SIZE)
                            if (ni >= 0) name = c.getString(ni) ?: name
                            if (si >= 0) size = c.getLong(si)
                        }
                    }
                    if (size > maxBytes) {
                        mainHandler.post { res.success(mapOf("ok" to false, "error" to "Ukuran file melebihi batas maksimal 10 MB.")) }
                        return@execute
                    }
                    val mime = contentResolver.getType(uri) ?: "application/octet-stream"
                    if (!name.contains('.')) {
                        val ext = MimeTypeMap.getSingleton().getExtensionFromMimeType(mime) ?: "bin"
                        name = "$name.$ext"
                    }
                    val tmp = File(cacheDir, "upload_${System.currentTimeMillis()}_$name")
                    var copied = 0L
                    contentResolver.openInputStream(uri)?.use { input ->
                        FileOutputStream(tmp).use { output ->
                            val buf = ByteArray(16 * 1024)
                            while (true) {
                                val n = input.read(buf)
                                if (n == -1) break
                                copied += n
                                if (copied > maxBytes) {
                                    output.close()
                                    tmp.delete()
                                    mainHandler.post { res.success(mapOf("ok" to false, "error" to "Ukuran file melebihi batas maksimal 10 MB.")) }
                                    return@execute
                                }
                                output.write(buf, 0, n)
                            }
                            output.flush()
                        }
                    } ?: throw Exception("Gagal membaca file.")

                    // Upload via multipart/form-data
                    val boundary = "----BalayBoundary${System.currentTimeMillis()}"
                    val conn = (URL(uploadUrl).openConnection() as HttpURLConnection).apply {
                        requestMethod = "POST"
                        doOutput = true
                        connectTimeout = 20000
                        readTimeout = 60000
                        setRequestProperty("Authorization", "Bearer $token")
                        setRequestProperty("Content-Type", "multipart/form-data; boundary=$boundary")
                    }
                    conn.outputStream.use { os ->
                        val head = "--$boundary\r\n" +
                            "Content-Disposition: form-data; name=\"file\"; filename=\"$name\"\r\n" +
                            "Content-Type: $mime\r\n\r\n"
                        os.write(head.toByteArray(Charsets.UTF_8))
                        FileInputStream(tmp).use { fis ->
                            val buf = ByteArray(16 * 1024)
                            while (true) {
                                val n = fis.read(buf)
                                if (n == -1) break
                                os.write(buf, 0, n)
                            }
                        }
                        os.write("\r\n--$boundary--\r\n".toByteArray(Charsets.UTF_8))
                        os.flush()
                    }
                    tmp.delete()
                    val code = conn.responseCode
                    val stream = if (code in 200..299) conn.inputStream else conn.errorStream
                    val body = stream?.bufferedReader()?.use { it.readText() } ?: "{}"
                    conn.disconnect()

                    val obj = JSONObject(body)
                    if (code in 200..299 && obj.optBoolean("ok", false)) {
                        val att = obj.getJSONObject("attachment")
                        val map = mapOf(
                            "ok" to true,
                            "attachment" to mapOf(
                                "url" to att.optString("url"),
                                "name" to att.optString("name"),
                                "mime" to att.optString("mime"),
                                "sizeBytes" to att.optLong("sizeBytes"),
                                "kind" to att.optString("kind"),
                                "ext" to att.optString("ext")
                            )
                        )
                        mainHandler.post { res.success(map) }
                    } else {
                        val err = obj.optString("error", "Upload gagal (HTTP $code)")
                        mainHandler.post { res.success(mapOf("ok" to false, "error" to err)) }
                    }
                } catch (e: Exception) {
                    mainHandler.post { res.success(mapOf("ok" to false, "error" to (e.message ?: "Gagal mengunggah file."))) }
                }
            }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 3030 && pendingCallUrl != null) {
            val url = pendingCallUrl!!
            pendingCallUrl = null
            if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                mainHandler.post { launchCallWebView(url) }
            } else {
                mainHandler.post {
                    callSink?.success(mapOf("state" to "failed", "text" to "Izin mikrofon ditolak."))
                }
            }
        }
        if (requestCode == 4040 && pendingRunIntent != null) {
            val ri = pendingRunIntent!!
            pendingRunIntent = null
            startRunServiceIntent(ri)
        }
    }

    private fun startRunServiceIntent(i: Intent) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(i)
        } else {
            startService(i)
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    private fun launchCallWebView(url: String) {
        destroyCallWebView()
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            am.mode = AudioManager.MODE_IN_COMMUNICATION
        } catch (_: Exception) {}

        val wv = WebView(this).apply {
            settings.javaScriptEnabled = true
            settings.domStorageEnabled = true
            settings.mediaPlaybackRequiresUserGesture = false
            settings.cacheMode = WebSettings.LOAD_NO_CACHE
            webViewClient = WebViewClient()
            webChromeClient = object : WebChromeClient() {
                override fun onPermissionRequest(request: PermissionRequest) {
                    mainHandler.post { request.grant(request.resources) }
                }
            }
            addJavascriptInterface(object {
                @JavascriptInterface
                fun postMessage(raw: String) {
                    try {
                        val obj = JSONObject(raw)
                        val map = mutableMapOf<String, Any>()
                        val keys = obj.keys()
                        while (keys.hasNext()) {
                            val k = keys.next()
                            map[k] = obj.get(k)
                        }
                        mainHandler.post { callSink?.success(map) }
                    } catch (_: Exception) {}
                }
            }, "BalayCallNative")
            loadUrl(url)
        }
        val lp = ViewGroup.LayoutParams(1, 1)
        (window.decorView as ViewGroup).addView(wv, lp)
        callWebView = wv
    }

    private fun destroyCallWebView() {
        callWebView?.let { wv ->
            try {
                wv.evaluateJavascript("window.hangup && window.hangup(true)", null)
                (wv.parent as? ViewGroup)?.removeView(wv)
                wv.destroy()
            } catch (_: Exception) {}
        }
        callWebView = null
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            am.mode = AudioManager.MODE_NORMAL
            @Suppress("DEPRECATION")
            am.isSpeakerphoneOn = false
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                am.clearCommunicationDevice()
            }
        } catch (_: Exception) {}
    }

    private fun setSpeakerMode(on: Boolean) {
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                if (on) {
                    val spk = am.availableCommunicationDevices.firstOrNull {
                        it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER
                    }
                    if (spk != null) am.setCommunicationDevice(spk)
                } else {
                    am.clearCommunicationDevice()
                }
            } else {
                @Suppress("DEPRECATION")
                am.isSpeakerphoneOn = on
            }
        } catch (_: Exception) {}
    }

    override fun onDestroy() {
        destroyCallWebView()
        super.onDestroy()
    }

    private fun emitProgress(progress: Int, downloaded: Long, total: Long, status: String) {
        mainHandler.post {
            progressSink?.success(
                mapOf(
                    "progress" to progress,
                    "downloaded" to downloaded,
                    "total" to total,
                    "status" to status
                )
            )
        }
    }

    private fun downloadApkAndInstall(apkUrl: String, result: MethodChannel.Result) {
        executor.execute {
            try {
                emitProgress(0, 0, 0, "downloading")
                val dir = getExternalFilesDir(Environment.DIRECTORY_DOWNLOADS) ?: cacheDir
                if (!dir.exists()) dir.mkdirs()
                val outFile = File(dir, "Balay-update.apk")
                if (outFile.exists()) outFile.delete()

                var currentUrl = apkUrl
                var redirects = 0
                var conn: HttpURLConnection
                while (true) {
                    conn = (URL(currentUrl).openConnection() as HttpURLConnection).apply {
                        instanceFollowRedirects = true
                        connectTimeout = 15000
                        readTimeout = 45000
                        requestMethod = "GET"
                        setRequestProperty("User-Agent", "BalayAndroidUpdater/7.0")
                    }
                    val code = conn.responseCode
                    if (code in 301..308 && redirects < 5) {
                        val loc = conn.getHeaderField("Location")
                        conn.disconnect()
                        if (loc.isNullOrBlank()) throw Exception("Redirect kosong ($code)")
                        currentUrl = loc
                        redirects++
                        continue
                    }
                    if (code !in 200..299) {
                        conn.disconnect()
                        throw Exception("Server mengembalikan HTTP $code")
                    }
                    break
                }

                val totalBytes = conn.contentLengthLong
                var downloaded = 0L
                var lastPct = -1
                conn.inputStream.use { input ->
                    FileOutputStream(outFile).use { output ->
                        val buf = ByteArray(16 * 1024)
                        while (true) {
                            val read = input.read(buf)
                            if (read == -1) break
                            output.write(buf, 0, read)
                            downloaded += read
                            val pct = if (totalBytes > 0) ((downloaded * 100) / totalBytes).toInt().coerceIn(0, 100) else 0
                            if (pct != lastPct) {
                                lastPct = pct
                                emitProgress(pct, downloaded, totalBytes, "downloading")
                            }
                        }
                        output.flush()
                    }
                }
                conn.disconnect()

                if (outFile.length() < 1_000_000L) {
                    throw Exception("File APK terlalu kecil / rusak.")
                }
                val header = ByteArray(2)
                FileInputStream(outFile).use { it.read(header) }
                if (header[0] != 'P'.code.toByte() || header[1] != 'K'.code.toByte()) {
                    throw Exception("Format file bukan APK valid.")
                }

                emitProgress(100, downloaded, totalBytes, "installing")
                mainHandler.post {
                    try {
                        val uri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            outFile
                        )
                        val installIntent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(installIntent)
                        result.success("installing")
                    } catch (e: Exception) {
                        result.error("INSTALL_ERR", e.message, null)
                    }
                }
            } catch (e: Exception) {
                emitProgress(0, 0, 0, "error")
                mainHandler.post {
                    result.error("DOWNLOAD_ERR", e.message ?: "Gagal mengunduh APK.", null)
                }
            }
        }
    }
}
