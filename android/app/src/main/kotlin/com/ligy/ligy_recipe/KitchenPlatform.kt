package com.ligy.ligy_recipe

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.Vibrator
import android.provider.Settings
import android.view.WindowManager
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

private const val SAVE = 701
private const val LOAD = 702
private const val NOTIFY = 703
private const val CHANNEL = "kitchen_timer"

class KitchenPlatform(private val activity: Activity) {
    private var pending: MethodChannel.Result? = null
    private var file: File? = null

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "exportBackup", "importBackup" -> {
                    if (pending != null) {
                        result.error("BUSY", "已有文件操作正在进行", null)
                        return
                    }
                    val save = call.method == "exportBackup"
                    val intent = Intent(if (save) Intent.ACTION_CREATE_DOCUMENT else Intent.ACTION_OPEN_DOCUMENT)
                        .addCategory(Intent.CATEGORY_OPENABLE)
                        .putExtra(Intent.EXTRA_LOCAL_ONLY, true)
                    intent.type = if (save) "application/octet-stream" else "*/*"
                    if (save) intent.putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                    file = File(requireNotNull(call.argument<String>("path")))
                    activity.startActivityForResult(intent, if (save) SAVE else LOAD)
                    pending = result
                }
                "keepAwake" -> {
                    val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                    if (call.arguments == true) activity.window.addFlags(flag) else activity.window.clearFlags(flag)
                    result.success(null)
                }
                "schedule" -> {
                    val id = requireNotNull(call.argument<Int>("id"))
                    val title = requireNotNull(call.argument<String>("title"))
                    val due = requireNotNull(call.argument<Long>("due"))
                    val exact = KitchenAlarm.schedule(activity, id, title, due)
                    if (call.argument<Boolean>("requestPermission") == true && Build.VERSION.SDK_INT >= 33 &&
                        activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                        activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTIFY)
                    }
                    result.success(exact)
                }
                "alarmSettings" -> {
                    if (Build.VERSION.SDK_INT >= 31) {
                        activity.startActivity(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                            Uri.parse("package:" + activity.packageName)))
                    }
                    result.success(null)
                }
                "cancel", "fire" -> {
                    KitchenAlarm.finish(activity, call.arguments as Int, call.method == "fire")
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("KITCHEN", e.localizedMessage, null)
        }
    }

    fun onResult(code: Int, status: Int, data: Intent?) {
        if (code != SAVE && code != LOAD) return
        val result = pending ?: return
        pending = null
        val uri = data?.data
        val local = file
        file = null
        if (status != Activity.RESULT_OK || uri == null || local == null) {
            result.success(false)
            return
        }
        val resolver = activity.contentResolver
        Thread {
            try {
                if (code == SAVE) {
                    local.inputStream().use { input ->
                        requireNotNull(resolver.openOutputStream(uri, "wt")).use { input.copyTo(it) }
                    }
                } else {
                    requireNotNull(resolver.openInputStream(uri)).use { input ->
                        local.outputStream().use { input.copyTo(it) }
                    }
                }
                activity.runOnUiThread { result.success(true) }
            } catch (e: Exception) {
                activity.runOnUiThread { result.error("FILE", "无法读写备份，请检查文件和可用空间", null) }
            }
        }.start()
    }
}

class KitchenAlarm : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        finish(context, intent.getIntExtra("timer", -1), true)
    }

    companion object {
        private fun alarm(context: Context, id: Int) = PendingIntent.getBroadcast(
            context, id, Intent(context, KitchenAlarm::class.java).putExtra("timer", id),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        fun schedule(context: Context, id: Int, title: String, due: Long): Boolean {
            val manager = context.getSystemService(AlarmManager::class.java)
            val token = alarm(context, id)
            context.getSharedPreferences(CHANNEL, 0).edit().putString(id.toString(), title).apply()
            if (Build.VERSION.SDK_INT < 31 || manager.canScheduleExactAlarms()) {
                try {
                    manager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, due, token)
                    return true
                } catch (_: SecurityException) {
                    // 授权可能刚被撤销。
                }
            }
            manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, due, token)
            return false
        }

        @Suppress("DEPRECATION")
        fun finish(context: Context, id: Int, ring: Boolean) {
            val prefs = context.getSharedPreferences(CHANNEL, 0)
            val manager = context.getSystemService(NotificationManager::class.java)
            if (!ring) manager.cancel(id)
            val title = prefs.getString(id.toString(), null) ?: return
            // 前台倒计时和系统闹钟共用一次提醒。
            prefs.edit().remove(id.toString()).apply()
            context.getSystemService(AlarmManager::class.java).cancel(alarm(context, id))
            if (!ring) return
            if (Build.VERSION.SDK_INT >= 26) {
                val channel = NotificationChannel(CHANNEL, "下厨计时", NotificationManager.IMPORTANCE_HIGH)
                channel.enableVibration(true)
                manager.createNotificationChannel(channel)
            }
            if (!manager.areNotificationsEnabled()) {
                val tone = RingtoneManager.getRingtone(context, Settings.System.DEFAULT_NOTIFICATION_URI)
                tone?.play()
                Handler(Looper.getMainLooper()).postDelayed({ tone?.stop() }, 4000L)
                context.getSystemService(Vibrator::class.java).vibrate(500)
                return
            }
            val open = context.packageManager.getLaunchIntentForPackage(context.packageName)
            val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL)
                else Notification.Builder(context).setDefaults(Notification.DEFAULT_ALL)
            if (open != null) builder.setContentIntent(PendingIntent.getActivity(context, id, open,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
            manager.notify(id, builder.setSmallIcon(R.drawable.ic_timer)
                .setContentTitle("果冻提醒你，时间到啦！")
                .setContentText(title).setAutoCancel(true).setCategory(Notification.CATEGORY_ALARM).build())
        }
    }
}
