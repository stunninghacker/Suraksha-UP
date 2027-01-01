# Suraksha UP release R8 rules.
# Run #4 failed in minifyReleaseWithR8: optional classes referenced by
# MediaPipe / ML Kit are not bundled (proto generated classes, non-Latin
# text recognizers), and R8 treats missing referenced classes as errors.
# These paths are never executed in this app (Latin OCR + LLM inference
# only), so dontwarn is correct; keep rules protect reflection/JNI entry
# points of the plugins we do use.

# --- MediaPipe / flutter_gemma (on-device LLM) ---
-dontwarn com.google.mediapipe.**
-keep class com.google.mediapipe.** { *; }
-keepclassmembers class com.google.mediapipe.tasks.genai.llminference.LlmInference { *; }
-dontwarn com.google.protobuf.**
-keep class com.google.protobuf.** { *; }

# --- ML Kit text recognition (Latin only; other scripts optional) ---
-dontwarn com.google.mlkit.**
-keep class com.google.mlkit.** { *; }
-dontwarn com.google.android.gms.internal.mlkit_vision_text.**
-dontwarn com.google.android.gms.internal.mlkit_vision_common.**
-keep class com.google.android.gms.internal.mlkit_vision_text.** { *; }

# --- mobile_scanner / CameraX / ML Kit barcode ---
-dontwarn com.google.android.gms.internal.mlkit_vision_barcode.**
-keep class com.google.android.gms.internal.mlkit_vision_barcode.** { *; }
-keep class com.google.android.libraries.barhopper.** { *; }
-dontwarn com.google.android.libraries.barhopper.**
-keep class com.google.photos.** { *; }
-dontwarn androidx.camera.**
-keep class androidx.camera.** { *; }

# --- receive_sharing_intent / image_picker / shared_preferences ---
-keep class com.kasem.receive_sharing_intent.** { *; }
-dontwarn com.kasem.receive_sharing_intent.**
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.plugins.**

# --- Flutter engine / embedding (reflection + JNI) ---
-keep class io.flutter.** { *; }
-dontwarn io.flutter.**
-keep class com.surakshaup.** { *; }

# --- Vosk offline speech & JNA ---
-keep class org.vosk.** { *; }
-dontwarn org.vosk.**
-keep class com.sun.jna.** { *; }
-dontwarn com.sun.jna.**

# --- Generic optional-dependency noise from AndroidX / GMS ---
-dontwarn com.google.android.gms.**
-dontwarn com.google.firebase.**
-dontwarn org.tensorflow.**
-keep class org.tensorflow.** { *; }
-dontwarn java.lang.invoke.**
-dontwarn sun.misc.**
-dontwarn javax.annotation.**

# OkHttp (via large_file_handler) probes optional JVM TLS providers.
# Android uses its platform TLS provider. Run #5 reported these absent classes.
-dontwarn org.bouncycastle.jsse.BCSSLParameters
-dontwarn org.bouncycastle.jsse.BCSSLSocket
-dontwarn org.bouncycastle.jsse.provider.BouncyCastleJsseProvider
-dontwarn org.conscrypt.Conscrypt
-dontwarn org.conscrypt.Conscrypt$Version
-dontwarn org.conscrypt.ConscryptHostnameVerifier
-dontwarn org.openjsse.javax.net.ssl.SSLParameters
-dontwarn org.openjsse.javax.net.ssl.SSLSocket
-dontwarn org.openjsse.net.ssl.OpenJSSE

-keepclassmembers class * extends java.lang.Enum {
    <fields>;
    public static **[] values();
    public static ** valueOf(java.lang.String);
}
