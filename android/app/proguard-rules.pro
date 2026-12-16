# Flutter & Android Embedding
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.embedding.** { *; }
-dontwarn io.flutter.embedding.**

# VYOM Android Services
-keep class com.connect.vyom.** { *; }

# WebRTC (flutter_webrtc)
-keep class org.webrtc.** { *; }
-dontwarn org.webrtc.**
-keep class com.cloudwebrtc.webrtc.** { *; }

# Firebase & Google Play Services
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.errorprone.annotations.**

# Flutter Secure Storage / Tink
-keepclassmembers class * {
    @androidx.annotation.Keep <methods>;
}
-dontwarn com.google.crypto.tink.**
