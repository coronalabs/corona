# Solar2D (Corona) R8 rules.
# Applied on top of proguard-android-optimize.txt for release builds.
# Extra app/plugin rules: build.settings -> android.proguardRules = { "..." }

# Readable crash stack traces (mapping.txt is shipped inside the .aab for Play Console).
-keepattributes SourceFile,LineNumberTable,*Annotation*,Signature,InnerClasses,EnclosingMethod
-renamesourcefileattribute SourceFile

# --- Engine -----------------------------------------------------------------
# The native engine (libcorona.so) calls these classes and members by name through JNI,
# and R8 cannot see calls coming from C/C++. Keep them whole.
-keep class com.ansca.** { *; }
-keep class com.coronalabs.** { *; }
# JNLua bridge: called from native and reflects on Java objects passed to Lua.
-keep class com.naef.** { *; }

# --- Plugins ----------------------------------------------------------------
# require("plugin.xyz") loads "plugin.xyz.LuaLoader" with Class.forName.
# (The old rule "**.LuaLoader.**" never matched a class named LuaLoader.)
-keep class **.LuaLoader { *; }
# Plugin glue code by convention lives under plugin.*; it may also be reached from native code.
-keep class plugin.** { *; }
# Lua -> Java functions are invoked from native code through the JNLua interfaces.
-keepclassmembers class * implements com.naef.jnlua.JavaFunction {
    public int invoke(com.naef.jnlua.LuaState);
}
-keepclassmembers class * implements com.naef.jnlua.NamedJavaFunction {
    public java.lang.String getName();
}

# --- Optional / compile-only dependencies -------------------------------------
# Present only on some devices or only when build.settings enables them.
-dontwarn org.apache.http.**
-dontwarn android.net.http.**
-dontwarn androidx.window.**
-dontwarn androidx.core.util.Consumer
