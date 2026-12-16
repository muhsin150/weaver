# Preserve JNI & Pigeon plugin entry points in Android release builds
-keepattributes Signature,InnerClasses,EnclosingMethod,RuntimeVisibleAnnotations

# Kotlin stdlib types referenced via Dart JNI (`jni` & `shared_preferences_android` 2.5.x)
-keep class kotlin.Unit { *; }
-keep class kotlin.Result { *; }
-keep class kotlin.Result$* { *; }
-keep class kotlin.coroutines.** { *; }
-keep interface kotlin.coroutines.** { *; }
-keep class kotlin.enums.EnumEntries { *; }
-keep class kotlin.jvm.internal.DefaultConstructorMarker { *; }

# shared_preferences_android (JNI + DataStore)
-keep class io.flutter.plugins.sharedpreferences.** { *; }
-keep interface io.flutter.plugins.sharedpreferences.** { *; }
-keep class androidx.datastore.** { *; }

# dart_lang jni / jni_flutter bridge
-keep class com.github.dart_lang.jni.** { *; }
-keep class com.github.dart_lang.jni_flutter.** { *; }

# google_sign_in & firebase Flutter plugins
-keep class io.flutter.plugins.googlesignin.** { *; }
-keep interface io.flutter.plugins.googlesignin.** { *; }
-keep class io.flutter.plugins.firebase.** { *; }
