# R8 rules for Pak Khata release builds (minify + resource shrinking).
#
# Already covered elsewhere, so not repeated here:
# - Flutter engine and embedding: rules added by the Flutter Gradle plugin.
# - jni / jni_flutter (path_provider_android calls Java through them):
#   their own consumer rules keep com.github.dart_lang.jni(_flutter).**.
#   path_provider_android only reaches framework classes (Context,
#   Environment, File), which R8 never renames.
# - mobile_scanner (ML Kit barcode): its own consumer rules.
# - Drift / sqlite3: the database runs in Dart through FFI on the bundled
#   libsqlite3.so; no Java classes are looked up by name.
# - Dio: pure Dart, nothing on the Java side.

# Flutter's deferred-components code refers to Play Core, which this app
# does not ship (no deferred components). Without this R8 stops on the
# missing classes.
-dontwarn com.google.android.play.core.**

# flutter_secure_storage (androidx.security.crypto -> Tink) refers to
# compile-time-only annotations that are not on the runtime classpath.
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**
-dontwarn com.google.api.client.http.**
-dontwarn org.joda.time.Instant

# Keep stack traces readable in Play Console crash reports (mapping.txt
# is uploaded with the bundle).
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile
