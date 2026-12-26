package com.ahmedsabry.alsalah

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// AudioServiceActivity بدل FlutterActivity عشان التلاوة تشتغل في الخلفية.
class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "alsalah/adhan")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "scheduleAll" -> {
                        @Suppress("UNCHECKED_CAST")
                        val items = call.argument<List<Map<String, Any?>>>("items") ?: emptyList()
                        AdhanAlarms.scheduleAll(this, items)
                        result.success(items.size)
                    }
                    "stop" -> {
                        startService(Intent(this, AdhanService::class.java).setAction(AdhanService.ACTION_STOP))
                        result.success(null)
                    }
                    "isPlaying" -> result.success(AdhanService.playing)
                    // تجربة الصوت المختار دلوقتي (نفس طريقة الأذان في ميعاده).
                    "playNow" -> {
                        val svc = Intent(this, AdhanService::class.java).apply {
                            putExtra("id", 9)
                            putExtra("title", call.argument<String>("title"))
                            putExtra("body", call.argument<String>("body") ?: "")
                            putExtra("file", call.argument<String>("file"))
                            putExtra("stop", call.argument<String>("stop"))
                            putExtra("hint", call.argument<String>("hint"))
                        }
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) startForegroundService(svc) else startService(svc)
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "alsalah/video")
            .setMethodCallHandler { call, result ->
                if (call.method != "makeAyahVideo") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val image = call.argument<String>("image")!!
                val audios = call.argument<List<String>>("audios")!!
                val out = call.argument<String>("out")!!
                // التحويل بياخد ثواني، فبيتعمل بره الـ UI thread.
                Thread {
                    try {
                        AyahVideoMaker.make(image, audios, out)
                        runOnUiThread { result.success(out) }
                    } catch (e: Throwable) {
                        runOnUiThread { result.error("video", e.message, null) }
                    }
                }.start()
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "alsalah/power")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isIgnoringBatteryOptimizations" -> result.success(isIgnoring())
                    "requestIgnoreBatteryOptimizations" -> result.success(requestIgnore())
                    "openAutostartSettings" -> result.success(openAutostart())
                    "manufacturer" -> result.success(Build.MANUFACTURER ?: "")
                    else -> result.notImplemented()
                }
            }
    }

    private fun isIgnoring(): Boolean {
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        return pm.isIgnoringBatteryOptimizations(packageName)
    }

    // بيطلب من المستخدم يستثني التطبيق من توفير البطارية عشان الأذان يوصل في ميعاده.
    private fun requestIgnore(): Boolean {
        val tries = listOf(
            Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS, Uri.parse("package:$packageName")),
            Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS),
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")),
        )
        return tryStart(tries)
    }

    // شاشة "التشغيل التلقائي" عند الشركات اللي بتقفل التطبيقات في الخلفية.
    private fun openAutostart(): Boolean {
        val c = { pkg: String, cls: String -> Intent().setComponent(ComponentName(pkg, cls)) }
        val tries = listOf(
            c("com.miui.securitycenter", "com.miui.permcenter.autostart.AutoStartManagementActivity"),
            c("com.coloros.safecenter", "com.coloros.safecenter.permission.startup.StartupAppListActivity"),
            c("com.coloros.safecenter", "com.coloros.safecenter.startupapp.StartupAppListActivity"),
            c("com.oplus.safecenter", "com.oplus.safecenter.permission.startup.StartupAppListActivity"),
            c("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity"),
            c("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.AddWhiteListActivity"),
            c("com.huawei.systemmanager", "com.huawei.systemmanager.startupmgr.ui.StartupNormalAppListActivity"),
            c("com.huawei.systemmanager", "com.huawei.systemmanager.optimize.process.ProtectActivity"),
            c("com.samsung.android.lool", "com.samsung.android.sm.battery.ui.BatteryActivity"),
            c("com.letv.android.letvsafe", "com.letv.android.letvsafe.AutobootManageActivity"),
            c("com.asus.mobilemanager", "com.asus.mobilemanager.MainActivity"),
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.parse("package:$packageName")),
        )
        return tryStart(tries)
    }

    private fun tryStart(intents: List<Intent>): Boolean {
        for (i in intents) {
            try {
                // من غير resolveActivity: أندرويد 11+ بيخبّي شاشات التطبيقات التانية عنها.
                i.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                startActivity(i)
                return true
            } catch (_: Exception) {
            }
        }
        return false
    }
}
