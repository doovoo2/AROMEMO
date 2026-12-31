# ============================================================================
# Flutter & Android R8 / ProGuard Obfuscation & Shrinking Rules
# My Fragrance Diary - Release Build Hardening
# ============================================================================

# 1. Flutter Engine & Embedding
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# 2. AndroidX & SharedPreferences / ImagePicker / UrlLauncher
-keep class androidx.lifecycle.** { *; }
-keep class androidx.webkit.** { *; }
-keepclassmembers class * extends android.content.Context {
    public void *(android.view.View);
}

# 3. Social OAuth SDKs (Google / Naver / Kakao / Apple web callback)
-keep class com.google.android.gms.auth.** { *; }
-keep class com.navercorp.nid.** { *; }
-keep class com.kakao.sdk.** { *; }
-dontwarn com.google.android.gms.auth.**
-dontwarn com.navercorp.nid.**
-dontwarn com.kakao.sdk.**

# 4. WorkManager (the Google Mobile Ads SDK pulled it in until 2026-12-31;
#    kept in case another SDK brings it back)
# androidx.startup creates WorkDatabase_Impl by reflection before the first screen.
# Room 2.2.5 and WorkManager 2.7.0 keep only the class names, so R8 full mode
# removes the no-arg constructors and the app crashes on launch.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class * extends androidx.work.InputMerger { <init>(); }

# 매니페스트에서 시스템이 이름으로 만드는 알림 리시버와 작업입니다.
-keep class com.aromemo.app.DiaryNotificationReceiver { public <init>(); }
-keep class com.aromemo.app.DiaryNotificationJob { public <init>(); }

# 5. Obfuscation hardening: flatten package hierarchy & strip debug logs
-repackageclasses 'o'
-allowaccessmodification
-assumenosideeffects class android.util.Log {
    public static boolean isLoggable(java.lang.String, int);
    public static int v(...);
    public static int d(...);
    public static int i(...);
}
