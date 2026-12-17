# ohtsnotebook

교사를 위한 학생 수첩 앱 (Flutter, Android / iPhone / iPad)

## 1. 빌드하기

1. GitHub에서 새 저장소를 만듭니다. 반드시 **Private**으로 만드세요. 앱 서명 키가 들어 있습니다.
2. 압축을 풀고, 안에 있는 파일과 폴더를 모두 저장소에 올립니다 (Add file → Upload files에 끌어다 놓기).
3. 저장소에 `.github/workflows/build.yml`이 보이는지 확인합니다.
   Mac에서는 `.github` 폴더가 숨겨져 있습니다. Finder에서 `Cmd + Shift + .`을 누르면 보입니다.
4. 올리면 **Actions** 탭에서 빌드가 저절로 시작됩니다. 직접 돌리려면 Actions → 앱 빌드 → Run workflow.
5. 끝나면 그 빌드 화면 아래 **Artifacts**에서 받습니다. 7일 동안 보관됩니다.

| 결과물 | 설치 |
|---|---|
| `ohtsnotebook-android` | 압축을 풀어 나온 APK를 휴대폰에서 열어 설치 |
| `ohtsnotebook-ios-unsigned` | 서명이 없어 바로 설치되지 않음. Sideloadly, AltStore 등으로 본인 Apple 계정 서명을 해서 설치 |

Android와 iOS는 따로 빌드되므로 한쪽이 실패해도 다른 쪽은 받을 수 있습니다.

**무료 사용량:** Private 저장소는 매달 무료 한도가 있고, iOS 빌드가 한도를 훨씬 빨리 씁니다.
고칠 때마다 올리기보다 모아서 올리는 편이 좋습니다.

## 2. Firebase 연결 (선택)

연결하지 않아도 앱은 동작하고, 자료는 휴대폰에만 저장됩니다.

1. https://console.firebase.google.com 에서 프로젝트를 만듭니다.
2. **Authentication** → 로그인 방법 → **이메일/비밀번호**를 켭니다.
3. **Firestore Database**를 만듭니다. 위치는 `asia-northeast3 (서울)`, **프로덕션 모드**로 시작합니다.
   위치는 나중에 바꿀 수 없습니다.
4. Firestore의 **규칙** 탭에 `firestore.rules` 파일 내용을 붙여 넣고 게시합니다.
   본인 자료를 본인만 볼 수 있게 하는 설정이므로 꼭 해야 합니다.
5. 프로젝트 설정에서 앱 두 개를 추가하고 설정 파일을 받습니다.
   - Android, 패키지 이름 `com.oht.oht` → `google-services.json`
   - Apple, 번들 ID `com.oht.oht` → `GoogleService-Info.plist`
6. GitHub 저장소 → Settings → Secrets and variables → Actions → **New repository secret**으로
   두 개를 만들고, 파일을 메모장으로 열어 내용 전체를 붙여 넣습니다.
   - `GOOGLE_SERVICES_JSON`
   - `GOOGLE_SERVICE_INFO_PLIST`
7. Actions에서 다시 빌드해 설치하고, 앱의 설정 탭에서 계정을 만듭니다.
8. 내 계정을 만든 뒤에는 Firebase 콘솔의 Authentication 설정에서 새 가입을 막아 두는 것이 좋습니다.

## 3. 학생 개인정보

- 로그인하기 전에는 앱이 자료를 휴대폰 밖으로 보내지 않습니다. Android의 구글 자동 백업도 껐습니다.
  iPhone은 iCloud 백업을 쓰면 앱 자료도 함께 백업됩니다.
- 로그인하면 **글로 쓴 모든 내용**(이름, 전화번호, 상담 내용 포함)이 Firebase에 저장됩니다.
  실제 학생 자료로 쓰기 전에 학교의 개인정보 보호 담당자에게 외부 클라우드에 저장해도 되는지 확인하세요.
- 사진은 서버에 올리지 않습니다. 동기화로는 다른 기기에 옮겨지지 않습니다.
- Firebase를 연결하지 않은 상태에서 앱을 지우면 자료도 사라집니다.
- 앱 자체의 잠금 기능은 없으므로 휴대폰 잠금을 꼭 설정하세요.

## 4. 바꾸지 말 것

- 조직 `com.oht`, 프로젝트 이름 `oht` (앱 아이디 `com.oht.oht`)
- `native/android/oht.jks` (서명 키). 바뀌면 기존 앱을 지워야 새 버전을 설치할 수 있고, 그때 자료가 사라집니다.

## 5. 고칠 때 볼 곳

| 바꾸고 싶은 것 | 파일 |
|---|---|
| 색, 글자, 모서리 | `lib/theme.dart` |
| 활동·상담 분류 이름 | `lib/models.dart`의 `RecordType` |
| 알림 시간 선택지 | `lib/models.dart`의 `remindChoices` |
| iOS·Android 권한 | `ci/prepare_native.py` 맨 위 |
| ProGuard 규칙 | `native/android/proguard-rules.pro` |
| Flutter 버전 | `.github/workflows/build.yml` |

`android`, `ios` 폴더는 저장소에 없습니다. 빌드할 때마다 새로 만들고 `ci/prepare_native.py`가
권한 문구, 아이콘, 서명을 넣습니다. 바꿀 곳을 찾지 못하면 잘못된 앱을 만드는 대신 빌드를 멈춥니다.
