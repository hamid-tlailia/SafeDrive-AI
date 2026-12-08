# SafeDrive AI R8 rules.
# ML Kit finds its components by reflection (manifest component registrars)
# and calls Java from native code. R8 full mode (AGP 9 default) can strip
# constructors or members it cannot see being used. Keep ML Kit intact so
# face detection can never be broken by shrinking.
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_** { *; }
-keep class com.google_mlkit_commons.** { *; }
-keep class com.google_mlkit_face_detection.** { *; }
-keep class * implements com.google.firebase.components.ComponentRegistrar { <init>(); }
-dontwarn com.google.mlkit.**
