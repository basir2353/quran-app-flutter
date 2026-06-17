package com.quranapp.quran_app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

class AdhanAlarmReceiver : BroadcastReceiver() {
    companion object {
        const val EXTRA_ID = "notif_id"
        const val EXTRA_TITLE = "notif_title"
        const val EXTRA_BODY = "notif_body"
        const val EXTRA_CUSTOM_SOUND = "custom_sound"
        private const val TAG = "AdhanAlarmReceiver"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getIntExtra(EXTRA_ID, 0)
        val title = intent.getStringExtra(EXTRA_TITLE) ?: "Adhan"
        val body = intent.getStringExtra(EXTRA_BODY) ?: "Time for prayer"
        val customSound = intent.getBooleanExtra(EXTRA_CUSTOM_SOUND, false)

        Log.d(TAG, "Alarm fired: id=$id title=$title customSound=$customSound")

        val serviceIntent = Intent(context, AdhanSoundService::class.java).apply {
            putExtra(AdhanSoundService.EXTRA_NOTIF_ID, id)
            putExtra(AdhanSoundService.EXTRA_TITLE, title)
            putExtra(AdhanSoundService.EXTRA_BODY, body)
            putExtra(AdhanSoundService.EXTRA_CUSTOM_SOUND, customSound)
        }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                context.startForegroundService(serviceIntent)
            } else {
                context.startService(serviceIntent)
            }
            Log.d(TAG, "Sound service started for $title")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to start sound service", e)
        }
    }
}
