# Release shrinking rules (Flutter adds this file to the release build).

# Google Navigation SDK and its bundled Maps SDK look up their own internal
# classes by reflection. R8 renamed and repackaged them, so the lookup failed
# with "IllegalAccessException: ...navigation.internal... is not accessible"
# and the map never became ready (blank map in every map screen).
-keep class com.google.android.libraries.navigation.** { *; }
-keep interface com.google.android.libraries.navigation.** { *; }
-keep class com.google.android.libraries.geo.** { *; }
-keep class com.google.android.gms.maps.** { *; }
-keep interface com.google.android.gms.maps.** { *; }
-keep class com.google.maps.flutter.navigation.** { *; }
-dontwarn com.google.android.libraries.navigation.**
