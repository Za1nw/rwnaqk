# Preserve source file names and line numbers for readable Crashlytics stack traces.
-keepattributes SourceFile,LineNumberTable
-renamesourcefileattribute SourceFile

# Keep MainActivity entry point referenced by AndroidManifest.xml.
-keep class com.rwnaqk.app.MainActivity { *; }
