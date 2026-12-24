package com.kikoday.app.kikoday

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import org.json.JSONObject
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

class BalayNotifyReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED -> {
                BalayNotifyHelper.ensureChannels(context)
                BalayNotifyHelper.scheduleNextPoll(context, 15_000L)
            }

            BalayNotifyHelper.ACTION_REMINDER -> {
                val id = intent.getIntExtra("notif_id", 101)
                val title = intent.getStringExtra("title") ?: "Pengingat Balay"
                val body = intent.getStringExtra("body") ?: "Yuk cek aktivitas harianmu!"
                BalayNotifyHelper.showNotification(
                    ctx = context,
                    channelId = BalayNotifyHelper.CH_REMINDERS,
                    notifId = id,
                    title = title,
                    body = body
                )
            }

            BalayNotifyHelper.ACTION_REJECT_CALL -> {
                val callId = intent.getIntExtra("call_id", 0)
                val notifId = intent.getIntExtra("notif_id", 7700)
                BalayNotifyHelper.cancelNotification(context, notifId)
                if (callId > 0) {
                    val token = readToken(context)
                    if (token.isNotEmpty()) {
                        Executors.newSingleThreadExecutor().execute {
                            try {
                                val conn = (URL("${BalayNotifyHelper.API_BASE}/calls/reject").openConnection() as HttpURLConnection).apply {
                                    requestMethod = "POST"
                                    doOutput = true
                                    connectTimeout = 8000
                                    readTimeout = 8000
                                    setRequestProperty("Content-Type", "application/json")
                                    setRequestProperty("Authorization", "Bearer $token")
                                }
                                OutputStreamWriter(conn.outputStream).use {
                                    it.write("""{"callId":$callId}""")
                                    it.flush()
                                }
                                conn.responseCode
                                conn.disconnect()
                            } catch (_: Exception) {}
                        }
                    }
                }
            }

            BalayNotifyHelper.ACTION_POLL -> {
                val pending = goAsync()
                Executors.newSingleThreadExecutor().execute {
                    try {
                        pollServer(context)
                    } catch (_: Exception) {
                    } finally {
                        BalayNotifyHelper.scheduleNextPoll(context, 60_000L)
                        pending.finish()
                    }
                }
            }
        }
    }

    private fun readToken(ctx: Context): String {
        val sp = ctx.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        return sp.getString("flutter.balay_auth_token", "") ?: ""
    }

    private fun pollServer(ctx: Context) {
        val token = readToken(ctx)
        if (token.isEmpty()) return

        val stateSp = ctx.getSharedPreferences("balay_notif_state", Context.MODE_PRIVATE)
        val lastMsgId = stateSp.getInt("last_msg_id", 0)
        val lastCallId = stateSp.getInt("last_call_id", 0)
        val lastReqId = stateSp.getInt("last_req_id", 0)

        val url = URL("${BalayNotifyHelper.API_BASE}/notifications/poll?afterMsgId=$lastMsgId")
        val conn = (url.openConnection() as HttpURLConnection).apply {
            requestMethod = "GET"
            connectTimeout = 8000
            readTimeout = 8000
            setRequestProperty("Authorization", "Bearer $token")
        }
        val code = conn.responseCode
        if (code !in 200..299) {
            conn.disconnect()
            return
        }
        val raw = conn.inputStream.bufferedReader().use { it.readText() }
        conn.disconnect()

        val json = JSONObject(raw)
        val editor = stateSp.edit()

        if (!json.isNull("incomingCall")) {
            val c = json.getJSONObject("incomingCall")
            val cid = c.optInt("id", 0)
            if (cid > 0 && cid != lastCallId) {
                editor.putInt("last_call_id", cid)
                editor.putInt("active_call_notif_id", 7700 + (cid % 100))
                val callerName = c.optString("callerName", "Teman")
                val callerColor = c.optString("callerColor", "#98DCF5")
                BalayNotifyHelper.showNotification(
                    ctx = ctx,
                    channelId = BalayNotifyHelper.CH_CALLS,
                    notifId = 7700 + (cid % 100),
                    title = "Panggilan Masuk • $callerName",
                    body = "Ketuk Terima untuk mulai teleponan suara!",
                    isCall = true,
                    callId = cid,
                    callerName = callerName,
                    callerColor = callerColor
                )
            }
        } else {
            // Caller hung up before callee answered -> immediately dismiss ringing notification!
            val activeNotifId = stateSp.getInt("active_call_notif_id", 0)
            if (activeNotifId > 0) {
                BalayNotifyHelper.cancelNotification(ctx, activeNotifId)
                editor.putInt("active_call_notif_id", 0)
            }
        }

        val msgs = json.optJSONArray("newMessages")
        if (msgs != null && msgs.length() > 0) {
            var maxId = lastMsgId
            // First run baseline avoids flooding old messages
            val isFirstSeed = lastMsgId == 0
            for (i in 0 until msgs.length()) {
                val m = msgs.getJSONObject(i)
                val mid = m.optInt("id", 0)
                if (mid > maxId) maxId = mid
                if (!isFirstSeed && mid > lastMsgId && i == 0) {
                    BalayNotifyHelper.showNotification(
                        ctx = ctx,
                        channelId = BalayNotifyHelper.CH_CHATS,
                        notifId = 4100 + (mid % 500),
                        title = m.optString("title", "Pesan Baru"),
                        body = m.optString("text", ""),
                        threadId = m.optInt("threadId", 0)
                    )
                }
            }
            editor.putInt("last_msg_id", maxId)
        }

        val reqs = json.optJSONArray("friendRequests")
        if (reqs != null && reqs.length() > 0) {
            val r = reqs.getJSONObject(0)
            val rid = r.optInt("requestId", 0)
            if (rid > lastReqId) {
                editor.putInt("last_req_id", rid)
                BalayNotifyHelper.showNotification(
                    ctx = ctx,
                    channelId = BalayNotifyHelper.CH_CHATS,
                    notifId = 5100 + (rid % 200),
                    title = "Permintaan Pertemanan Baru",
                    body = "${r.optString("displayName", "Seseorang")} (@${r.optString("username", "")}) ingin berteman denganmu!"
                )
            }
        }

        editor.apply()
    }
}
