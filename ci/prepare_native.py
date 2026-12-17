#!/usr/bin/env python3
"""`flutter create`가 만든 android/ios 폴더에 이 앱의 설정을 입힌다.

GitHub Actions가 빌드할 때마다 실행한다. 손댈 곳을 찾지 못하면 조용히 넘어가지 않고
오류를 내며 멈춘다. (권한이 빠진 채로 빌드되면 앱이 시작하자마자 종료되기 때문)

사용법: python3 ci/prepare_native.py android | ios
"""
import json
import os
import plistlib
import shutil
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
NATIVE = ROOT / "native"
APP_NAME = "ohtsnotebook"
APP_ID = "com.oht.oht"

# ── iOS 권한 문구 ─────────────────────────────────────────────
# 기능을 추가해서 새 권한이 필요하면 여기에 한 줄 추가한다.
IOS_PERMISSIONS = {
    "NSCameraUsageDescription": "학생 사진과 활동 사진을 찍기 위해 카메라를 사용합니다.",
    "NSPhotoLibraryUsageDescription": "사진첩에서 학생 사진과 활동 사진을 고르기 위해 접근합니다.",
}

# ── Android 권한 ─────────────────────────────────────────────
# 카메라와 전화는 휴대폰의 카메라 앱·전화 앱을 여는 방식이라 권한이 필요 없다.
# (CAMERA를 적어 두면 오히려 권한을 허용해야만 카메라가 열린다)
ANDROID_PERMISSIONS = """
    <!-- 서버 동기화 -->
    <uses-permission android:name="android.permission.INTERNET"/>
    <!-- 일정 알림 -->
    <uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.VIBRATE"/>
    <!-- 휴대폰을 껐다 켜도 예약 알림을 유지 -->
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <!-- 정한 시각에 정확히 알림 -->
    <uses-permission android:name="android.permission.USE_EXACT_ALARM"/>
    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"
        android:maxSdkVersion="32"/>
"""

ANDROID_RECEIVERS = """
        <receiver android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>
        <receiver android:exported="false"
            android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
"""


def edit(path, *changes):
    """(찾을 글, 바꿀 글)을 차례로 적용한다. 정확히 한 번 나와야 한다."""
    text = path.read_text(encoding="utf-8")
    for old, new in changes:
        if text.count(old) != 1:
            sys.exit(f"오류: {path} 에서 바꿀 곳을 찾지 못했습니다:\n{old}")
        text = text.replace(old, new)
    path.write_text(text, encoding="utf-8")


def android():
    app = ROOT / "android/app"
    main = app / "src/main"

    edit(
        main / "AndroidManifest.xml",
        ("\n    <application", ANDROID_PERMISSIONS + "    <application"),
        ('android:label="oht"', f'android:label="{APP_NAME}"\n        android:allowBackup="false"'),
        ("\n    </application>", ANDROID_RECEIVERS + "    </application>"),
    )
    ET.parse(main / "AndroidManifest.xml")  # 문법 확인

    edit(
        app / "build.gradle.kts",
        ("compileSdk = flutter.compileSdkVersion", "compileSdk = 37"),
        (
            "    compileOptions {\n",
            "    compileOptions {\n        isCoreLibraryDesugaringEnabled = true\n",
        ),
        (
            "    defaultConfig {\n",
            "    signingConfigs {\n"
            '        create("oht") {\n'
            '            storeFile = file("oht.jks")\n'
            '            storePassword = "ohtsnotebook"\n'
            '            keyAlias = "oht"\n'
            '            keyPassword = "ohtsnotebook"\n'
            "        }\n"
            "    }\n\n"
            "    defaultConfig {\n",
        ),
        (
            'signingConfig = signingConfigs.getByName("debug")',
            'signingConfig = signingConfigs.getByName("oht")',
        ),
        (
            'flutter {\n    source = "../.."\n}',
            'flutter {\n    source = "../.."\n}\n\n'
            "dependencies {\n"
            '    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n'
            "}",
        ),
    )
    if f'applicationId = "{APP_ID}"' not in (app / "build.gradle.kts").read_text():
        sys.exit(f"오류: 앱 아이디가 {APP_ID} 가 아닙니다.")

    # GitHub 빌드 서버의 메모리에 맞춘다.
    edit(
        ROOT / "android/gradle.properties",
        ("-Xmx8G", "-Xmx4G"),
        ("-XX:MaxMetaspaceSize=4G", "-XX:MaxMetaspaceSize=1G"),
    )

    shutil.copy(NATIVE / "android/proguard-rules.pro", app / "proguard-rules.pro")
    shutil.copy(NATIVE / "android/oht.jks", app / "oht.jks")
    shutil.copytree(NATIVE / "android/res", main / "res", dirs_exist_ok=True)
    # 흰 화면만 쓰는 앱이므로 시작할 때 검은 화면이 번쩍이지 않게 한다.
    shutil.rmtree(main / "res/values-night")


def ios():
    runner = ROOT / "ios/Runner"
    path = runner / "Info.plist"
    info = plistlib.loads(path.read_bytes())
    info.update(IOS_PERMISSIONS)
    info.update(
        {
            "CFBundleDisplayName": APP_NAME,
            "CFBundleDevelopmentRegion": "ko",
            "CFBundleLocalizations": ["ko"],
            "UIUserInterfaceStyle": "Light",
            "ITSAppUsesNonExemptEncryption": False,
        }
    )
    path.write_bytes(plistlib.dumps(info, sort_keys=False))

    edit(
        runner / "AppDelegate.swift",
        ("import UIKit\n", "import UIKit\nimport UserNotifications\n"),
        (
            "    return super.application(application, didFinishLaunchingWithOptions",
            "    UNUserNotificationCenter.current().delegate = self\n"
            "    return super.application(application, didFinishLaunchingWithOptions",
        ),
    )
    project = (ROOT / "ios/Runner.xcodeproj/project.pbxproj").read_text()
    if f"PRODUCT_BUNDLE_IDENTIFIER = {APP_ID};" not in project:
        sys.exit(f"오류: 앱 아이디가 {APP_ID} 가 아닙니다.")

    icons = runner / "Assets.xcassets/AppIcon.appiconset"
    shutil.rmtree(icons)
    shutil.copytree(NATIVE / "ios/AppIcon.appiconset", icons)


def firebase():
    """GitHub Secrets에 붙여 넣은 Firebase 설정 파일을 앱에 넘길 값으로 바꾼다."""
    values = {}
    services = os.environ.get("GOOGLE_SERVICES_JSON", "").strip()
    if services:
        try:
            data = json.loads(services)
            client = next(
                c
                for c in data["client"]
                if c["client_info"]["android_client_info"]["package_name"] == APP_ID
            )
            project = data["project_info"]
            values.update(
                FB_PROJECT_ID=project["project_id"],
                FB_SENDER_ID=project["project_number"],
                FB_BUCKET=project.get("storage_bucket", ""),
                FB_ANDROID_API_KEY=client["api_key"][0]["current_key"],
                FB_ANDROID_APP_ID=client["client_info"]["mobilesdk_app_id"],
            )
        except (ValueError, KeyError, IndexError, TypeError, StopIteration):
            sys.exit(
                "오류: GOOGLE_SERVICES_JSON 을 읽지 못했습니다. google-services.json 내용 "
                f"전체를 붙여 넣었는지, 패키지 이름이 {APP_ID} 인지 확인하세요."
            )
    service_info = os.environ.get("GOOGLE_SERVICE_INFO_PLIST", "").strip()
    if service_info:
        try:
            data = plistlib.loads(service_info.encode())
            if data["BUNDLE_ID"] != APP_ID:
                raise ValueError
            values.update(
                FB_PROJECT_ID=data["PROJECT_ID"],
                FB_SENDER_ID=data["GCM_SENDER_ID"],
                FB_BUCKET=data.get("STORAGE_BUCKET", ""),
                FB_IOS_API_KEY=data["API_KEY"],
                FB_IOS_APP_ID=data["GOOGLE_APP_ID"],
                FB_IOS_BUNDLE_ID=data["BUNDLE_ID"],
            )
        except Exception:
            sys.exit(
                "오류: GOOGLE_SERVICE_INFO_PLIST 를 읽지 못했습니다. GoogleService-Info.plist "
                f"내용 전체를 붙여 넣었는지, 번들 ID가 {APP_ID} 인지 확인하세요."
            )
    (ROOT / "build_defines.json").write_text(json.dumps(values))
    print("Firebase:", "연결함" if values else "설정 없음 (휴대폰에만 저장)")


if __name__ == "__main__":
    targets = {"android": android, "ios": ios}
    if len(sys.argv) != 2 or sys.argv[1] not in targets:
        sys.exit(__doc__)
    targets[sys.argv[1]]()
    firebase()
    print(sys.argv[1], "설정 완료")
