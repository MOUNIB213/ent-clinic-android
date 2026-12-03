# Keep the launcher activity: AndroidManifest.xml references
# com.ent.clinic.MainActivity by name, so R8 must not rename it.
# (v1.0.0/v1.0.1 crashed on every launch with ClassNotFoundException
# because the class was compiled as com.ent.clinic.ent_clinic.MainActivity
# and then obfuscated away.)
-keep class com.ent.clinic.MainActivity { *; }
