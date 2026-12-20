package com.ligy.ligy_recipe

import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * 教程链接和分享进来的文本。
 *
 * 打开来源时先按平台拉起对应 App 的那条页面；手机没装这个 App 时改用浏览器。
 * 旧版本切换桌面图标时可能关闭默认启动入口，每次启动时确保它已启用。
 */
class MainActivity : FlutterActivity() {

    companion object {
        private const val PLATFORM_CHANNEL = "com.ligy.ligy_recipe/platform"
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
        platformChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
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
