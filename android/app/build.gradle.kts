import java.io.FileInputStream
import java.io.InputStreamReader
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
    id("com.google.gms.google-services")
    id("com.google.firebase.crashlytics")
}

// LINE SDK 5.11.1이 가져오는 옛 런타임의 parcel 클래스가 RevenueCat의 parcelize 런타임과 겹친다.
// LINE SDK는 새 런타임에도 있는 @Parcelize만 참조하며 옛 extensions 클래스는 쓰지 않는다.
configurations.configureEach {
    exclude(group = "org.jetbrains.kotlin", module = "kotlin-android-extensions-runtime")
}

// 스토어 업로드 키. android/key.properties(깃 제외 대상)에 아래 네 값을 넣으면 릴리스가 그 키로 서명됩니다.
//   storeFile=C:/keys/fragrance-diary-upload.jks
//   storePassword=...
//   keyAlias=upload
//   keyPassword=...
// 기존 설치를 유지하기 위해 테스트 APK는 항상 같은 디버그 키로 서명합니다.
val storeBuild = System.getenv("AROMEMO_STORE_BUILD") == "1"
// Play 비공개 테스트용 AAB(build_release.ps1 -ClosedTest): 업로드 키로 서명하지만 광고는 Google 테스트 ID만 쓴다.
// 대행 테스터 기기에서 실제 광고가 반복 호출되면 AdMob 무효 트래픽이 될 수 있기 때문이다(12-20).
val closedTestBuild = storeBuild && System.getenv("AROMEMO_CLOSED_TEST") == "1"
val arm64TestApk = System.getenv("AROMEMO_STORE_BUILD") == "0" &&
    providers.gradleProperty("target-platform").orNull == "android-arm64"
val localProperties = Properties().apply {
    val file = rootProject.file("local.properties")
    if (file.exists()) {
        InputStreamReader(FileInputStream(file), Charsets.UTF_8).use { load(it) }
    }
}
val testAdMobAppId = "ca-app-pub-3940256099942544~3347511713"
val admobAppIdPattern = Regex("^ca-app-pub-\\d{16}~\\d{10}$")
val admobAppId = if (storeBuild && !closedTestBuild) {
    val configured = localProperties.getProperty("admob.appId")?.trim().orEmpty()
    require(configured.isNotEmpty()) {
        "Missing admob.appId in android/local.properties for store build."
    }
    require(admobAppIdPattern.matches(configured)) {
        "Invalid admob.appId format in android/local.properties."
    }
    val testPublisherPrefix = testAdMobAppId.substringBefore("~") + "~"
    require(configured != testAdMobAppId && !configured.startsWith(testPublisherPrefix)) {
        "Test AdMob App ID is not allowed for store build."
    }
    configured
} else {
    testAdMobAppId
}

val keystoreProperties = Properties().apply {
    val file = rootProject.file("key.properties")
    if (storeBuild && file.exists()) {
        FileInputStream(file).use { load(it) }
        System.getenv("AROMEMO_UPLOAD_PASSWORD")?.let {
            setProperty("storePassword", it)
            setProperty("keyPassword", it)
        }
    }
}
val hasUploadKey = listOf("storeFile", "storePassword", "keyAlias", "keyPassword")
    .all { !keystoreProperties.getProperty(it).isNullOrBlank() }
if (storeBuild) {
    require(hasUploadKey) { "Incomplete upload key configuration." }
    require(file(keystoreProperties.getProperty("storeFile")).isFile) { "Missing upload keystore." }
    require(!keystoreProperties.getProperty("keyAlias").equals("androiddebugkey", true))
}

fun escapeAndroidResValue(raw: String): String {
    val escaped = raw
        .replace("\\", "\\\\")
        .replace("&", "&amp;")
        .replace("<", "&lt;")
        .replace(">", "&gt;")
        .replace("\"", "\\\"")
        .replace("'", "\\'")
    return if (escaped.startsWith("@") || escaped.startsWith("?")) "\\$escaped" else escaped
}
val naverClientSecret = escapeAndroidResValue(
    localProperties.getProperty("naver.clientSecret")?.trim().orEmpty(),
)

android {
    namespace = "com.aromemo.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "30.0.16248370"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        resValues = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.aromemo.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        // 카카오 네이티브 앱 키(공개 값). lib/core/auth/provider_keys.dart와 같은 값을 씁니다.
        manifestPlaceholders["kakaoNativeAppKey"] = "738a0dbccf19985a2752fd9868964992"
        // Google AdMob 앱 ID. 테스트 빌드는 항상 Google 테스트 앱 ID, 스토어 빌드만 local.properties에서 주입합니다.
        manifestPlaceholders["admobAppId"] = admobAppId
        // 네이버 로그인 설정. Client ID(공개 값)는 lib/core/auth/provider_keys.dart와 같고,
        // Client Secret은 저장소 밖 android/local.properties(naver.clientSecret)에서만 읽습니다.
        resValue("string", "naver_client_id", "Y7SdyT0Bv06LOIp3qCAq")
        resValue("string", "naver_client_secret", naverClientSecret)
        resValue("string", "naver_client_name", "Aromemo")

        if (arm64TestApk) {
            ndk {
                abiFilters.clear()
                abiFilters.add("arm64-v8a")
            }
        }
    }

    // 테스트 APK 전송 용량을 줄인다. 설치 시 Android가 라이브러리를 풀어 둔다.
    if (arm64TestApk) {
        packaging {
            jniLibs {
                useLegacyPackaging = true
            }
        }
    }

    signingConfigs {
        if (hasUploadKey) {
            create("release") {
                storeFile = file(keystoreProperties.getProperty("storeFile"))
                storePassword = keystoreProperties.getProperty("storePassword")
                keyAlias = keystoreProperties.getProperty("keyAlias")
                keyPassword = keystoreProperties.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            signingConfig = signingConfigs.getByName(if (storeBuild) "release" else "debug")
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}
