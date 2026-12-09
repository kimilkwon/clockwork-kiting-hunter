# 안드로이드 빌드와 구글 플레이 출시

## 1. 준비물 (PC)
- Godot 4.7.x + 같은 버전의 Export Templates (편집기 › Editor › Manage Export Templates)
- JDK 17, Android SDK (Android Studio 설치가 가장 쉽습니다: platform-tools, build-tools 35.0.1, platform android-35 이상)
- Godot › Editor Settings › Export › Android 에 `Java SDK Path`, `Android SDK Path` 지정

## 2. 테스트용 APK (폰에 직접 설치)
1. Project › Export › `Android` 프리셋 선택 (`export_presets.cfg`에 들어 있음)
2. `Export Project` → `.apk` 저장 (디버그 키로 자동 서명)
3. 폰으로 옮겨 설치 (출처를 알 수 없는 앱 허용 필요)

명령줄: `godot --headless --path . --export-debug "Android" build/taeyeop-hunter.apk`

## 3. 업로드 키 만들기 (한 번만, 절대 저장소에 올리지 말 것)
```
keytool -genkeypair -v -keystore upload.keystore -alias upload -keyalg RSA -keysize 2048 -validity 10000
```
키 파일과 비밀번호는 안전한 곳에 백업하세요. `.gitignore`가 `*.keystore`, `*.jks`를 막고 있습니다.

## 4. 출시용 AAB
구글 플레이는 AAB만 받습니다. AAB는 Gradle 빌드가 필요합니다.
1. Project › Install Android Build Template… (프로젝트에 `android/build` 생성, 저장소에는 올리지 않음)
2. Export › Android 프리셋에서
   - `Gradle Build › Use Gradle Build` 켜기, `Export Format` = `Export AAB`
   - `Keystore › Release`, `Release User`(= alias), `Release Password` 입력 (이 값은 `.godot/export_credentials.cfg`에 저장되어 저장소에 올라가지 않습니다)
   - `Version › Code`는 올릴 때마다 +1, `Version › Name`은 표시용
   - `Target SDK`는 Play Console이 요구하는 수준 이상인지 확인
3. `Export With Debug` 끄고 `Export Project` → `.aab`

## 5. 패키지명
현재 `com.kimilkwon.clockworkhunter`. **첫 업로드 뒤에는 바꿀 수 없으니** 바꾸려면 그 전에 프리셋의 `Package › Unique Name`을 수정하세요.

## 6. Play Console 순서
1. 앱 만들기 (이름, 기본 언어 한국어, 게임, 무료)
2. 스토어 등록정보: `store/listing.md`의 문구, `icon/icon.png`, `store/feature_graphic_1024x500.png`, `store/screenshots/`
3. 앱 콘텐츠: 개인정보처리방침 URL(`docs/privacy.md`를 공개 주소로 게시), 광고 없음, 콘텐츠 등급 설문, 타겟층, 데이터 보안(수집 없음)
4. 테스트: 내부 테스트로 AAB 업로드 → 본인 폰에서 확인. 새 개인 개발자 계정이면 비공개 테스트(테스터 12명, 14일) 후 프로덕션 신청
5. 프로덕션 출시 → 심사

## 모바일 동작
- 세로 고정, 뒤로 가기: 전투 중 = 일시정지/계속, 결과 화면 = 메뉴로, 하위 화면 = 이전 화면, 메인 메뉴 = 종료
- 앱이 백그라운드로 가면 전투가 일시정지됩니다
- 노치/카메라 구멍을 피해 HUD를 배치합니다
