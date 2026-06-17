package com.quranapp.quran_app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.os.Build
import android.os.IBinder
import android.provider.Settings
import android.util.Log
import androidx.core.app.NotificationCompat

class AdhanSoundService : Service() {
    private var mediaPlayer: MediaPlayer? = null

    companion object {
        private const val TAG = "AdhanSoundService"
        const val EXTRA_NOTIF_ID = "notif_id"
        const val EXTRA_TITLE = "title"
        const val EXTRA_BODY = "body"
        const val EXTRA_CUSTOM_SOUND = "custom_sound"
        const val ACTION_STOP = "com.quranapp.STOP_ADHAN"
        private const val CHANNEL_ID = "adhan_sound_v1"
        private const val CHANNEL_NAME = "Adhan Sound"
        private const val KHATMAH_CHANNEL_ID = "khatmah_reminders"
        private const val KHATMAH_CHANNEL_NAME = "Khatmah Reminders"
        private const val KHATMAH_ID_MIN = 100
        private const val KHATMAH_ID_MAX = 109
    }

    private fun isKhatmahReminder(notifId: Int): Boolean =
        notifId in KHATMAH_ID_MIN..KHATMAH_ID_MAX

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            Log.d(TAG, "Stop requested by user")
            stopAdhan()
            return START_NOT_STICKY
        }

        val notifId = intent?.getIntExtra(EXTRA_NOTIF_ID, 99) ?: 99
        val title = intent?.getStringExtra(EXTRA_TITLE) ?: "Adhan"
        val body = intent?.getStringExtra(EXTRA_BODY) ?: "Time for prayer"
        val customSound = intent?.getBooleanExtra(EXTRA_CUSTOM_SOUND, false) ?: false
        val isKhatmah = isKhatmahReminder(notifId)

        Log.d(TAG, "Service started: id=$notifId title=$title customSound=$customSound isKhatmah=$isKhatmah")

        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        if (isKhatmah) {
            showKhatmahNotification(nm, notifId, title, body)
            return START_NOT_STICKY
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            for (old in listOf("adhan_alarm_v1", "adhan_v3", "adhan_channel", "adhan_sound_channel", "adhan_v2")) {
                nm.deleteNotificationChannel(old)
            }
            val channel = NotificationChannel(
                CHANNEL_ID, CHANNEL_NAME, NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Adhan prayer time alerts"
                enableVibration(true)
                setBypassDnd(true)
                lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
                setSound(null, null)
            }
            nm.createNotificationChannel(channel)
        }

        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
        val contentPi = if (launchIntent != null) {
            PendingIntent.getActivity(
                this, notifId, launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        } else null

        val stopIntent = Intent(this, AdhanSoundService::class.java).apply {
            action = ACTION_STOP
        }
        val stopPi = PendingIntent.getService(
            this, 0, stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val notification = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setCategory(NotificationCompat.CATEGORY_ALARM)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setOngoing(true)
            .setVibrate(longArrayOf(0, 500, 200, 500))
            .addAction(R.drawable.ic_stop, "Stop Adhan", stopPi)
            .setDeleteIntent(stopPi)
            .also { if (contentPi != null) it.setContentIntent(contentPi) }
            .build()

        startForeground(notifId, notification)

        if (customSound) {
            playAdhanSound()
        } else {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                stopForeground(STOP_FOREGROUND_DETACH)
            } else {
                @Suppress("DEPRECATION")
                stopForeground(false)
            }
            stopSelf()
        }

        return START_NOT_STICKY
    }

    private fun showKhatmahNotification(
        nm: NotificationManager,
        notifId: Int,
        title: String,
        body: String
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                KHATMAH_CHANNEL_ID,
                KHATMAH_CHANNEL_NAME,
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Daily Quran reading reminders"
                enableVibration(true)
                enableLights(true)
                setShowBadge(true)
                lockscreenVisibility = android.app.Notification.VISIBILITY_PUBLIC
                setSound(Settings.System.DEFAULT_NOTIFICATION_URI, null)
            }
            nm.createNotificationChannel(channel)
        }

        val launchIntent = packageManager.getLaunchIntentForPackage(packageName)
        val contentPi = if (launchIntent != null) {
            PendingIntent.getActivity(
                this, notifId, launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        } else null

        val notification = NotificationCompat.Builder(this, KHATMAH_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setVibrate(longArrayOf(0, 500, 200, 500))
            .setDefaults(NotificationCompat.DEFAULT_SOUND or NotificationCompat.DEFAULT_VIBRATE)
            .also { if (contentPi != null) it.setContentIntent(contentPi) }
            .build()

        startForeground(notifId, notification)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_DETACH)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(false)
        }
        stopSelf()
    }

    private fun playAdhanSound() {
        try {
            val resId = resources.getIdentifier("adhan_full", "raw", packageName)
            if (resId == 0) {
                Log.e(TAG, "adhan_full resource not found")
                stopSelf()
                return
            }

            mediaPlayer?.release()
            mediaPlayer = MediaPlayer.create(this, resId)
            mediaPlayer?.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )
            mediaPlayer?.setOnCompletionListener {
                Log.d(TAG, "Adhan playback complete")
                stopAdhan()
            }
            mediaPlayer?.setOnErrorListener { _, what, extra ->
                Log.e(TAG, "MediaPlayer error: what=$what extra=$extra")
                stopAdhan()
                true
            }
            mediaPlayer?.start()
            Log.d(TAG, "Adhan playback started")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to play adhan", e)
            stopAdhan()
        }
    }

    private fun stopAdhan() {
        mediaPlayer?.stop()
        mediaPlayer?.release()
        mediaPlayer = null
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
        stopSelf()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        mediaPlayer?.stop()
        mediaPlayer?.release()
        mediaPlayer = null
        Log.d(TAG, "Service destroyed")
        super.onDestroy()
    }
}
