# Keep Flutter plugins & Pigeon-generated classes from R8/ProGuard stripping
-keep class io.flutter.plugins.** { *; }
-keep class com.baseflow.geolocator.** { *; }
-keep class dev.steenbakker.mobile_scanner.** { *; }
-keep class kotlin.coroutines.** { *; }
-keepattributes *Annotation*, Signature, InnerClasses, EnclosingMethod
