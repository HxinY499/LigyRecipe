package com.ligy.ligy_recipe

import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * 教程链接、分享进来的文本，以及应用内安装更新。
 *
 * 打开来源时先按平台拉起对应 App 的那条页面；手机没装这个 App 时改用浏览器。
 * 旧版本切换桌面图标时可能关闭默认启动入口，每次启动时确保它已启用。
 * 更新包的下载和校验在 Dart 侧完成，这里只报告版本并拉起系统安装器。
 */
class MainActivity : FlutterActivity() {

    companion object {
        private const val PLATFORM_CHANNEL = "com.ligy.ligy_recipe/platform"
        private const val UPDATE_CHANNEL = "com.ligy.ligy_recipe/app_update"
        private const val FILE_PROVIDER_AUTHORITY = "com.ligy.ligy_recipe.update_provider"
        private const val LAUNCHER_ALIAS = "LauncherDark"
    }

    private val kitchen by lazy { KitchenPlatform(this) }

    @Deprecated("Forward to the system document picker")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        kitchen.onResult(requestCode, resultCode, data)
    }

    private var platformChannel: MethodChannel? = null
    private var initialShare: String? = null
    private var shareDelivered = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        ensureDefaultIcon()
        initialShare = readShare(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val text = readShare(intent) ?: return
        if (shareDelivered) {
            platformChannel?.invokeMethod("onShare", text)
        } else {
            initialShare = text
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, UPDATE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getVersionInfo" -> result.success(readVersionInfo())
                "canInstallPackages" -> result.success(canInstallPackages())
                "openInstallPermissionSettings" -> {
                    openInstallPermissionSettings()
                    result.success(null)
                }
                "installApk" -> {
                    val path = call.argument<String>("path")
                    if (path.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "缺少 APK 路径", null)
                    } else {
                        installApk(path, result)
                    }
                }
                else -> result.notImplemented()
            }
        }
        platformChannel = MethodChannel(
            messenger,
            PLATFORM_CHANNEL,
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "getInitialShare" -> {
                        shareDelivered = true
                        val text = initialShare
                        initialShare = null
                        result.success(text)
                    }
                    "openSource" -> openSource(call.argument("platform"), call.argument("appUrl"), call.argument("pageUrl"), result)
                    else -> kitchen.handle(call, result)
                }
            }
        }
    }

    private fun readShare(intent: Intent?): String? {
        if (intent?.action != Intent.ACTION_SEND) return null
        if (intent.type != "text/plain") return null
        return intent.getStringExtra(Intent.EXTRA_TEXT)?.takeIf { it.isNotBlank() }
    }

    private fun openSource(
        platform: String?,
        appUrl: String?,
        pageUrl: String?,
        result: MethodChannel.Result,
    ) {
        val browserUrl = pageUrl?.takeIf { it.isNotBlank() } ?: appUrl
        if (browserUrl.isNullOrBlank() && appUrl.isNullOrBlank()) {
            result.error("INVALID_ARGS", "缺少链接", null)
            return
        }
        if (!appUrl.isNullOrBlank() && launchApp(platform, appUrl)) {
            result.success("app")
            return
        }
        try {
            startActivity(
                Intent(Intent.ACTION_VIEW, Uri.parse(browserUrl))
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
            result.success("browser")
        } catch (e: Exception) {
            result.error("OPEN_FAILED", e.message ?: "无法打开链接", null)
        }
    }

    private fun launchApp(platform: String?, appUrl: String): Boolean {
        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(appUrl))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        when (platform) {
            "bilibili" -> intent.setPackage("tv.danmaku.bili")
            "xiaohongshu" -> intent.setPackage("com.xingin.xhs")
        }
        if (intent.resolveActivity(packageManager) == null) return false
        return try {
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun readVersionInfo(): Map<String, Any> {
        val info = packageManager.getPackageInfo(packageName, 0)
        val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
        }
        return mapOf(
            "versionName" to (info.versionName ?: ""),
            "versionCode" to code,
        )
    }

    private fun canInstallPackages(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            packageManager.canRequestPackageInstalls()
        } else {
            true
        }
    }

    private fun openInstallPermissionSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startActivity(
                Intent(
                    Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                    Uri.parse("package:$packageName"),
                ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
        } else {
            startActivity(
                Intent(Settings.ACTION_SECURITY_SETTINGS)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
        }
    }

    private fun installApk(path: String, result: MethodChannel.Result) {
        val apk = File(path)
        if (!apk.exists()) {
            result.error("FILE_NOT_FOUND", "安装包不存在：$path", null)
            return
        }
        try {
            val uri = FileProvider.getUriForFile(this, FILE_PROVIDER_AUTHORITY, apk)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "application/vnd.android.package-archive")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.error("INSTALL_FAILED", e.message ?: "拉起安装器失败", null)
        }
    }

    private fun ensureDefaultIcon() {
        val component = ComponentName(packageName, "$packageName.$LAUNCHER_ALIAS")
        val state = packageManager.getComponentEnabledSetting(component)
        if (state == PackageManager.COMPONENT_ENABLED_STATE_DISABLED ||
            state == PackageManager.COMPONENT_ENABLED_STATE_DISABLED_USER
        ) {
            packageManager.setComponentEnabledSetting(
                component,
                PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                PackageManager.DONT_KILL_APP,
            )
        }
    }
}
