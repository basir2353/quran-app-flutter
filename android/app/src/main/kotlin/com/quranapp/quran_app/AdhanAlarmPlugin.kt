package com.quranapp.quran_app

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import android.util.Log
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class AdhanAlarmPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context

    companion object {
        private const val TAG = "AdhanAlarmPlugin"
        private const val CHANNEL_NAME = "com.quranapp/adhan_alarm"

        private val AGGRESSIVE_OEM_MANUFACTURERS = listOf(
            "xiaomi", "redmi", "poco", "oppo", "vivo", "oneplus",
            "huawei", "honor", "realme", "meizu", "asus",
            "samsung", "tecno", "infinix", "itel"
        )

        private val AUTOSTART_INTENTS = listOf(
            // Xiaomi / MIUI / HyperOS
            Intent().setComponent(ComponentName(
                "com.miui.securitycenter",
                "com.miui.permcenter.autostart.AutoStartManagementActivity"
            )),
            // Oppo / ColorOS
            Intent().setComponent(ComponentName(
                "com.coloros.safecenter",
                "com.coloros.safecenter.permission.startup.StartupAppListActivity"
            )),
            // Vivo / FuntouchOS
            Intent().setComponent(ComponentName(
                "com.vivo.permissionmanager",
                "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"
            )),
            // Huawei / EMUI
            Intent().setComponent(ComponentName(
                "com.huawei.systemmanager",
                "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"
            )),
            // OnePlus
            Intent().setComponent(ComponentName(
                "com.oneplus.security",
                "com.oneplus.security.chainlaunch.view.ChainLaunchAppListActivity"
            )),
            // Samsung
            Intent().setComponent(ComponentName(
                "com.samsung.android.lool",
                "com.samsung.android.sm.ui.battery.BatteryActivity"
            )),
            // Realme
            Intent().setComponent(ComponentName(
                "com.coloros.safecenter",
                "com.coloros.safecenter.startupapp.StartupAppListActivity"
            )),
        )
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL_NAME)
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "scheduleAlarm" -> {
                try {
                    val id = call.argument<Int>("id") ?: 0
                    val title = call.argument<String>("title") ?: "Adhan"
                    val body = call.argument<String>("body") ?: "Time for prayer"
                    val triggerAtMillis = call.argument<Number>("triggerAtMillis")?.toLong() ?: 0L
                    val customSound = call.argument<Boolean>("customSound") ?: false
                    scheduleAlarm(id, title, body, triggerAtMillis, customSound)
                    result.success(true)
                } catch (e: Exception) {
                    Log.e(TAG, "scheduleAlarm failed", e)
                    result.error("SCHEDULE_FAILED", e.message, null)
                }
            }
            "cancelAlarm" -> {
                val id = call.argument<Int>("id") ?: 0
                cancelAlarm(id)
                result.success(true)
            }
            "cancelAll" -> {
                @Suppress("UNCHECKED_CAST")
                val ids = call.argument<List<Int>>("ids") ?: listOf(1, 2, 3, 4, 5, 90, 91)
                for (id in ids) {
                    cancelAlarm(id)
                }
                result.success(true)
            }
            "needsOemOptimization" -> {
                result.success(needsOemOptimization())
            }
            "isBatteryOptimized" -> {
                result.success(isBatteryOptimized())
            }
            "requestBatteryOptimization" -> {
                requestBatteryOptimization()
                result.success(true)
            }
            "openAutoStartSettings" -> {
                val opened = openAutoStartSettings()
                result.success(opened)
            }
            "openAppSettings" -> {
                openAppSettings()
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    // ─── Alarm scheduling ───────────────────────────────────────────

    private fun scheduleAlarm(
        id: Int, title: String, body: String,
        triggerAtMillis: Long, customSound: Boolean
    ) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

        val receiverIntent = Intent(context, AdhanAlarmReceiver::class.java).apply {
            putExtra(AdhanAlarmReceiver.EXTRA_ID, id)
            putExtra(AdhanAlarmReceiver.EXTRA_TITLE, title)
            putExtra(AdhanAlarmReceiver.EXTRA_BODY, body)
            putExtra(AdhanAlarmReceiver.EXTRA_CUSTOM_SOUND, customSound)
        }

        val alarmPi = PendingIntent.getBroadcast(
            context, id, receiverIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val showIntent = context.packageManager.getLaunchIntentForPackage(context.packageName)
            ?: Intent(context, MainActivity::class.java)
        val showPi = PendingIntent.getActivity(
            context, id + 1000, showIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val alarmInfo = AlarmManager.AlarmClockInfo(triggerAtMillis, showPi)
        am.setAlarmClock(alarmInfo, alarmPi)
        Log.d(TAG, "Alarm set: id=$id trigger=$triggerAtMillis title=$title")
    }

    private fun cancelAlarm(id: Int) {
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(context, AdhanAlarmReceiver::class.java)
        val pi = PendingIntent.getBroadcast(
            context, id, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        am.cancel(pi)
        Log.d(TAG, "Alarm cancelled: id=$id")
    }

    // ─── OEM optimization helpers ───────────────────────────────────

    private fun needsOemOptimization(): Boolean {
        val manufacturer = Build.MANUFACTURER.lowercase()
        return AGGRESSIVE_OEM_MANUFACTURERS.any { manufacturer.contains(it) }
    }

    private fun isBatteryOptimized(): Boolean {
        val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        return !pm.isIgnoringBatteryOptimizations(context.packageName)
    }

    private fun requestBatteryOptimization() {
        try {
            val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                data = Uri.parse("package:${context.packageName}")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
        } catch (e: Exception) {
            Log.e(TAG, "requestBatteryOptimization failed", e)
            openAppSettings()
        }
    }

    private fun openAutoStartSettings(): Boolean {
        for (intent in AUTOSTART_INTENTS) {
            try {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                if (intent.resolveActivity(context.packageManager) != null) {
                    context.startActivity(intent)
                    return true
                }
            } catch (_: Exception) { }
        }
        openAppSettings()
        return false
    }

    private fun openAppSettings() {
        try {
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                data = Uri.parse("package:${context.packageName}")
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
        } catch (e: Exception) {
            Log.e(TAG, "openAppSettings failed", e)
        }
    }
}
