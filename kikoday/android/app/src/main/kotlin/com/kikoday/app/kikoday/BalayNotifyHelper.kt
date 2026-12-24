package com.kikoday.app.kikoday

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.os.Build
import androidx.core.app.NotificationCompat

object BalayNotifyHelper {
    const val CH_CALLS = "balay_calls"
    const val CH_CHATS = "balay_chats"
    const val CH_REMINDERS = "balay_reminders"

    const val ACTION_REMINDER = "com.kikoday.app.kikoday.ACTION_REMINDER"
    const val ACTION_POLL = "com.kikoday.app.kikoday.ACTION_POLL"
    const val ACTION_REJECT_CALL = "com.kikoday.app.kikoday.ACTION_REJECT_CALL"
    const val API_BASE = "https://humble-lavenderblush-eagle-95.hostingersite.com/api"

    fun ensureChannels(ctx: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val ringUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
        val callAudio = AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
        val callsCh = NotificationChannel(CH_CALLS, "Panggilan Balay", NotificationManager.IMPORTANCE_HIGH).apply {
            description = "Notifikasi telepon masuk dari teman di Balay"
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 600, 350, 600, 350, 600)
            setSound(ringUri, callAudio)
            lockscreenVisibility = NotificationCompat.VISIBILITY_PUBLIC
        }

        val chatUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        val chatCh = NotificationChannel(CH_CHATS, "Pesan & Teman", NotificationManager.IMPORTANCE_HIGH).apply {
            description = "Pesan baru, grup, dan permintaan pertemanan"
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 180, 120, 180)
            setSound(chatUri, null)
        }

        val remCh = NotificationChannel(CH_REMINDERS, "Pengingat Jadwal", NotificationManager.IMPORTANCE_HIGH).apply {
            description = "Pengingat makan, minum air, lari, dan agenda kalender"
            enableVibration(true)
            vibrationPattern = longArrayOf(0, 220, 100, 220)
            setSound(chatUri, null)
        }

        nm.createNotificationChannel(callsCh)
        nm.createNotificationChannel(chatCh)
        nm.createNotificationChannel(remCh)
    }

    fun showNotification(
        ctx: Context,
        channelId: String,
        notifId: Int,
        title: String,
        body: String,
        isCall: Boolean = false,
        callId: Int = 0,
        callerName: String = "",
        callerColor: String = "#98DCF5",
        threadId: Int = 0
    ) {
        ensureChannels(ctx)
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val openIntent = Intent(ctx, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NEW_TASK
            if (isCall) {
                putExtra("balay_action", "call_accept")
                putExtra("call_id", callId)
                putExtra("caller_name", callerName)
                putExtra("caller_color", callerColor)
            } else if (threadId > 0) {
                putExtra("balay_action", "open_thread")
                putExtra("thread_id", threadId)
            }
        }
        val contentPi = PendingIntent.getActivity(
            ctx,
            notifId,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val logoBmp = try {
            android.graphics.BitmapFactory.decodeResource(ctx.resources, R.drawable.balay_notif_logo)
        } catch (_: Exception) { null }

        val builder = NotificationCompat.Builder(ctx, channelId)
            .setSmallIcon(R.drawable.ic_stat_balay)
            .setLargeIcon(logoBmp)
            .setColor(0xFF6C5CE7.toInt())
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setAutoCancel(!isCall)
            .setPriority(if (isCall) NotificationCompat.PRIORITY_MAX else NotificationCompat.PRIORITY_HIGH)
            .setContentIntent(contentPi)
            .setDefaults(NotificationCompat.DEFAULT_LIGHTS or NotificationCompat.DEFAULT_VIBRATE)

        if (isCall) {
            builder.setCategory(NotificationCompat.CATEGORY_CALL)
                .setOngoing(true)
                .setTimeoutAfter(45_000L)
                .setFullScreenIntent(contentPi, true)

            val rejectIntent = Intent(ctx, BalayNotifyReceiver::class.java).apply {
                action = ACTION_REJECT_CALL
                putExtra("call_id", callId)
                putExtra("notif_id", notifId)
            }
            val rejectPi = PendingIntent.getBroadcast(
                ctx,
                notifId + 1000,
                rejectIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            builder.addAction(0, "Tolak", rejectPi)
            builder.addAction(0, "Terima", contentPi)
        } else {
            builder.setCategory(NotificationCompat.CATEGORY_MESSAGE)
        }

        nm.notify(notifId, builder.build())
    }

    fun cancelNotification(ctx: Context, notifId: Int) {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(notifId)
    }

    fun scheduleReminder(ctx: Context, reqId: Int, title: String, body: String, triggerMillis: Long) {
        ensureChannels(ctx)
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(ctx, BalayNotifyReceiver::class.java).apply {
            action = ACTION_REMINDER
            putExtra("notif_id", reqId)
            putExtra("title", title)
            putExtra("body", body)
        }
        val pi = PendingIntent.getBroadcast(
            ctx,
            reqId,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerMillis, pi)
    }

    fun cancelReminder(ctx: Context, reqId: Int) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(ctx, BalayNotifyReceiver::class.java).apply { action = ACTION_REMINDER }
        val pi = PendingIntent.getBroadcast(
            ctx,
            reqId,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (pi != null) am.cancel(pi)
    }

    fun scheduleNextPoll(ctx: Context, delayMs: Long = 60_000L) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(ctx, BalayNotifyReceiver::class.java).apply { action = ACTION_POLL }
        val pi = PendingIntent.getBroadcast(
            ctx,
            9090,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + delayMs, pi)
    }
}
