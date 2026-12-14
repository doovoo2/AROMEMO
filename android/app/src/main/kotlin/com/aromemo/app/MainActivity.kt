package com.aromemo.app

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.Address
import android.location.Geocoder
import android.location.Location
import android.location.LocationManager
import android.os.Build
import android.os.CancellationSignal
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
    }

    private var pendingLocationResult: MethodChannel.Result? = null
    private var activeLocationSignal: CancellationSignal? = null
    private val backupDocuments by lazy { BackupDocuments(this) }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (!backupDocuments.finish(requestCode, resultCode, data)) {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun onDestroy() {
        activeLocationSignal?.cancel()
        activeLocationSignal = null
        pendingLocationResult = null
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveDiaryFile", "openDiaryFile" -> backupDocuments.pick(
                        call.argument<String>("name"), call.method == "saveDiaryFile", result
                    )
                    "getCoarseLocation" -> handleGetCoarseLocation(result)
                    "reverseGeocode" -> handleReverseGeocode(
                        call.argument<Double>("lat"),
                        call.argument<Double>("lon"),
                        call.argument<String>("lang") ?: "ko",
                        result
                    )
                    "sdkInt" -> result.success(Build.VERSION.SDK_INT)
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

    private fun handleGetCoarseLocation(result: MethodChannel.Result) {
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.ACCESS_COARSE_LOCATION
        ) == PackageManager.PERMISSION_GRANTED
        if (granted) {
            fetchBestLocation(result)
            return
        }
        // 진행 중인 요청이 있으면 중복 요청하지 않고 null 반환
        if (pendingLocationResult != null) {
            result.success(null)
            return
        }
        pendingLocationResult = result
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
        if (requestCode == REQ_COARSE_LOCATION) {
            val cb = pendingLocationResult
            pendingLocationResult = null
            if (cb != null) {
                val granted = grantResults.isNotEmpty() &&
                    grantResults[0] == PackageManager.PERMISSION_GRANTED
                if (granted) {
                    fetchBestLocation(cb)
                } else {
                    cb.success(null)
                }
            }
        }
    }

    @Suppress("MissingPermission")
    private fun fetchBestLocation(result: MethodChannel.Result) {
        try {
            val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
            if (lm == null) {
                result.success(null)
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
                if (loc != null && (best == null || loc.time > best.time)) {
                    best = loc
                }
            }
            if (best != null) {
                result.success(mapOf("lat" to best.latitude, "lon" to best.longitude))
                return
            }
            // Android 11+ 단일 위치 조회 폴백
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                val activeProvider = when {
                    fused && lm.isProviderEnabled(LocationManager.FUSED_PROVIDER) ->
                        LocationManager.FUSED_PROVIDER
                    lm.isProviderEnabled(LocationManager.NETWORK_PROVIDER) -> LocationManager.NETWORK_PROVIDER
                    lm.isProviderEnabled(LocationManager.GPS_PROVIDER) -> LocationManager.GPS_PROVIDER
                    else -> null
                }
                if (activeProvider != null) {
                    activeLocationSignal?.cancel()
                    val signal = CancellationSignal()
                    activeLocationSignal = signal
                    var replied = false
                    lm.getCurrentLocation(activeProvider, signal, mainExecutor) { loc ->
                        if (activeLocationSignal === signal) {
                            activeLocationSignal = null
                        }
                        if (!replied) {
                            replied = true
                            if (loc != null) {
                                result.success(mapOf("lat" to loc.latitude, "lon" to loc.longitude))
                            } else {
                                result.success(null)
                            }
                        }
                    }
                    return
                }
            }
            result.success(null)
        } catch (_: Exception) {
            result.success(null)
        }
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
