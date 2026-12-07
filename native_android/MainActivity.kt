package com.example.cbtsmansa_demo

import android.app.AppOpsManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.view.WindowManager
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val saluranMetode = "cbt/keamanan"
    private val saluranFokus = "cbt/fokus"
    private var pengirimFokus: EventChannel.EventSink? = null
    private var modeUjianAktif = false

    private val daftarAksesibilitasAman = setOf(
        "com.google.android.marvin.talkback",
        "com.android.talkback",
        "com.samsung.android.accessibility.talkback",
        "com.google.android.accessibility.switchaccess",
        "com.google.android.accessibility.selecttospeak"
    )

    private val daftarPaketVirtualSpace = setOf(
        "com.lbe.parallel.intl", "com.lbe.parallel", "com.excelliance.multiaccounts",
        "com.lody.virtual", "io.va.exposed", "io.va.exposed64",
        "com.qihoo360.mobilesafe.opti.dualspace", "com.jiubang.commerce.gomultiple",
        "com.dual.space.parallel", "com.dolphin.multiuser", "com.hola.multiple.accounts",
        "com.ludashi.dualspace", "com.cloneapp.multiple"
    )

    private val daftarPaketMod = setOf(
        "com.gmd.autoclicker", "cz.mobilesoft.appblock.autoclicker", "com.tool.autoclick",
        "com.topjohnwu.magisk", "me.weishu.exposed", "me.weishu.exp", "org.lsposed.manager",
        "com.z4mod.z4root", "com.noshufou.android.su", "com.koushikdutta.superuser",
        "eu.chainfire.supersu", "com.kingroot.kinguser", "com.kingo.root"
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, saluranMetode).setMethodCallHandler { panggilan, hasil ->
            when (panggilan.method) {
                "aktifkanModeUjian" -> { aktifkanModeUjian(); hasil.success(null) }
                "nonaktifkanModeUjian" -> { nonaktifkanModeUjian(); hasil.success(null) }
                "periksaKeamanan" -> hasil.success(periksaKeamanan())
                "mintaIzinNotifikasiSenyap" -> { mintaIzinNotifikasiSenyap(); hasil.success(null) }
                "bukaPengaturanAplikasi" -> {
                    val paket = panggilan.argument<String>("paket")
                    if (paket != null) bukaPengaturanAplikasi(paket)
                    hasil.success(null)
                }
                else -> hasil.notImplemented()
            }
        }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, saluranFokus).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(args: Any?, sink: EventChannel.EventSink?) { pengirimFokus = sink }
            override fun onCancel(args: Any?) { pengirimFokus = null }
        })
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (modeUjianAktif) {
            try { pengirimFokus?.success(hasFocus) } catch (_: Exception) {}
        }
    }

    private fun aktifkanModeUjian() {
        modeUjianAktif = true
        try { startLockTask() } catch (_: Exception) {}
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        sembunyikanBarSistem()
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.isNotificationPolicyAccessGranted) {
                nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_NONE)
            }
        } catch (_: Exception) {}
    }

    private fun nonaktifkanModeUjian() {
        modeUjianAktif = false
        try { stopLockTask() } catch (_: Exception) {}
        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        tampilkanBarSistem()
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.isNotificationPolicyAccessGranted) {
                nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALL)
            }
        } catch (_: Exception) {}
    }

    private fun sembunyikanBarSistem() {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        val pengontrol = WindowInsetsControllerCompat(window, window.decorView)
        pengontrol.hide(WindowInsetsCompat.Type.systemBars())
        pengontrol.systemBarsBehavior = WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
    }

    private fun tampilkanBarSistem() {
        WindowCompat.setDecorFitsSystemWindows(window, true)
        val pengontrol = WindowInsetsControllerCompat(window, window.decorView)
        pengontrol.show(WindowInsetsCompat.Type.systemBars())
    }

    private fun mintaIzinNotifikasiSenyap() {
        try {
            startActivity(Intent(Settings.ACTION_NOTIFICATION_POLICY_ACCESS_SETTINGS))
        } catch (_: Exception) {}
    }

    private fun bukaPengaturanAplikasi(paket: String) {
        try {
            val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
            intent.data = Uri.parse("package:$paket")
            startActivity(intent)
        } catch (_: Exception) {}
    }

    private fun periksaKeamanan(): Map<String, Any> {
        return mapOf(
            "root" to periksaRoot(),
            "customRom" to periksaCustomRom(),
            "virtualSpace" to periksaVirtualSpace(),
            "aplikasiMod" to daftarPaketTerpasangDari(daftarPaketMod),
            "aplikasiOverlay" to periksaOverlay(),
            "layananAksesibilitas" to periksaAksesibilitas()
        )
    }

    private fun periksaRoot(): Boolean {
        val jalurSu = listOf(
            "/system/app/Superuser.apk", "/sbin/su", "/system/bin/su", "/system/xbin/su",
            "/data/local/xbin/su", "/data/local/bin/su", "/system/sd/xbin/su",
            "/system/bin/failsafe/su", "/data/local/su", "/su/bin/su",
            "/system/xbin/magisk", "/data/adb/magisk"
        )
        for (jalur in jalurSu) {
            try { if (File(jalur).exists()) return true } catch (_: Exception) {}
        }
        val tag = Build.TAGS
        if (tag != null && tag.contains("test-keys")) return true
        return false
    }

    private fun periksaCustomRom(): Boolean {
        val fp = (Build.FINGERPRINT ?: "").lowercase()
        val tanda = listOf("generic", "unknown", "emulator", "google_sdk", "sdk_gphone", "genymotion")
        return tanda.any { fp.contains(it) }
    }

    private fun periksaVirtualSpace(): Boolean = daftarPaketTerpasangDari(daftarPaketVirtualSpace).isNotEmpty()

    private fun daftarPaketTerpasangDari(daftar: Set<String>): List<String> {
        val hasil = mutableListOf<String>()
        try {
            val pm = packageManager
            for (paket in daftar) {
                try {
                    pm.getPackageInfo(paket, 0)
                    hasil.add(paket)
                } catch (_: PackageManager.NameNotFoundException) {
                } catch (_: Exception) {}
            }
        } catch (_: Exception) {}
        return hasil
    }

    @Suppress("DEPRECATION")
    private fun periksaOverlay(): List<String> {
        val hasil = mutableListOf<String>()
        try {
            val pm = packageManager
            val aplikasi = pm.getInstalledApplications(PackageManager.GET_META_DATA)
            val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            for (info in aplikasi) {
                if (info.packageName == packageName) continue
                try {
                    val kode = appOps.checkOpNoThrow(AppOpsManager.OPSTR_SYSTEM_ALERT_WINDOW, info.uid, info.packageName)
                    if (kode == AppOpsManager.MODE_ALLOWED) hasil.add(info.packageName)
                } catch (_: Exception) {}
            }
        } catch (_: Exception) {}
        return hasil
    }

    private fun periksaAksesibilitas(): List<String> {
        val hasil = mutableListOf<String>()
        try {
            val nilai = Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES)
            if (!nilai.isNullOrBlank()) {
                for (bagian in nilai.split(":")) {
                    val paket = bagian.substringBefore("/")
                    if (paket.isNotBlank() && !daftarAksesibilitasAman.contains(paket)) hasil.add(paket)
                }
            }
        } catch (_: Exception) {}
        return hasil
    }
}
