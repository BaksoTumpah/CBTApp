package com.example.cbtsmansa_demo

import android.app.AppOpsManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.Signature
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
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
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    private val saluranMetode = "cbt/keamanan"
    private val saluranFokus = "cbt/fokus"
    private var pengirimFokus: EventChannel.EventSink? = null
    private var modeUjianAktif = false
    private var keluarDiizinkan = false
    private var ujianDimulai = false // true hanya setelah soal benar-benar tampil (ExamScreen), bukan sejak login/ruang tunggu
    private var pemutarSirine: MediaPlayer? = null
    private var pemutarPeringatan: MediaPlayer? = null
    private val AMBANG_KECERAHAN = 128 // kira-kira 50% dari 255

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
                "tandaiUjianDimulai" -> { ujianDimulai = true; hasil.success(null) }
                "keluarPaksaDenganPeringatan" -> { keluarPaksaDenganPeringatan(); hasil.success(null) }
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
                "bukaPengaturanDnd" -> { bukaPengaturanDnd(); hasil.success(null) }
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
        } else {
            // Jaring pengaman: kalau sesi ujian sebelumnya gagal dibersihkan dengan benar
            // (mis. aplikasi di-kill paksa / proses mati saat ujian aktif), FLAG_SECURE dan
            // DND bisa nyangkut aktif terus padahal modeUjianAktif sudah false. Ini yang
            // bikin layar lain (login, jadwal, dll) ikut kena blur FLAG_SECURE di sebagian HP
            // (mis. MIUI) dan DND ikut nyangkut aktif. Setiap kali layar ini balik ke depan
            // dalam keadaan BUKAN mode ujian, pastikan dua-duanya benar-benar bersih.
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
            pulihkanDnd()
        }
    }

    override fun onStop() {
        super.onStop()
        if (modeUjianAktif && ujianDimulai && !keluarDiizinkan) {
            bunyikanSirine()
            ucapkanPeringatanKeluar()
        }
    }

    override fun onDestroy() {
        try { pemutarSirine?.release() } catch (_: Exception) {}
        try { pemutarPeringatan?.release() } catch (_: Exception) {}
        super.onDestroy()
    }

    override fun onBackPressed() {
        if (modeUjianAktif) return
        super.onBackPressed()
    }

    // CATATAN: DND selama ujian dipaksa ke INTERRUPTION_FILTER_ALARMS ("Hanya Alarm") BUKAN
    // INTERRUPTION_FILTER_NONE ("Senyap Total"). Filter "Hanya Alarm" cuma memblokir
    // notifikasi/panggilan biasa, tapi tetap meloloskan suara kategori alarm (persis suara
    // peringatan ujian ini, yang dipaksa lewat STREAM_ALARM di putarSuara()) DAN tidak
    // mengunci slider volume media seperti yang terjadi kalau pakai Senyap Total. Ini butuh
    // izin "Notification Policy Access" dari siswa (diminta di awal, di layar pengecekan
    // sesudah login) — kalau belum diizinkan, DND dilewati saja (tidak dipaksa aktif), tapi
    // suara peringatan tetap dipaksa lewat STREAM_ALARM seperti biasa.
    private fun aktifkanModeUjian() {
        modeUjianAktif = true
        keluarDiizinkan = false
        ujianDimulai = false
        try { startLockTask() } catch (_: Exception) {}
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        sembunyikanBarSistem()
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.isNotificationPolicyAccessGranted) {
                nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALARMS)
            }
        } catch (_: Exception) {}
    }

    private fun nonaktifkanModeUjian() {
        modeUjianAktif = false
        keluarDiizinkan = true
        ujianDimulai = false
        hentikanSirine()
        try { pemutarPeringatan?.let { if (it.isPlaying) it.stop(); it.release() } } catch (_: Exception) {}
        pemutarPeringatan = null
        try { stopLockTask() } catch (_: Exception) {}
        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        tampilkanBarSistem()
        pulihkanDnd()
    }

    private fun pulihkanDnd() {
        try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (nm.isNotificationPolicyAccessGranted) {
                nm.setInterruptionFilter(NotificationManager.INTERRUPTION_FILTER_ALL)
            }
        } catch (_: Exception) {}
    }

    // Tombol darurat dari dalam aplikasi untuk keluar ujian + lepas sematan layar, dipakai
    // kalau navigasi bawaan Android tidak bisa keluar dari lock task di HP tertentu. Tetap
    // dianggap keluar paksa saat ujian: suara peringatan dibunyikan dan diberi waktu selesai
    // sebelum aplikasi benar-benar ditutup.
    private fun keluarPaksaDenganPeringatan() {
        modeUjianAktif = false
        keluarDiizinkan = true
        bunyikanSirine()
        try { stopLockTask() } catch (_: Exception) {}
        window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        pulihkanDnd()
        tampilkanBarSistem()
        android.os.Handler(mainLooper).postDelayed({
            try { finishAndRemoveTask() } catch (_: Exception) {}
        }, 1700)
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

    // Cek status DND TANPA pernah meminta izin khusus "Notification Policy Access".
    // Kalau izin itu sudah ada (mis. diberikan user sendiri lewat pengaturan HP), pakai
    // info paling akurat dari NotificationManager. Kalau belum, pakai AudioManager.ringerMode
    // sebagai perkiraan (silent/vibrate => DND kemungkinan aktif) — cukup untuk mendeteksi
    // kondisi "siswa tidak akan dengar suara peringatan", tanpa perlu minta izin apa pun.
    private fun cekStatusDnd(): Map<String, Any> {
        return try {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val diizinkan = nm.isNotificationPolicyAccessGranted
            val aktif = if (diizinkan) {
                nm.currentInterruptionFilter != NotificationManager.INTERRUPTION_FILTER_ALL
            } else {
                val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                am.ringerMode != AudioManager.RINGER_MODE_NORMAL
            }
            mapOf("diizinkan" to diizinkan, "aktif" to aktif)
        } catch (_: Exception) {
            mapOf("diizinkan" to false, "aktif" to false)
        }
    }

    // Buka layar Pengaturan Suara/DND BIASA (bukan layar pemberian izin khusus). Siswa
    // nyala/matikan DND sendiri dari sini, aplikasi tidak pernah minta akses khusus apa pun.
    private fun bukaPengaturanDnd() {
        try {
            startActivity(Intent(Settings.ACTION_SOUND_SETTINGS))
        } catch (_: Exception) {}
    }

    // Putar berkas suara bawaan aplikasi (res/raw) sekali saja di stream ALARM volume
    // maksimal. Dipakai untuk sirine & peringatan keluar supaya tidak bergantung pada
    // nada alarm bawaan HP (bisa lemah/beda-beda) atau mesin text-to-speech HP (ada HP
    // yang tidak punya/tidak aktif TTS-nya) — berkas suaranya sudah ikut dibundel di APK.
    private fun putarSuara(namaRaw: String, simpanKe: (MediaPlayer?) -> Unit) {
        // Paksa volume STREAM_ALARM ke maksimum dulu. Dipisah try/catch sendiri: kalau DND
        // (Do Not Disturb) aktif, panggilan ini bisa lempar SecurityException di sebagian HP
        // (butuh izin "Notification Policy Access" yang sengaja TIDAK kita minta). Sebelumnya
        // satu try/catch besar membungkus semuanya, jadi kalau baris ini gagal, MediaPlayer-nya
        // tidak pernah sempat dibuat sama sekali -> suara jadi tidak bunyi sama sekali.
        try {
            val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val maks = am.getStreamMaxVolume(AudioManager.STREAM_ALARM)
            am.setStreamVolume(AudioManager.STREAM_ALARM, maks, 0)
        } catch (_: Exception) {}
        try {
            val resId = resources.getIdentifier(namaRaw, "raw", packageName)
            if (resId == 0) return
            val mp = MediaPlayer()
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            val afd = resources.openRawResourceFd(resId)
            mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            afd.close()
            mp.isLooping = false
            mp.setOnCompletionListener { it.release() }
            mp.prepare()
            mp.start()
            simpanKe(mp)
        } catch (_: Exception) {}
    }

    // Bunyi sekali saja, sekeras mungkin — persis seperti peringatan pelanggaran di ExamBrowser.
    private fun bunyikanSirine() {
        try { pemutarSirine?.release() } catch (_: Exception) {}
        pemutarSirine = null
        putarSuara("sirine_pelanggaran") { pemutarSirine = it }
        try {
            val getar = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            if (getar.hasVibrator()) {
                getar.vibrate(VibrationEffect.createOneShot(1200, VibrationEffect.DEFAULT_AMPLITUDE))
            }
        } catch (_: Exception) {}
    }

    private fun hentikanSirine() {
        try {
            pemutarSirine?.let { if (it.isPlaying) it.stop(); it.release() }
        } catch (_: Exception) {}
        pemutarSirine = null
        try {
            val getar = getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
            getar.cancel()
        } catch (_: Exception) {}
    }

    // Peringatan suara saat siswa keluar dari aplikasi ujian — diputar sekali, volume
    // alarm maksimal, pakai berkas suara bawaan (bukan TTS bawaan HP).
    private fun ucapkanPeringatanKeluar() {
        try { pemutarPeringatan?.release() } catch (_: Exception) {}
        pemutarPeringatan = null
        putarSuara("peringatan_keluar") { pemutarPeringatan = it }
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

    // Catatan: siswa TIDAK diminta mematikan DND miliknya sendiri (filter "Hanya Alarm" yang
    // dipakai saat ujian tidak menghalangi suara peringatan). Yang jadi syarat di sini justru
    // IZIN "Notification Policy Access" itu sendiri — supaya aplikasi BISA menyalakan filter
    // "Hanya Alarm" itu otomatis pas ujian dimulai (lihat aktifkanModeUjian()), tanpa siswa
    // perlu mengutak-atik DND secara manual sama sekali.
    private fun periksaKeamanan(): Map<String, Any> {
        val kecerahan = cekKecerahanLayar()
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return mapOf(
            "root" to periksaRoot(),
            "customRom" to periksaCustomRom(),
            "virtualSpace" to periksaVirtualSpace(),
            "aplikasiMod" to daftarPaketTerpasangDari(daftarPaketMod),
            "aplikasiOverlay" to periksaOverlay(),
            "layananAksesibilitas" to periksaAksesibilitas(),
            "kecerahanRendah" to (kecerahan in 0 until AMBANG_KECERAHAN),
            "dndDiizinkan" to nm.isNotificationPolicyAccessGranted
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
