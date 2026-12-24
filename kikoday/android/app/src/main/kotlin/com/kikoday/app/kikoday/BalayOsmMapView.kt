package com.kikoday.app.kikoday

import android.annotation.SuppressLint
import android.content.Context
import android.view.View
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import org.json.JSONObject

class BalayOsmMapFactory(private val messenger: BinaryMessenger) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        @Suppress("UNCHECKED_CAST")
        val params = args as? Map<String, Any?>
        return BalayOsmMapView(context, viewId, messenger, params)
    }
}

@SuppressLint("SetJavaScriptEnabled")
class BalayOsmMapView(
    context: Context,
    viewId: Int,
    messenger: BinaryMessenger,
    params: Map<String, Any?>?
) : PlatformView, MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, "balay/osm_map_$viewId")
    private val webView: WebView = WebView(context)
    private var pageReady = false
    private var pendingJs: String? = null

    init {
        channel.setMethodCallHandler(this)
        val initialLayer = (params?.get("layer") as? String) ?: "osm"
        val mapUrl = "https://humble-lavenderblush-eagle-95.hostingersite.com/run-map/index.html?layer=$initialLayer"

        webView.settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            cacheMode = WebSettings.LOAD_DEFAULT
            userAgentString = "BalayAndroidMap/10.0 (+https://humble-lavenderblush-eagle-95.hostingersite.com)"
        }
        webView.setBackgroundColor(0xFF1A1829.toInt())
        webView.webViewClient = object : WebViewClient() {
            override fun onPageFinished(view: WebView?, url: String?) {
                pageReady = true
                pendingJs?.let {
                    webView.evaluateJavascript(it, null)
                    pendingJs = null
                }
            }
        }
        webView.loadUrl(mapUrl)
    }

    override fun getView(): View = webView

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "updateRoute" -> {
                val pointsJson = call.argument<String>("pointsJson") ?: "[]"
                val splitsJson = call.argument<String>("splitsJson") ?: "[]"
                val acc = (call.argument<Number>("accuracyM")?.toDouble()) ?: -1.0
                val paused = call.argument<Boolean>("paused") ?: false
                val mode = call.argument<String>("mode") ?: "run"
                val js = "window.updateRoute && window.updateRoute(${JSONObject.quote(pointsJson)}, $acc, $paused, ${JSONObject.quote(mode)}, ${JSONObject.quote(splitsJson)});"
                if (pageReady) {
                    webView.evaluateJavascript(js, null)
                } else {
                    pendingJs = js
                }
                result.success(true)
            }
            "setLayer" -> {
                val layer = call.argument<String>("layer") ?: "osm"
                if (pageReady) {
                    webView.evaluateJavascript("window.setTileLayer && window.setTileLayer(${JSONObject.quote(layer)});", null)
                }
                result.success(true)
            }
            "recenter" -> {
                if (pageReady) {
                    webView.evaluateJavascript("window.recenter && window.recenter();", null)
                }
                result.success(true)
            }
            "fitFull" -> {
                if (pageReady) {
                    webView.evaluateJavascript("window.fitFullRoute && window.fitFullRoute();", null)
                }
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    override fun dispose() {
        channel.setMethodCallHandler(null)
        webView.destroy()
    }
}
