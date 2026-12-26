# Kotlinx Serialization
-keepattributes *Annotation*, InnerClasses
-dontnote kotlinx.serialization.AnnotationsKt
-keepclassmembers class kotlinx.serialization.json.** {
    *** Companion;
}
-keepclasseswithmembers class kotlinx.serialization.json.** {
    kotlinx.serialization.KSerializer serializer(...);
}
-keep,includedescriptorclasses class top.myon.myon_mobile.model.**$$serializer { *; }
-keepclassmembers class top.myon.myon_mobile.model.** {
    *** Companion;
}
-keepclasseswithmembers class top.myon.myon_mobile.model.** {
    kotlinx.serialization.KSerializer serializer(...);
}
