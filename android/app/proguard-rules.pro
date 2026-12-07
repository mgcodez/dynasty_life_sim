# App-specific R8 rules. Libraries ship their own consumer rules; only what R8
# cannot see is listed here.

# WorkManager (pulled in by Google Mobile Ads) creates its Room database by
# reflection. With an old work-runtime, R8 stripped WorkDatabase_Impl and the
# release build crashed at startup ("Failed to create an instance of
# androidx.work.impl.WorkDatabase"). We depend on a newer work-runtime in
# build.gradle.kts; this rule is a safety net.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
