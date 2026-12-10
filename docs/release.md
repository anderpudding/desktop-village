# 출시하는 법

DesktopVillage를 다른 사람이 내려받을 수 있게 내보내는 순서다. 처음이면 1부터, 두 번째부터는 2부터 따라 한다. 맨 아래에 점검표가 있다.

흐름은 이렇다: **빌드·서명 → DMG → Apple 공증 → 업데이트 목록(appcast) → GitHub Releases.**

- 명령은 한 블록씩 복사해 붙여 넣고, 결과를 확인한 다음 넘어간다.
- **터미널 창 하나에서 끝까지** 한다. 2-1에서 정한 값을 뒤의 명령이 계속 쓴다. 창을 닫았으면 2-1부터 다시 한다.
- `<…>`로 된 곳만 자기 것으로 바꾼다.

---

## 1. 처음 한 번만

### 1-1. Developer ID 인증서 만들기

App Store 밖에서 나눠 주려면 **Developer ID Application** 인증서가 필요하다. 이미 있는 "Apple Development"나 "Apple Distribution"으로는 안 된다.

1. Xcode를 열고 메뉴에서 **Xcode → Settings…** (⌘,)
2. **Accounts** → 내 계정 → 팀(P786RFNH6J) 선택 → **Manage Certificates…**
3. 왼쪽 아래 **+** → **Developer ID Application**

이 메뉴가 흐리게 보이면 계정이 팀의 Account Holder가 아닌 것이다.

만들어졌는지 확인한다. 숫자가 1이면 된다. (2 이상이면 이름이 겹쳐 서명할 때 "ambiguous" 오류가 난다. 키체인 접근에서 안 쓰는 것을 지운다.)

```sh
security find-identity -v -p codesigning | grep -c "Developer ID Application"
```

### 1-2. 공증용 비밀번호 저장

1. <https://account.apple.com> → 로그인 및 보안 → **앱 암호**에서 하나 만든다.
2. 아래 명령을 실행하고, 물어보면 그 앱 암호를 붙여 넣는다. (Apple 계정 비밀번호가 아니다.)

```sh
xcrun notarytool store-credentials "DesktopVillage" --apple-id "<Apple 계정 이메일>" --team-id P786RFNH6J
```

암호는 키체인에 저장되고, 앞으로는 `DesktopVillage`라는 이름으로 불러 쓴다.

### 1-3. 업데이트 서명 키 만들기

앱은 이 키로 서명된 업데이트만 설치한다. 비밀 키는 이 Mac의 키체인에 들어간다.

```sh
cd "<이 저장소 폴더>"
swift package resolve
.build/artifacts/sparkle/Sparkle/bin/generate_keys
```

**꼭 백업한다.** 잃어버리면 이미 설치한 사람들에게 업데이트를 보내기가 아주 어려워진다. 파일로 꺼내 암호 관리 앱에 보관한 뒤 파일은 지운다.

```sh
.build/artifacts/sparkle/Sparkle/bin/generate_keys -x ~/Desktop/sparkle-private-key.txt
```

이 파일은 저장소에 넣지 않고, 누구에게도 보내지 않는다.

### 1-4. GitHub 로그인 확인

```sh
gh auth status
```

로그인되어 있지 않으면 `gh auth login`을 한다.

---

## 2. 출시할 때마다

### 2-0. 시작하기 전에

출시할 내용이 커밋되어 있고 GitHub에 올라가 있어야 한다. 첫 명령은 **아무것도 나오지 않아야** 하고, 두 번째는 통과해야 한다.

```sh
cd "<이 저장소 폴더>"
git status --short
swift test
git push
```

### 2-1. 이번 버전 정하기

위의 두 줄만 고친다.

- `DV_VERSION`: 사람들이 보는 버전. 예: `0.1.0` → `0.1.1`
- `DV_BUILD`: 앱이 새 버전인지 판단하는 숫자. **출시할 때마다 반드시 1씩 올린다.** 그대로 두면 아무도 업데이트를 받지 못한다.

지난번 값은 이렇게 본다. (첫 출시라면 아무것도 나오지 않는다. `0.1.0`과 `1`로 시작한다.)

```sh
curl -sL https://github.com/anderpudding/desktop-village/releases/latest/download/appcast.xml | grep -E "sparkle:(version|shortVersionString)>"
```

```sh
export DV_VERSION="0.1.0"
export DV_BUILD="1"
```

```sh
export DV_SIGN_IDENTITY="Developer ID Application"
export DV_FEED_URL="https://github.com/anderpudding/desktop-village/releases/latest/download/appcast.xml"
export DV_SPARKLE_KEY="$(.build/artifacts/sparkle/Sparkle/bin/generate_keys -p)"
export OUT="build/release/$DV_VERSION"
export DMG="$OUT/DesktopVillage-$DV_VERSION.dmg"
echo "$DV_VERSION ($DV_BUILD) 키: $DV_SPARKLE_KEY"
```

키체인이 허용할지 물으면 허용한다. 마지막 줄에 `=`로 끝나는 44글자 키가 보여야 한다.

### 2-2. 빌드하고 서명하기

```sh
scripts/bundle.sh
```

마지막 줄을 본다. `release`, `x86_64 arm64`, `updates from https://github.com/…`가 모두 있어야 하고 `WARNING`이 없어야 한다.

Developer ID로 서명하면 자동으로 출시용이 된다: Intel과 Apple Silicon 모두에서 돌고, 개발용 스위치(`DV_DATA_DIR`, `DV_DEMO` 등)가 빠진다.

> **주의:** 출시용은 개발용 스위치를 무시하므로, 실행하면 진짜 휴지통과 진짜 저장 파일을 쓴다. 테스트 폴더를 지정해도 소용없다.

서명을 확인한다. `Developer ID Application`, `Timestamp=`, `flags=0x10000(runtime)`이 모두 보여야 한다.

```sh
codesign --verify --deep --strict --verbose=2 build/DesktopVillage.app
codesign -d --verbose=2 build/DesktopVillage.app 2>&1 | grep -E "Authority=Developer ID|Timestamp|flags"
```

### 2-3. DMG 만들기

```sh
rm -rf "$OUT" build/dmg
mkdir -p "$OUT" build/dmg
ditto build/DesktopVillage.app build/dmg/DesktopVillage.app
ln -s /Applications build/dmg/Applications
hdiutil create -volname "DesktopVillage" -srcfolder build/dmg -format UDZO -ov "$DMG"
codesign --sign "$DV_SIGN_IDENTITY" --timestamp "$DMG"
rm -rf build/dmg
```

`hdiutil`이 곧 없어질 명령이라는 경고(deprecated)는 넘어가도 된다.

### 2-4. Apple 공증받기

Apple이 악성 코드가 없는지 검사한다. 보통 몇 분 걸린다.

```sh
xcrun notarytool submit "$DMG" --keychain-profile "DesktopVillage" --wait
```

`status: Accepted`가 나오면 공증 결과를 DMG에 붙이고 확인한다.

```sh
xcrun stapler staple "$DMG"
xcrun stapler validate "$DMG"
spctl -a -vv -t open --context context:primary-signature "$DMG"
```

마지막 명령에 `accepted`와 `source=Notarized Developer ID`가 나와야 한다.

`status: Invalid`가 나오면 이유를 본다. `<id>`는 위 결과에 있다. 고친 뒤 2-2부터 다시 한다.

```sh
xcrun notarytool log "<id>" --keychain-profile "DesktopVillage"
```

### 2-5. 직접 설치해 보기

올리기 전에 DMG를 열어 앱을 응용 프로그램 폴더로 끌어 놓고 실행해 본다. 개발용 앱이 떠 있으면 먼저 종료한다. 아래 3을 보면서 사용자와 똑같이 확인한다.

### 2-6. 달라진 점과 업데이트 목록 만들기

달라진 점을 적는다. 이 글이 앱의 업데이트 창과 GitHub에 함께 보인다.

```sh
echo "- 여기에 달라진 점" > "$OUT/DesktopVillage-$DV_VERSION.md"
open -e "$OUT/DesktopVillage-$DV_VERSION.md"
```

고치고 저장했으면 목록(`appcast.xml`)을 만든다.

```sh
.build/artifacts/sparkle/Sparkle/bin/generate_appcast --embed-release-notes --download-url-prefix "https://github.com/anderpudding/desktop-village/releases/download/v$DV_VERSION/" "$OUT"
grep -E "sparkle:version|shortVersionString|edSignature|enclosure" "$OUT/appcast.xml"
```

`edSignature`가 있고, 버전 두 개와 주소가 맞아야 한다. **공증 결과를 붙인 다음에** 만들어야 한다. DMG가 바뀌면 서명이 맞지 않게 되므로 다시 만든다.

### 2-7. GitHub에 올리기

먼저 초안으로 올린다. 초안은 나만 볼 수 있다.

```sh
gh release create "v$DV_VERSION" "$DMG" "$OUT/appcast.xml" --draft --target "$(git rev-parse HEAD)" --title "DesktopVillage $DV_VERSION" --notes-file "$OUT/DesktopVillage-$DV_VERSION.md"
gh release view "v$DV_VERSION" --web
```

파일이 **두 개**(DMG, `appcast.xml`) 있는지 본다. `appcast.xml`은 매번 올려야 한다. 빠지면 모든 사용자의 업데이트 확인이 실패한다.

이상 없으면 공개한다. **이 순간부터 기존 사용자에게 업데이트가 나간다.** "pre-release"로 표시하면 업데이트가 나가지 않으니 표시하지 않는다.

```sh
gh release edit "v$DV_VERSION" --draft=false --latest
```

### 2-8. 공개한 뒤 확인

방금 낸 버전이 나와야 한다.

```sh
curl -sL "$DV_FEED_URL" | grep -E "sparkle:(version|shortVersionString)>"
```

이전 버전이 깔려 있으면 메뉴 막대의 집 아이콘 → **업데이트 확인…** 으로 실제로 업데이트되는지 본다. 첫 출시 때는 바로 `0.1.1`을 한 번 더 내서 이 과정을 시험해 두면 좋다. 업데이트가 안 되는 버전이 퍼지면 사람들이 직접 다시 받아야 하기 때문이다.

마지막으로 개발용 앱을 다시 만들어 둔다.

```sh
env -u DV_FEED_URL -u DV_SPARKLE_KEY -u DV_VERSION -u DV_BUILD DV_SIGN_IDENTITY="Apple Development" scripts/bundle.sh
```

### 문제가 있는 버전을 냈다면

초안으로 되돌리면 새로 받는 사람이 없어지고, 업데이트 목록도 바로 앞 버전으로 돌아간다.

```sh
gh release edit "v<문제 버전>" --draft
```

이미 받은 사람은 앞 버전으로 돌아가지 않는다. 고친 다음 `DV_VERSION`과 `DV_BUILD`를 더 올려 새로 낸다.

---

## 3. 사용자에게 보이는 것

1. DMG를 열고 앱을 **응용 프로그램** 폴더로 끌어 놓는다. DMG 안이나 다운로드 폴더에서 바로 실행하면 macOS가 앱을 임시 위치에서 돌려서 권한과 업데이트가 제대로 되지 않는다.
2. 처음 열면 macOS가 인터넷에서 받은 앱을 열지 묻는다 → **열기**.
3. 안내 창이 뜬다. 휴지통을 보려면 **전체 디스크 접근 권한**이 필요하다고 설명하고, **시스템 설정 열기** 버튼이 있다.
4. 시스템 설정 → 개인정보 보호 및 보안 → 전체 디스크 접근 권한 목록에서 **DesktopVillage**를 켠다. Touch ID나 Mac 암호를 묻는다. 목록에 없으면 **+** 로 앱을 고른다.
5. macOS가 "종료하고 다시 열기"를 권하면 그렇게 한다. 안내 창이 "잘됐어요!"로 바뀌면 끝이다.

권한을 켜지 않아도 마을은 보인다. 다만 자라지 않고, 메뉴에 "권한을 켜면 마을이 자라요"가 나온다.

이름 때문에 겁을 먹는 사람이 많으니 소개 글에 이 문장을 넣으면 좋다:

> macOS에는 휴지통만 허용하는 방법이 없어서 '전체 디스크 접근 권한'이 필요해요. 마을은 휴지통만 보고, 파일을 열어 내용을 보지 않고, 업데이트를 확인하고 받을 때 말고는 인터넷을 쓰지 않아요.

앱을 지울 사람에게는: 배경화면을 마을로 맞췄다면, 지우기 전에 **설정 → 원래 배경화면으로 되돌리기**를 먼저 누르라고 알려 준다.

---

## 4. 서명과 권한

macOS는 사용자가 켠 권한을 **"이 서명을 가진 이 앱"** 앞으로 적어 둔다. 업데이트한 앱의 서명이 같은 쪽 것이면 권한이 이어지고, 아니면 사용자가 다시 켜야 한다.

| 서명 | 쓰는 곳 | 다시 빌드하거나 업데이트하면 |
|---|---|---|
| 없음 (ad-hoc, `-`) | 쓰지 않는다 | 빌드할 때마다 권한이 사라진다 |
| Apple Development | 내 Mac에서 개발 | 같은 인증서면 이어진다. 새로 만들면 다시 켜야 할 수 있다 |
| Developer ID | 출시 | 같은 팀이면 이어진다. 인증서를 갱신해도 괜찮다 |

그래서 **출시한 뒤에는 두 가지를 바꾸지 않는다:** 번들 ID `dev.desktopvillage.app`, 팀 `P786RFNH6J`. 바꾸면 모든 사용자가 권한을 다시 켜야 한다.

Developer ID로 빌드한 다음 아래를 실행해 `identifier "dev.desktopvillage.app"`과 `subject.OU] = P786RFNH6J`가 나오는지 본다.

```sh
codesign -d -r- build/DesktopVillage.app
```

**내 Mac에서** 개발용(Apple Development)을 쓰다가 출시용으로 바꾸면 서명이 달라지므로 권한을 한 번 다시 켜야 한다. 켜져 있다고 나오는데 동작하지 않으면 목록에서 DesktopVillage를 **−** 로 지우고 다시 추가한다.

---

## 5. 새 지역 추가하기

마을이 8단계에 닿은 사람은 원정대가 새 지역을 기다린다. 새 지역이 든 업데이트를 설치하면 다음 실행 때 그곳에 새 마을이 생긴다. 저장되어 되돌릴 수 없으므로 **아트가 다 준비되기 전에는 `shipped`에 넣지 않는다.**

1. **이름 정하기.** `snowpeak`(설산), `desert`(사막), `seaside`(바닷가)는 이미 있다. 이 밖의 지역이면 `Sources/VillageCore/Game.swift`의 `RegionID`와 `Sources/VillageCore/L10n.swift`의 `RegionID` 이름에 추가한다.
2. **아트 넣기.** [art-format.md](art-format.md)대로 그려 `Resources/Art/<지역>/`에 넣는다.
3. **아트 연결하기.** 지금은 지역을 구분하는 코드가 없어서 어느 지역이든 초원과 똑같이 보인다. 두 번째 지역을 처음 낼 때 한 번 해야 하는 일:
   - 마을의 `region`에 따라 다른 `ArtProvider`를 쓰게 한다. 지금은 `AppDelegate`가 만든 하나를 모든 화면이 쓴다 (`DesktopWindowController`, `VillageScene`).
   - 하늘과 땅도 지역마다 다르게 하려면 `SkyNode.swift`를 고친다.
   - `scripts/bundle.sh`가 `Resources/Art`를 앱의 `Contents/Resources`로 복사하게 한다. 서명하는 줄보다 앞이어야 한다.
4. **눈으로 확인하기.** `Sources/VillageCore/DemoVillage.swift`의 `region: .meadow`를 잠시 새 지역으로 바꾸고, `DV_DEMO_SNAPSHOT=<폴더>/`로 그림을 뽑아 본다. 본 다음 되돌린다.
5. **목록에 넣기.** `Sources/VillageCore/Game.swift`의 `RegionCatalog.shipped` **맨 뒤에** 추가한다.

   ```swift
   public static let shipped: [RegionID] = [.meadow, .snowpeak]
   ```

6. **테스트 고치기.** `swift test`를 돌리면 `GameTests`의 원정대 테스트(`expeditionWaitsWithoutRegion`, `expeditionFoundsWhenRegionShips`)가 실패한다. "새 지역이 없다"를 전제로 하기 때문이니, 새 상황에 맞게 고친다.
7. 2를 따라 출시한다.

한번 낸 지역은 `RegionID`에서 지우거나 이름을 바꾸지 않는다. 그 지역에 마을이 있는 사람의 저장 파일을 읽을 수 없게 된다.

---

## 6. 알아 둘 점

- **첫 공개 전에 남은 일:** 최종 픽셀 아트, 앱 아이콘 (지금은 기본 아이콘으로 보인다).
- **Intel Mac:** 빌드는 되지만 실제 Intel Mac에서 돌려 본 적은 없다.
- **macOS 14 이상**에서 돌게 빌드하지만, 개발은 더 새로운 macOS에서 했다.
- **업데이트 알림:** 하루에 한 번쯤 스스로 확인한다. 사용자가 다른 앱을 쓰는 중이면 업데이트 창이 그 뒤에 뜰 수 있다.

---

## 점검표

출시할 때마다 위에서 아래로 확인한다.

**빌드**
- [ ] `git status --short`에 아무것도 없고, `swift test`가 통과하고, push했다
- [ ] `DV_VERSION`을 정했고, **`DV_BUILD`를 지난번보다 올렸다**
- [ ] `bundle.sh` 마지막 줄에 `release`, `x86_64 arm64`, `updates from …`가 있고 `WARNING`이 없다
- [ ] 서명에 `Developer ID Application`, `Timestamp=`, `runtime`이 있다

**공증**
- [ ] `status: Accepted`
- [ ] `stapler validate`가 통과하고 `spctl`에 `Notarized Developer ID`가 나온다
- [ ] DMG에서 설치해 실행해 봤다 (안내 창, 권한, 마을, 파일 하나 버려 보기)

**업데이트 목록**
- [ ] `staple`한 **뒤에** `generate_appcast`를 돌렸다
- [ ] `appcast.xml`에 `edSignature`가 있고 버전과 주소가 맞다

**공개**
- [ ] 초안에 DMG와 `appcast.xml`이 **둘 다** 있다
- [ ] 공개했고, pre-release가 아니다
- [ ] `curl`로 본 목록에 새 버전이 나온다
- [ ] 이전 버전에서 **업데이트 확인…** 으로 실제로 업데이트됐다
- [ ] 업데이트한 뒤에도 휴지통 권한이 켜져 있다
- [ ] 개발용 앱을 다시 만들어 두었다

**처음 한 번**
- [ ] Sparkle 비밀 키를 백업했다
