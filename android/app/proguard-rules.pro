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

# 4. Obfuscation hardening: flatten package hierarchy & strip debug logs
-repackageclasses 'o'
-allowaccessmodification
-assumenosideeffects class android.util.Log {
    public static boolean isLoggable(java.lang.String, int);
    public static int v(...);
    public static int d(...);
    public static int i(...);
}
