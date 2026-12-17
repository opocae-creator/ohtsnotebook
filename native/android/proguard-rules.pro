# 릴리스 빌드에서 이름이 바뀌거나 지워지면 앱이 시작하자마자 종료되는 코드들.

# WorkManager / Room (지금은 쓰지 않지만 home_widget 같은 패키지를 추가할 때를 대비)
-keep class androidx.work.** { *; }
-keep class androidx.startup.** { *; }
-keep class * extends androidx.work.ListenableWorker { <init>(...); }
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-dontwarn androidx.work.**

# 예약 알림 (flutter_local_notifications는 Gson으로 예약 내용을 저장한다)
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
