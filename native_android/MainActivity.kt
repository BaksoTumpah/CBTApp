package com.example.cbtsmansa_demo

import android.app.AppOpsManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.Signature
import android.media.AudioManager
import android.media.ToneGenerator
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.VibrationEffect
import android.os.Vibrator
import android.provider.Settings
import android.speech.tts.TextToSpeech
import java.util.Locale
import android.view.WindowManager
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    private val saluranMetode = "cbt/keamanan"
    private val saluranFokus = "cbt/fokus"
    private var pengirimFokus: EventChannel.EventSink? = null
    private var modeUjianAktif = false
    private var keluarDiizinkan = false
    private var nadaSirine: ToneGenerator? = null
    private var tts: TextToSpeech? = null
    private var ttsSiap = false

    private val daftarAksesibilitasAman = setOf(
        "com.google.android.marvin.talkback",
        "com.android.talkback",
        "com.samsung.android.accessibility.talkback",
        "com.google.android.accessibility.switchaccess",
        "com.google.android.accessibility.selecttospeak",
        "com.google.android.accessibility.voiceaccess",
        "com.google.android.apps.accessibility.voiceaccess",
        "com.google.android.marvin.commander"
    )

    // Nama paket/label aplikasi "AI jawaban mengambang" (floating assistant) yang biasa
    // dipakai curang saat ujian: bubble/overlay yang bisa scan soal lalu jawab otomatis.
    // Dicocokkan sebagai potongan teks (boleh di tengah kata) karena biasanya jadi bagian
    // nama aplikasi/paketnya, bukan kata lepas.
    private val kataKunciSubstring = setOf(
        "mengambang", "floating", "flow", "jawaban", "jawab", "answer", "question",
        "bubble", "cheat", "contek", "nyontek", "solver", "assistant", "asisten",
        "chatgpt", "gemini", "overlay", "quizlet", "quiz", "soal", "homework", "tugas"
    )

    // Kata kunci pendek/ambigu (bisa jadi bagian kata lain seperti "mail", "paint", "chain")
    // — hanya dianggap cocok jika berdiri sendiri sebagai satu token utuh, bukan potongan kata.
    private val kataKunciToken = setOf("ai", "flo", "gpt", "qa")

    private fun cocokKataKunciMencurigakan(teks: String): Boolean {
        if (teks.isBlank()) return false
        val t = teks.lowercase()
        if (kataKunciSubstring.any { t.contains(it) }) return true
        val token = t.split(Regex("[^a-z0-9]+")).filter { it.isNotBlank() }
        return token.any { kataKunciToken.contains(it) }
    }

    private fun labelAplikasi(paket: String): String {
        return try {
            val info = packageManager.getApplicationInfo(paket, 0)
            packageManager.getApplicationLabel(info).toString()
        } catch (_: Exception) {
            ""
        }
    }

    // Aplikasi bawaan Android (sistem/pabrikan HP), bukan aplikasi pihak ketiga yang diinstal
    // pengguna. Aplikasi bawaan diabaikan dari pemeriksaan floating/aksesibilitas, karena
    // beberapa merek HP punya aplikasi/layanan bawaan bernama mirip kata kunci mencurigakan
    // (mis. asisten digital bawaan) tapi bukan aplikasi contekan.
    private fun aplikasiSistem(paket: String): Boolean {
        return try {
            val info = packageManager.getApplicationInfo(paket, 0)
            val flags = info.flags
            (flags and android.content.pm.ApplicationInfo.FLAG_SYSTEM) != 0 ||
                (flags and android.content.pm.ApplicationInfo.FLAG_UPDATED_SYSTEM_APP) != 0
        } catch (_: Exception) {
            false
        }
    }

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
                "bunyikanSirine" -> { bunyikanSirine(); hasil.success(null) }
                "hentikanSirine" -> { hentikanSirine(); hasil.success(null) }
                "cekKecerahanLayar" -> hasil.success(cekKecerahanLayar())
                "bukaPengaturanKecerahan" -> { bukaPengaturanKecerahan(); hasil.success(null) }
                "cekStatusDnd" -> hasil.success(cekStatusDnd())
                "verifikasiTandaTangan" -> {
                    val harapan = panggilan.argument<String>("harapan") ?: ""
                    hasil.success(verifikasiTandaTangan(harapan))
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

    override fun onResume() {
        super.onResume()
        if (modeUjianAktif) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
            sembunyikanBarSistem()
        }
    }

    override fun onStop() {
        super.onStop()
        if (modeUjianAktif && !keluarDiizinkan) {
            bunyikanSirine()
            ucapkanPeringatanKeluar()
        }
    }

    override fun onDestroy() {
        try { tts?.stop(); tts?.shutdown() } catch (_: Exception) {}
        try { nadaSirine?.release() } catch (_: Exception) {}
        super.onDestroy()
    }

    override fun onBackPressed() {
        if (modeUjianAktif) return
        super.onBackPressed()
    }

    private fun aktifkanModeUjian() {
        modeUjianAktif = true
        keluarDiizinkan = false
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
        keluarDiizinkan = true
        hentikanSirine()
        try { tts?.stop() } catch (_: Exception) {}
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

    private fun bukaPengaturanKecerahan() {
        try {
            startActivity(Intent(Settings.ACTION_DISPLAY_SETTINGS))
        } catch (_: Exception) {}
    }

    private fun cekKecerahanLayar(): Int {
        return try {
            Settings.System.getInt(contentResolver, Settings.System.SCREEN_BRIGHTNESS)
        } catch (_: Exception) {
            -1
        }
    }

    private fun cekStatusDnd(): Map<String, Any> {
        return try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val diizinkan = nm.isNotificationPolicyAccessGranted
            val aktif = diizinkan && nm.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_ALL
            mapOf("diizinkan" to diizinkan, "aktif" to aktif)
        } catch (_: Exception) {
            mapOf("diizinkan" to false, "aktif" to false)
        }
    }

    // Bunyi sekali saja, sekeras mungkin (bukan nada alarm bawaan HP yang dipilih pengguna
    // dan bisa lemah/senyap) — persis seperti peringatan pelanggaran di ExamBrowser.
    private fun bunyikanSirine() {
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val maks = am.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            am.setStreamVolume(AudioManager.STREAM_ALARM, maks, 0)
            try { nadaSirine?.release() } catch (_: Exception) {}
            val tg = ToneGenerator(AudioManager.STREAM_ALARM, 100)
            tg.startTone(ToneGenerator.TONE_CDMA_ABBR_ALERT, 1500)
            nadaSirine = tg
            try {
                val getar = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                if (getar.hasVibrator()) {
                    getar.vibrate(VibrationEffect.createOneShot(1200, VibrationEffect.DEFAULT_AMPLITUDE))
                }
            } catch (_: Exception) {}
        } catch (_: Exception) {}
    }

    private fun hentikanSirine() {
        try {
            nadaSirine?.let {
                it.stopTone()
                it.release()
            }
        } catch (_: Exception) {}
        nadaSirine = null
        try {
            val getar = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            getar.cancel()
        } catch (_: Exception) {}
    }

    // Peringatan suara (text-to-speech) saat siswa keluar dari aplikasi ujian, persis seperti
    // notifikasi suara ExamBrowser — diucapkan sekali, volume alarm maksimal.
    private fun ucapkanPeringatanKeluar() {
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val maks = am.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            am.setStreamVolume(AudioManager.STREAM_ALARM, maks, 0)
            val teks = "Peringatan. Anda telah keluar dari aplikasi ujian. Segera kembali."
            if (tts == null) {
                tts = TextToSpeech(this) { status ->
                    ttsSiap = status == TextToSpeech.SUCCESS
                    if (ttsSiap) {
                        tts?.language = Locale("id", "ID")
                        ucapkanSekarang(teks)
                    }
                }
            } else if (ttsSiap) {
                ucapkanSekarang(teks)
            }
        } catch (_: Exception) {}
    }

    private fun ucapkanSekarang(teks: String) {
        try {
            val params = Bundle()
            params.putInt(TextToSpeech.Engine.KEY_PARAM_STREAM, AudioManager.STREAM_ALARM)
            tts?.speak(teks, TextToSpeech.QUEUE_FLUSH, params, "cbt_peringatan_keluar")
        } catch (_: Exception) {}
    }

    private fun verifikasiTandaTangan(harapan: String): Boolean {
        if (harapan.isBlank()) return true
        return try {
            val tandaTangan = ambilSignature() ?: return false
            val digest = MessageDigest.getInstance("SHA-256")
            val hashBytes = digest.digest(tandaTangan)
            val hex = hashBytes.joinToString("") { "%02x".format(it) }
            hex.equals(harapan.replace(":", "").trim(), ignoreCase = true)
        } catch (_: Exception) {
            false
        }
    }

    @Suppress("DEPRECATION")
    private fun ambilSignature(): ByteArray? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val info = packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNING_CERTIFICATES)
                val sigInfo = info.signingInfo
                val tanda: Array<Signature>? = if (sigInfo?.hasMultipleSigners() == true) {
                    sigInfo.apkContentsSigners
                } else {
                    sigInfo?.signingCertificateHistory
                }
                tanda?.firstOrNull()?.toByteArray()
            } else {
                val info = packageManager.getPackageInfo(packageName, PackageManager.GET_SIGNATURES)
                info.signatures?.firstOrNull()?.toByteArray()
            }
        } catch (_: Exception) {
            null
        }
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

    // aplikasi pihak ketiga (bukan bawaan Android) dengan nama mencurigakan DAN izin overlay aktif
    @Suppress("DEPRECATION")
    private fun periksaOverlay(): List<String> {
        val hasil = mutableListOf<String>()
        try {
            val pm = packageManager
            val aplikasi = pm.getInstalledApplications(PackageManager.GET_META_DATA)
            val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
            for (info in aplikasi) {
                if (info.packageName == packageName) continue
                if (aplikasiSistem(info.packageName)) continue
                val label = try { pm.getApplicationLabel(info).toString() } catch (_: Exception) { "" }
                if (!cocokKataKunciMencurigakan(info.packageName) && !cocokKataKunciMencurigakan(label)) continue
                try {
                    val kode = appOps.checkOpNoThrow(AppOpsManager.OPSTR_SYSTEM_ALERT_WINDOW, info.uid, info.packageName)
                    if (kode == AppOpsManager.MODE_ALLOWED) hasil.add(info.packageName)
                } catch (_: Exception) {}
            }
        } catch (_: Exception) {}
        return hasil
    }

    // layanan aksesibilitas pihak ketiga dengan nama mencurigakan, kecuali yang ada di daftar aman
    private fun periksaAksesibilitas(): List<String> {
        val hasil = mutableListOf<String>()
        try {
            val nilai = Settings.Secure.getString(contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES)
            if (!nilai.isNullOrBlank()) {
                for (bagian in nilai.split(":")) {
                    val paket = bagian.substringBefore("/")
                    if (paket.isBlank() || daftarAksesibilitasAman.contains(paket)) continue
                    if (aplikasiSistem(paket)) continue
                    val label = labelAplikasi(paket)
                    if (cocokKataKunciMencurigakan(paket) || cocokKataKunciMencurigakan(label)) hasil.add(paket)
                }
            }
        } catch (_: Exception) {}
        return hasil
    }
}
