# Flutter embedding, Play Core deferred components (optional), & JNI entry points
-dontwarn com.google.android.play.core.splitcompat.**
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-keepclasseswithmembers class io.flutter.embedding.engine.** { *; }
-keep class androidx.annotation.Keep
-keep @androidx.annotation.Keep class * { *; }

# Keep Android App Widget provider and home_widget bridge intact
-keep class com.example.pg_finderr.DailyQuoteWidgetProvider { *; }
-keep class es.antonborri.home_widget.** { *; }

# Keep flutter_local_notifications & Gson reflective serialization rules
-keepattributes Signature, *Annotation*
-keep class com.dexterous.** { *; }
-keep class * extends com.google.gson.TypeAdapter
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer
-keepclassmembers,allowobfuscation class * {
  @com.google.gson.annotations.SerializedName <fields>;
}
-keep,allowobfuscation,allowshrinking class com.google.gson.reflect.TypeToken
-keep,allowobfuscation,allowshrinking class * extends com.google.gson.reflect.TypeToken

# MapLibre / OkHttp / XML / SLF4J optional platform references
-dontwarn org.maplibre.**
-dontwarn okhttp3.**
-dontwarn okio.**
-dontwarn javax.annotation.**
-dontwarn org.conscrypt.**
-dontwarn org.bouncycastle.**
-dontwarn org.openjsse.**
-dontwarn org.xmlpull.v1.**
-dontwarn org.kxml2.io.**
-dontwarn org.slf4j.**
-dontwarn sun.misc.**
