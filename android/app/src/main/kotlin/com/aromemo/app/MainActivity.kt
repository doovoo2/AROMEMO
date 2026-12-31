package com.aromemo.app

import android.Manifest
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.pm.ActivityInfo
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.location.Address
import android.location.Geocoder
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Bundle
import android.os.CancellationSignal
import android.os.Handler
import android.os.Looper
import android.os.PersistableBundle
import android.os.SystemClock
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.Locale

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.fragrancediary/native"
        private const val REQ_COARSE_LOCATION = 4102
        private const val REQ_NOTIFICATIONS = 4105

        // 이보다 오래된 마지막 위치는 바로 쓰지 않고 지금 위치를 다시 찾습니다.
        private const val FRESH_LOCATION_MS = 30L * 60 * 1000
        private const val LOCATION_LOOKUP_MS = 12L * 1000

        // 화면의 짧은 쪽이 이 값보다 좁으면 휴대폰입니다(Android의 태블릿 기준). 펼친 폴더블은 이보다 넓습니다.
        private const val LARGE_SCREEN_MIN_DP = 600
    }

    private val locationWaiters = mutableListOf<MethodChannel.Result>()
    private var askingLocationPermission = false
    private var cancelLocationLookup: (() -> Unit)? = null
    private val backupDocuments by lazy { BackupDocuments(this) }

    private val notifications by lazy { DiaryNotifications(applicationContext) }
    private val notificationWaiters = mutableListOf<MethodChannel.Result>()
    private var askingNotifications = false
    private var notificationTap: String? = null
    private lateinit var nativeChannel: MethodChannel

    override fun onCreate(savedInstanceState: Bundle?) {
        notificationTap = if (savedInstanceState != null) {
            savedInstanceState.getString("notificationTap")
        } else if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0) {
            DiaryNotifications.tap(intent)
        } else null
        super.onCreate(savedInstanceState)
        keepPhonePortrait(resources.configuration)
    }

    override fun onSaveInstanceState(outState: Bundle) {
        outState.putString("notificationTap", notificationTap)
        super.onSaveInstanceState(outState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        notificationTap = DiaryNotifications.tap(intent) ?: return
        nativeChannel.invokeMethod("notificationTapped", null)
    }

    override fun onStart() {
        super.onStart()
        DiaryNotifications.visible = true
    }

    override fun onStop() {
        DiaryNotifications.visible = false
        super.onStop()
    }

    // 폴더블을 접거나 펼 때, 화면 분할을 끝낼 때도 여기로 옵니다.
    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        keepPhonePortrait(newConfig)
    }

    // 휴대폰만 세로로 고정합니다(가로에서는 다이어리가 거의 보이지 않음). 태블릿과 펼친 폴더블은 그대로 돌아갑니다.
    // 화면 분할 중에는 넓은 기기도 창이 좁아 휴대폰으로 보이므로 고정하지 않습니다.
    private fun keepPhonePortrait(config: Configuration) {
        val phone = config.smallestScreenWidthDp < LARGE_SCREEN_MIN_DP && !isInMultiWindowMode
        requestedOrientation = if (phone) {
            ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
        } else {
            ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (!backupDocuments.finish(requestCode, resultCode, data)) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun onDestroy() {
        cancelLocationLookup?.invoke()
        cancelLocationLookup = null
        locationWaiters.clear()
        replyNotifications()
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        nativeChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        nativeChannel
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveDiaryFile", "openDiaryFile" -> backupDocuments.pick(
                        call.argument<String>("name"), call.method == "saveDiaryFile", result
                    )
                    "takeInterruptedBackup" -> result.success(backupDocuments.takeInterrupted())
                    "copySensitiveText" -> copySensitiveText(call.argument<String>("text"), result)
                    "notificationStatus" -> result.success(notifications.status())
                    "blockedNotificationKinds" -> result.success(notifications.blockedKinds())
                    "exactNotifications" -> result.success(notifications.exactAllowed())
                    "openExactNotificationSettings" ->
                        result.success(DiaryNotifications.openExactSettings(this))
                    "requestNotifications" -> requestNotifications(result)
                    "openNotificationSettings" -> result.success(DiaryNotifications.openSettings(this))
                    "takeNotificationTap" -> result.success(notificationTap.also { notificationTap = null })
                    "scheduleNotifications" -> {
                        val args = call.arguments as? Map<*, *>
                        val service = notifications
                        DiaryNotifications.worker.execute {
                            val saved = args != null && service.replace(args)
                            runOnUiThread { result.success(saved) }
                        }
                    }
                    "storeAgeRange" -> StoreAge.read(this, result)
                    "hasLocationAccess" -> result.success(hasLocationAccess())
                    "getCoarseLocation" -> handleGetCoarseLocation(result)
                    "reverseGeocode" -> handleReverseGeocode(
                        call.argument<Double>("lat"),
                        call.argument<Double>("lon"),
                        call.argument<String>("lang") ?: "ko",
                        result
                    )
                    "sharePng" -> {
                        val bytes = call.argument<ByteArray>("bytes")
                        val filename = call.argument<String>("filename") ?: "fragrance_diary_card.png"
                        val text = call.argument<String>("text") ?: ""
                        if (bytes == null || bytes.isEmpty()) {
                            result.success(false)
                        } else {
                            result.success(sharePngBytes(bytes, filename, text))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    // 일기 백업을 복사합니다. '민감한 내용'으로 표시해 시스템 미리보기와 키보드의 클립보드 기록에 보이지 않게 합니다.
    private fun copySensitiveText(text: String?, result: MethodChannel.Result) {
        try {
            val clip = ClipData.newPlainText("Aromemo", requireNotNull(text))
            clip.description.extras = PersistableBundle().apply {
                putBoolean("android.content.extra.IS_SENSITIVE", true)
            }
            (getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager).setPrimaryClip(clip)
            result.success(null)
        } catch (_: Exception) {
            // 약 1MB가 넘으면 시스템이 거부합니다. 앱은 사진을 뺀 백업으로 다시 시도합니다.
            result.error("copy", null, null)
        }
    }

    private fun requestNotifications(result: MethodChannel.Result) {
        notificationWaiters.add(result)
        if (askingNotifications || askingLocationPermission) return
        askNotifications()
    }

    private fun askNotifications() {
        if (Build.VERSION.SDK_INT < 33 || notifications.status() != "ask") {
            replyNotifications()
            return
        }
        askingNotifications = true
        try {
            ActivityCompat.requestPermissions(
                this, arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQ_NOTIFICATIONS
            )
        } catch (_: Exception) {
            replyNotifications()
        }
    }

    private fun replyNotifications() {
        askingNotifications = false
        if (notificationWaiters.isEmpty()) return
        val waiting = notificationWaiters.toList()
        notificationWaiters.clear()
        val value = notifications.status()
        for (result in waiting) result.success(value)
    }

    // 위치를 찾습니다. 이미 묻거나 찾는 중이면 같은 결과를 함께 기다립니다
    // (따로 null을 주면 앱이 서울 날씨로 굳고, 뒤에 온 실제 위치를 버렸음).
    private fun handleGetCoarseLocation(result: MethodChannel.Result) {
        locationWaiters.add(result)
        if (askingNotifications) return
        askLocation()
    }

    // 위치를 허용했는지만 봅니다(허용 창을 띄우지 않음).
    private fun hasLocationAccess(): Boolean = ContextCompat.checkSelfPermission(
        this,
        Manifest.permission.ACCESS_COARSE_LOCATION
    ) == PackageManager.PERMISSION_GRANTED

    private fun askLocation() {
        if (hasLocationAccess()) {
            askingLocationPermission = false
            if (cancelLocationLookup == null) fetchBestLocation()
            return
        }
        if (askingLocationPermission) return
        askingLocationPermission = true
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.ACCESS_COARSE_LOCATION),
            REQ_COARSE_LOCATION
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_NOTIFICATIONS) {
            if (!askingNotifications) return
            if (grantResults.isNotEmpty()) notifications.markAsked()
            replyNotifications()
            if (locationWaiters.isNotEmpty() && cancelLocationLookup == null) askLocation()
            return
        }
        if (requestCode != REQ_COARSE_LOCATION || !askingLocationPermission) return
        askingLocationPermission = false
        if (notificationWaiters.isNotEmpty()) askNotifications()
        if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
            if (cancelLocationLookup == null) fetchBestLocation()
        } else {
            replyLocation(null)
        }
    }

    private fun replyLocation(loc: Location?, stale: Boolean = false) {
        cancelLocationLookup = null
        val waiting = locationWaiters.toList()
        locationWaiters.clear()
        val value = loc?.let {
            mapOf("lat" to it.latitude, "lon" to it.longitude, "stale" to stale)
        }
        for (result in waiting) result.success(value)
    }

    @Suppress("MissingPermission")
    private fun fetchBestLocation() {
        try {
            val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
            if (lm == null) {
                replyLocation(null)
                return
            }
            // Android 12+ 통합 제공자(FUSED)는 다른 제공자에 최근 위치가 없을 때도 값을 갖고 있는 일이 많습니다.
            val fused = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
                lm.allProviders.contains(LocationManager.FUSED_PROVIDER)
            val providers = listOfNotNull(
                if (fused) LocationManager.FUSED_PROVIDER else null,
                LocationManager.NETWORK_PROVIDER,
                LocationManager.GPS_PROVIDER,
                LocationManager.PASSIVE_PROVIDER
            )
            var best: Location? = null
            for (p in providers) {
                val loc = try {
                    if (lm.isProviderEnabled(p)) lm.getLastKnownLocation(p) else null
                } catch (_: Exception) {
                    null
                }
                if (loc != null &&
                    (best == null || loc.elapsedRealtimeNanos > best.elapsedRealtimeNanos)
                ) {
                    best = loc
                }
            }
            val last = best
            if (last != null && locationAgeMs(last) <= FRESH_LOCATION_MS) {
                replyLocation(last)
                return
            }
            // 마지막 위치가 없거나 오래됐으면(다른 도시에서 받은 값일 수 있음) 지금 위치를 한 번 찾습니다.
            val provider = providers.firstOrNull {
                it != LocationManager.PASSIVE_PROVIDER && lm.isProviderEnabled(it)
            }
            if (provider == null) {
                replyLocation(last, stale = true)
                return
            }
            try {
                lookUpLocation(lm, provider, last)
            } catch (_: Exception) {
                cancelLocationLookup?.invoke()
                replyLocation(last, stale = true)
            }
        } catch (_: Exception) {
            cancelLocationLookup?.invoke()
            replyLocation(null)
        }
    }

    private fun locationAgeMs(loc: Location): Long =
        (SystemClock.elapsedRealtimeNanos() - loc.elapsedRealtimeNanos) / 1_000_000

    // 지금 위치를 한 번 찾습니다. 시간 안에 못 찾으면 [last]를 오래된 값이라고 표시해 돌려줍니다.
    @Suppress("MissingPermission", "DEPRECATION")
    private fun lookUpLocation(lm: LocationManager, provider: String, last: Location?) {
        val handler = Handler(Looper.getMainLooper())
        var done = false
        lateinit var stop: () -> Unit
        fun finish(loc: Location?) {
            if (done) return
            done = true
            handler.removeCallbacksAndMessages(null)
            stop()
            if (loc != null) replyLocation(loc) else replyLocation(last, stale = true)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val signal = CancellationSignal()
            stop = { signal.cancel() }
            cancelLocationLookup = { done = true; handler.removeCallbacksAndMessages(null); stop() }
            lm.getCurrentLocation(provider, signal, mainExecutor) { finish(it) }
        } else {
            val listener = object : LocationListener {
                override fun onLocationChanged(location: Location) = finish(location)

                // Android 10 이하에서는 아래 셋을 구현하지 않으면 앱이 멈춥니다.
                override fun onProviderEnabled(provider: String) = Unit
                override fun onProviderDisabled(provider: String) = finish(null)

                @Deprecated("Deprecated in Java")
                override fun onStatusChanged(provider: String?, status: Int, extras: Bundle?) = Unit
            }
            stop = { lm.removeUpdates(listener) }
            cancelLocationLookup = { done = true; handler.removeCallbacksAndMessages(null); stop() }
            lm.requestSingleUpdate(provider, listener, Looper.getMainLooper())
        }
        if (!done) handler.postDelayed({ finish(null) }, LOCATION_LOOKUP_MS)
    }

    // 좌표 → 시·구 이름. 기기 운영체제의 주소 변환 기능만 쓰고, 외부 지명 서비스로 좌표를 보내지 않습니다.
    private fun handleReverseGeocode(
        lat: Double?,
        lon: Double?,
        lang: String,
        result: MethodChannel.Result
    ) {
        if (lat == null || lon == null || !Geocoder.isPresent()) {
            result.success(null)
            return
        }
        try {
            val geocoder = Geocoder(this, Locale.forLanguageTag(lang))
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                var replied = false
                geocoder.getFromLocation(lat, lon, 1, object : Geocoder.GeocodeListener {
                    override fun onGeocode(addresses: MutableList<Address>) {
                        runOnUiThread {
                            if (!replied) {
                                replied = true
                                result.success(regionName(addresses.firstOrNull()))
                            }
                        }
                    }

                    override fun onError(errorMessage: String?) {
                        runOnUiThread {
                            if (!replied) {
                                replied = true
                                result.success(null)
                            }
                        }
                    }
                })
            } else {
                Thread {
                    val name = try {
                        @Suppress("DEPRECATION")
                        regionName(geocoder.getFromLocation(lat, lon, 1)?.firstOrNull())
                    } catch (_: Exception) {
                        null
                    }
                    runOnUiThread { result.success(name) }
                }.start()
            }
        } catch (_: Exception) {
            result.success(null)
        }
    }

    private fun regionName(address: Address?): String? {
        if (address == null) return null
        return listOf(address.locality, address.subAdminArea, address.adminArea)
            .firstOrNull { !it.isNullOrBlank() }
    }

    private fun sharePngBytes(bytes: ByteArray, filename: String, text: String): Boolean {
        if (bytes.isEmpty() || bytes.size > 15 * 1024 * 1024) return false
        return try {
            val dir = File(cacheDir, "shared_cards").apply { mkdirs() }
            // 받는 앱이 아직 읽는 중일 수 있어 하루 지난 카드만 지웁니다.
            val expired = System.currentTimeMillis() - 24L * 60 * 60 * 1000
            dir.listFiles()?.forEach { if (it.isFile && it.lastModified() < expired) it.delete() }
            val stem = filename
                .removeSuffix(".png")
                .replace(Regex("[^a-zA-Z0-9_-]"), "_")
                .trim('_')
                .take(64)
                .ifEmpty { "fragrance_diary_card" }
            val safeName = "$stem.png"
            val outFile = File(dir, safeName)
            if (outFile.canonicalFile.parentFile != dir.canonicalFile) return false
            outFile.writeBytes(bytes)
            val uri = FileProvider.getUriForFile(
                this,
                "$packageName.fileprovider",
                outFile
            )
            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, uri)
                if (text.isNotEmpty()) putExtra(Intent.EXTRA_TEXT, text)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(Intent.createChooser(shareIntent, null))
            true
        } catch (_: Exception) {
            false
        }
    }
}
