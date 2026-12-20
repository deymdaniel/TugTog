# Flutter wrapper & embedding
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }
-dontwarn io.flutter.embedding.**

# Preserve line numbers and source file names for readable Sentry stack traces
-keepattributes LineNumberTable,SourceFile
-renamesourcefileattribute SourceFile

# Sentry
-keep class io.sentry.** { *; }
-dontwarn io.sentry.**

# RevenueCat
-keep class com.revenuecat.** { *; }
-dontwarn com.revenuecat.**

# MobileScanner / MLKit / CameraX
-keep class dev.steenbakker.mobile_scanner.** { *; }
-keep class com.google.mlkit.** { *; }
-keep class androidx.camera.** { *; }
-dontwarn com.google.mlkit.**
-dontwarn androidx.camera.**

# UCrop / image_cropper
-keep class com.yalantis.ucrop.** { *; }
-keep class vn.hunghd.flutter.plugins.imagecropper.** { *; }
-dontwarn com.yalantis.ucrop.**

# AppLinks
-keep class com.llfbandit.app_links.** { *; }

# VideoCompress
-keep class com.example.video_compress.** { *; }

# Kotlin metadata & serialization
-keep class kotlin.Metadata { *; }
-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod
-keepclassmembers class kotlinx.serialization.json.** { *; }
-dontwarn kotlinx.serialization.**
