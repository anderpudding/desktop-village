# 출시하는 법

Tucktown을 다른 사람이 내려받을 수 있게 내보내는 순서다. 처음이면 1부터, 두 번째부터는 2부터 따라 한다. 맨 아래에 점검표가 있다.

**첫 공개라면** 먼저 [첫 공개 전에](#첫-공개-전에)의 목록을 끝낸다.

흐름은 이렇다: **빌드·서명 → DMG → Apple 공증 → 업데이트 목록(appcast) → GitHub Releases.**

- 명령은 한 블록씩 복사해 붙여 넣고, 결과를 확인한 다음 넘어간다.
- **터미널 창 하나에서 끝까지** 한다. 2-1에서 정한 값을 뒤의 명령이 계속 쓴다. 창을 닫았으면 2-1부터 다시 한다.
- `<…>`로 된 곳만 자기 것으로 바꾼다.

---

## 1. 처음 한 번만

### 1-0. 필요한 것

- **Xcode** (App Store에서 받는다. 한 번 열어 추가 구성 요소까지 설치한다. 명령줄 도구만으로는 공증할 수 없다)
- **GitHub CLI** (`gh`): `brew install gh`
- Apple Developer Program에 가입한 Apple 계정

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

암호는 키체인에 저장되고, 앞으로는 `DesktopVillage`라는 이름으로 불러 쓴다. (앱의 예전 이름이다. 이미 저장한 것을 계속 쓰려고 그대로 둔다.)

### 1-3. 업데이트 서명 키 만들기

앱은 이 키로 서명된 업데이트만 설치한다. 비밀 키는 이 Mac의 키체인에 들어간다.

```sh
cd "<이 저장소 폴더>"
swift package resolve
.build/artifacts/sparkle/Sparkle/bin/generate_keys
```

**꼭 백업한다.** 잃어버리면 이미 설치한 사람들에게 업데이트를 보내기가 아주 어려워진다. 파일로 잠깐 꺼내 내용을 암호 관리 앱에 붙여 넣는다. 데스크탑이나 문서 폴더는 iCloud로 올라갈 수 있으니 임시 폴더를 쓴다.

```sh
KEY_DIR="$(mktemp -d)"
.build/artifacts/sparkle/Sparkle/bin/generate_keys -x "$KEY_DIR/sparkle-private-key.txt"
open -e "$KEY_DIR/sparkle-private-key.txt"
```

암호 관리 앱에 저장했으면 **바로 지운다.**

```sh
rm -rf "${KEY_DIR:?}"
```

이 키는 저장소에 넣지 않고, 누구에게도 보내지 않는다.

새 Mac에서 되살릴 때는 암호 관리 앱에서 키를 복사한 다음 아래를 한 번에 실행한다.

```sh
KEY_DIR="$(mktemp -d)"
pbpaste > "$KEY_DIR/sparkle-private-key.txt"
.build/artifacts/sparkle/Sparkle/bin/generate_keys -f "$KEY_DIR/sparkle-private-key.txt"
rm -rf "${KEY_DIR:?}"
pbcopy < /dev/null
```

### 1-4. GitHub 로그인 확인

```sh
gh auth status
```

로그인되어 있지 않으면 `gh auth login`을 한다.

---

## 2. 출시할 때마다

### 2-0. 시작하기 전에

**`main`에서 출시한다.** 출시할 내용이 `main`에 합쳐져 있어야 한다. `git status`에는 **아무것도 나오지 않아야** 하고, 테스트는 통과해야 한다.

```sh
cd "<이 저장소 폴더>"
git switch main
git pull
git status --short
swift test
swift test -Xswiftc -DDV_RELEASE --scratch-path .build/release-flavour
git push
```

두 번째 `swift test`는 개발용 스위치를 뺀 출시용 설정으로 같은 테스트를 돌린다. 개발용 기능만 시험하는 테스트는 빠지므로 개수가 조금 적다.

### 2-1. 이번 버전 정하기

아래에서 `DV_VERSION`과 `DV_BUILD`, 두 줄만 고친다.

- `DV_VERSION`: 사람들이 보는 버전. 예: `0.1.0` → `0.1.1`
- `DV_BUILD`: 앱이 새 버전인지 판단하는 숫자. **출시할 때마다 반드시 1씩 올린다.** 그대로 두면 아무도 업데이트를 받지 못한다.

지난번 값은 이렇게 본다. (첫 출시라면 아무것도 나오지 않는다. `0.1.0`과 `1`로 시작한다.)

```sh
curl -sL https://github.com/anderpudding/desktop-village/releases/latest/download/appcast.xml | grep -E "sparkle:(version|shortVersionString)>"
```

```sh
cd "<이 저장소 폴더>"
```

```sh
export DV_VERSION="0.1.0"
export DV_BUILD="1"
```

```sh
export DV_SIGN_IDENTITY="Developer ID Application"
export DV_FEED_URL="https://github.com/anderpudding/desktop-village/releases/latest/download/appcast.xml"
export DV_SPARKLE_KEY="$(.build/artifacts/sparkle/Sparkle/bin/generate_keys -p)"
export REPO="$(git rev-parse --show-toplevel)"
export OUT="$REPO/build/release/$DV_VERSION"
export DMG="$OUT/Tucktown-$DV_VERSION.dmg"
echo "$DV_VERSION ($DV_BUILD) 폴더: $REPO 키: $DV_SPARKLE_KEY"
```

키체인이 허용할지 물으면 허용한다. 마지막 줄에 이 저장소의 폴더와, `=`로 끝나는 44글자 키가 보여야 한다.

### 2-2. 빌드하고 서명하기

떠 있는 개발용 앱을 **먼저 종료한다** (메뉴 막대의 집 아이콘 → 종료). 빌드가 그 앱을 갈아 치우고, 두 개를 켜면 나중에 켠 쪽이 스스로 꺼지기 때문이다.

```sh
scripts/bundle.sh
```

마지막 줄을 본다. `release`, `x86_64 arm64`, `updates from https://github.com/…`가 모두 있어야 하고 `WARNING`이 없어야 한다.

Developer ID로 서명하면 자동으로 출시용이 된다: Intel과 Apple Silicon 모두에서 돌고, 개발용 스위치(`DV_DATA_DIR`, `DV_DEMO` 등)가 빠진다.

> **주의:** 출시용은 개발용 스위치를 무시하므로, 실행하면 진짜 휴지통과 진짜 저장 파일을 쓴다. 테스트 폴더를 지정해도 소용없다.

서명을 확인한다. `Developer ID Application`, `Timestamp=`, `flags=0x10000(runtime)`이 모두 보여야 한다.

```sh
codesign --verify --deep --strict --verbose=2 build/Tucktown.app
codesign -d --verbose=2 build/Tucktown.app 2>&1 | grep -E "Authority=Developer ID|Timestamp|flags"
```

### 2-3. DMG 만들기

```sh
cd "${REPO:?start again at 2-1}" && rm -rf "$REPO/build/release/${DV_VERSION:?start again at 2-1}" "$REPO/build/dmg" &&
mkdir -p "$OUT" build/dmg &&
ditto build/Tucktown.app build/dmg/Tucktown.app &&
ln -s /Applications build/dmg/Applications &&
hdiutil create -volname "Tucktown" -srcfolder build/dmg -format UDZO -ov "$DMG" &&
codesign --sign "$DV_SIGN_IDENTITY" --timestamp "$DMG" &&
rm -rf "$REPO/build/dmg"
```

`start again at 2-1`이 나오면 2-1의 값이 없는 것이다. 아무것도 지우지 않고 멈춘다.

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

올리기 전에 DMG를 열어 앱을 응용 프로그램 폴더로 끌어 놓고 실행해 본다. 아래 3을 보면서 확인한다. 이 DMG는 인터넷에서 받은 것이 아니라서 macOS가 여는 것을 막지 않는다. 사용자와 똑같은 확인은 공개한 뒤 2-8에서 한다.

### 2-6. 달라진 점과 업데이트 목록 만들기

달라진 점을 적는다. 이 글이 앱의 업데이트 창과 GitHub에 함께 보인다.

```sh
echo "- 여기에 달라진 점" > "$OUT/Tucktown-$DV_VERSION.md"
open -e "$OUT/Tucktown-$DV_VERSION.md"
```

고치고 저장했으면 목록(`appcast.xml`)을 만든다.

```sh
.build/artifacts/sparkle/Sparkle/bin/generate_appcast --embed-release-notes --download-url-prefix "https://github.com/anderpudding/desktop-village/releases/download/v$DV_VERSION/" "$OUT"
grep -E "sparkle:version|shortVersionString|edSignature|enclosure|bundleIdentifier" "$OUT/appcast.xml"
.build/artifacts/sparkle/Sparkle/bin/sign_update --verify "$OUT/appcast.xml" && echo "목록 서명 정상"
```

`edSignature`와 `dev.desktopvillage.app`이 있고, 버전 두 개와 주소가 맞고, 마지막 줄에 `목록 서명 정상`이 나와야 한다. 앱은 서명이 맞지 않거나 번들 ID가 없는 목록을 거절한다.

**만든 뒤에는 `appcast.xml`을 손으로 고치지 않는다.** 한 글자만 바뀌어도 서명이 깨진다. 달라진 점을 고쳤다면 위 명령을 다시 실행한다.

**공증 결과를 붙인 다음에** 만들어야 한다. DMG가 바뀌면 서명이 맞지 않게 되므로 다시 만든다.

### 2-7. GitHub에 올리기

먼저 초안으로 올린다. 초안은 나만 볼 수 있다.

```sh
gh release create "v$DV_VERSION" "$DMG" "$OUT/appcast.xml" --draft --target "$(git rev-parse HEAD)" --title "Tucktown $DV_VERSION" --notes-file "$OUT/Tucktown-$DV_VERSION.md"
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

**공개된 DMG를 사용자처럼 받아 본다.** Safari로 <https://github.com/anderpudding/desktop-village/releases/latest>에서 DMG를 내려받는다. 만들어 둔 DMG가 아니라 이것을 써야 macOS의 검사를 사용자와 똑같이 거친다.

```sh
xattr -p com.apple.quarantine ~/Downloads/"Tucktown-$DV_VERSION.dmg"
spctl -a -vv -t open --context context:primary-signature ~/Downloads/"Tucktown-$DV_VERSION.dmg"
```

첫 명령에 무엇이든 나와야 하고 (`No such xattr`이면 인터넷에서 받은 것으로 표시되지 않은 것이다), 두 번째에는 `accepted`가 나와야 한다. 그런 다음 열어서 아래 3의 순서대로 설치해 본다.

이전 버전이 깔려 있으면 메뉴 막대의 집 아이콘 → **업데이트 확인…** 으로 실제로 업데이트되는지 본다. 첫 출시 때는 바로 `0.1.1`을 한 번 더 내서 이 과정을 시험해 두면 좋다. 업데이트가 안 되는 버전이 퍼지면 사람들이 직접 다시 받아야 하기 때문이다.

마지막으로 개발용 앱을 다시 만들어 둔다.

```sh
env -u DV_FEED_URL -u DV_SPARKLE_KEY -u DV_VERSION -u DV_BUILD DV_SIGN_IDENTITY="Apple Development" scripts/bundle.sh
```

소개 웹사이트를 공개해 두었다면 내려받기 주소도 새 DMG로 저절로 바뀐다. GitHub의 Actions에서 **Website**가 끝난 뒤, 사이트의 내려받기 버튼이 새 버전을 받는지 본다. 실패했으면 거기서 **Run workflow**로 다시 돌린다.

### 문제가 있는 버전을 냈다면

바로 앞 버전을 다시 "최신"으로 표시한다. 업데이트 목록과 내려받기 주소가 그 버전으로 돌아간다.

```sh
gh release edit "v<바로 앞 버전>" --latest
```

소개 웹사이트의 내려받기 버튼은 저절로 돌아가지 않는다. 사이트를 공개했다면 바로 이어서 다시 만든다. 끝나면 버튼이 앞 버전을 받는지 본다.

```sh
gh workflow run site.yml --ref main
```

공개한 릴리스의 파일은 바꿔 올리지 않는다. 릴리스 변경 방지(immutable releases)를 켜면 바꿀 수도 없고, 릴리스를 지워도 같은 태그 이름을 다시 쓸 수 없다.

이미 받은 사람은 앞 버전으로 돌아가지 않는다. 고친 다음 `DV_VERSION`과 `DV_BUILD`를 더 올려 새로 낸다.

---

## 3. 사용자에게 보이는 것

1. DMG를 열고 앱을 **응용 프로그램** 폴더로 끌어 놓는다. DMG 안이나 다운로드 폴더에서 바로 실행하면 앱이 먼저 옮겨 달라고 부탁한다. macOS가 앱을 임시 위치에서 돌리면 권한과 업데이트가 제대로 되지 않기 때문이다.
2. 처음 열면 macOS가 인터넷에서 받은 앱을 열지 묻는다 → **열기**.
3. 안내 창이 뜬다. 휴지통을 보려면 **전체 디스크 접근 권한**이 필요하다고 설명하고, **시스템 설정 열기** 버튼이 있다.
4. 시스템 설정 → 개인정보 보호 및 보안 → 전체 디스크 접근 권한 목록에서 **Tucktown**을 켠다. Touch ID나 Mac 암호를 묻는다. 목록에 없으면 **+** 로 앱을 고른다.
5. macOS가 "종료하고 다시 열기"를 권하면 그렇게 한다. 안내 창에 "이제 마을이 휴지통을 볼 수 있어요!"가 나오면 끝이다.

권한을 켜지 않아도 마을은 보인다. 다만 자라지 않고, 메뉴에 "권한 켜고 마을 키우기…"가 나온다.

이름 때문에 겁을 먹는 사람이 많으니 소개 글에 이 문장을 넣으면 좋다:

> macOS에는 휴지통만 허용하는 방법이 없어서 '전체 디스크 접근 권한'이 필요해요. 마을은 휴지통만 보고, 파일을 열어 내용을 보지 않고, 업데이트를 확인하고 받을 때 말고는 인터넷을 쓰지 않아요.

앱을 지울 사람에게는: 배경화면을 마을로 맞췄다면, 지우기 전에 **설정 → 원래 배경화면으로 되돌리기**를 먼저 누르고, **로그인할 때 자동으로 시작**을 켰다면 끄라고 알려 준다.

---

## 4. 서명과 권한

macOS는 사용자가 켠 권한을 **"이 서명을 가진 이 앱"** 앞으로 적어 둔다. 업데이트한 앱의 서명이 같은 쪽 것이면 권한이 이어지고, 아니면 사용자가 다시 켜야 한다.

| 서명 | 쓰는 곳 | 다시 빌드하거나 업데이트하면 |
|---|---|---|
| 없음 (ad-hoc, `-`) | 쓰지 않는다 | 빌드할 때마다 권한이 사라진다 |
| Apple Development | 내 Mac에서 개발 | 같은 인증서면 이어진다. 새로 만들면 다시 켜야 할 수 있다 |
| Developer ID | 출시 | 같은 팀이면 이어진다. 인증서를 갱신해도 괜찮다 |

그래서 **출시한 뒤에는 두 가지를 바꾸지 않는다:** 번들 ID `dev.desktopvillage.app`, 팀 `P786RFNH6J`. 바꾸면 모든 사용자가 권한을 다시 켜야 한다.

앱은 0.1.0까지 DesktopVillage였고 그 뒤로 Tucktown이다. 이름을 바꿀 때도 다음은 **예전 이름 그대로 두었다.** 앞으로도 바꾸지 않는다.

| 그대로 둔 것 | 바꾸면 |
|---|---|
| 번들 ID `dev.desktopvillage.app` | 권한이 사라지고 업데이트되지 않는다 |
| 저장 폴더 `~/Library/Application Support/DesktopVillage` | 마을을 찾지 못한다 |
| 저장소 주소 `desktop-village` (업데이트 주소에 들어 있다) | 업데이트를 확인하지 못할 수 있다 |

0.1.0에서 업데이트한 사람의 앱 파일 이름은 `DesktopVillage.app`으로 남는다. Sparkle이 앱을 원래 자리에서 갈아 치우기 때문이고, 동작에는 문제가 없다.

Developer ID로 빌드한 다음 아래를 실행해 `identifier "dev.desktopvillage.app"`과 `subject.OU] = P786RFNH6J`가 나오는지 본다.

```sh
codesign -d -r- build/Tucktown.app
```

**내 Mac에서** 개발용(Apple Development)을 쓰다가 출시용으로 바꾸면 서명이 달라지므로 권한을 한 번 다시 켜야 한다. 켜져 있다고 나오는데 동작하지 않으면 목록에서 Tucktown을 **−** 로 지우고 다시 추가한다.

---

## 5. 새 지역 추가하기

마을이 8단계에 닿은 사람은 원정대가 새 지역을 기다린다. 새 지역이 든 업데이트를 설치하면 다음 실행 때 그곳에 새 마을이 생긴다. 저장되어 되돌릴 수 없으므로 **아트가 다 준비되기 전에는 `shipped`에 넣지 않는다.**

1. **이름 정하기.** `snowpeak`(설산), `desert`(사막), `seaside`(바닷가)는 이미 있다. 이 밖의 지역이면 `Sources/VillageCore/Game.swift`의 `RegionID`와 `Sources/VillageCore/L10n.swift`의 `RegionID` 이름에 추가한다.
2. **아트 넣기.** [art-format.md](art-format.md)대로 그려 `Resources/Art/<지역>/`에 넣는다.
3. **아트 연결하기.** 지금은 지역을 구분하는 코드가 없어서 어느 지역이든 초원과 똑같이 보인다. 두 번째 지역을 처음 낼 때 한 번 해야 하는 일:
   - 마을의 `region`에 따라 다른 `ArtProvider`를 쓰게 한다. 지금은 `AppDelegate`가 만든 하나를 모든 화면이 쓴다 (`DesktopWindowController`, `VillageScene`).
   - 하늘과 땅도 지역마다 다르게 하려면 `SkyNode.swift`를 고친다.
   - `Resources/Art`는 이미 `VillageResources` 타깃의 리소스 번들에 포함되며, `scripts/bundle.sh`가 앱의 `Contents/Resources`로 복사한 뒤 서명한다. 새 지역 PNG도 같은 경로에 넣으면 함께 묶인다.
4. **눈으로 확인하기.** `Sources/VillageCore/DemoVillage.swift`의 `region: .meadow`를 잠시 새 지역으로 바꾸고, `DV_DEMO_SNAPSHOT=<폴더>/`로 그림을 뽑아 본다. 본 다음 되돌린다.
5. **목록에 넣기.** `Sources/VillageCore/Game.swift`의 `RegionCatalog.shipped` **맨 뒤에** 추가한다.

   ```swift
   public static let shipped: [RegionID] = [.meadow, .snowpeak]
   ```

6. **저장 형식 번호 올리기.** 지역이나 분야(`Category`)를 추가할 때는 `Sources/VillageCore/Persistence.swift`의 `SaveStore.currentSchemaVersion`을 1 올린다. 앞 버전의 앱은 새 지역을 모르므로, 번호를 보고 저장 파일을 덮어쓰지 않고 따로 치워 둔다. 예전 저장 파일은 새 앱이 그대로 읽고 새 번호로 저장한다.
7. **테스트 고치기.** `swift test`를 돌리면 `GameTests`의 원정대 테스트(`expeditionWaitsWithoutRegion`, `expeditionFoundsWhenRegionShips`)가 실패한다. "새 지역이 없다"를 전제로 하기 때문이니, 새 상황에 맞게 고친다.
8. 2를 따라 출시한다.

한번 낸 지역은 `RegionID`에서 지우거나 이름을 바꾸지 않는다. 그 지역에 마을이 있는 사람의 저장 파일을 읽을 수 없게 된다.

---

## 6. 알아 둘 점

- **업데이트 알림:** 하루에 한 번쯤 스스로 확인한다. 방금 앱을 켠 때처럼 바로 봐도 될 때가 아니면 창을 띄우지 않고, 메뉴 막대의 집 아이콘 메뉴에 **새 버전 … 받기…** 를 보여 준다.
- **앱은 하나만 돈다.** 이미 떠 있으면 새로 켠 쪽이 조용히 꺼진다. 개발용을 켜 둔 채 출시용을 시험하면 이 때문에 켜지지 않는 것처럼 보인다.

---

## 첫 공개 전에

처음 공개하기 전에 한 번 끝내야 하는 일이다. 기기가 없어서 확인하지 못한 환경은 [README](../README.md)의 "Where has it been tested?"와 [한국어 README](i18n/README.ko.md)의 "어디에서 확인했나요?"에 적고 공개한다. 확인하면 여기에 표시하고 두 README도 고친다.

- [x] **Developer ID 인증서**를 만들었다 (1-1)
- [x] **최종 픽셀 아트**가 들어갔다 ([art-format.md](art-format.md))
- [x] **앱 아이콘**이 있다 (`scripts/art/make_app_icon.py`가 `Resources/AppIcon.icns`를 만든다. 그림을 바꾸면 다시 실행한다)
- [x] **LICENSE**를 정했다 (코드는 MIT, 그림은 허락 없이 쓸 수 없다: [LICENSE](../LICENSE), [LICENSE-ART.md](../LICENSE-ART.md))
- [x] **폴더를 돌아가며 보여 주는 배경화면**과 **단색 배경화면**일 때 macOS가 무엇을 알려 주는지 확인했다. 앱이 "되돌릴 수 있다"고 잘못 판단하면 사용자의 배경화면을 잃는다 (macOS 27: 폴더는 폴더 주소를, 단색·사진 앨범·돌아가는 Apple 배경화면은 시스템의 `DefaultDesktop.heic`을 알려 준다. 앱은 모두 "되돌릴 수 없다"고 보고 먼저 묻는다)
- [ ] **네트워크 드라이브에 있는 배경화면**을 쓸 때, 드라이브가 끊겨도 앱이 멈추지 않는지 실제 드라이브로 확인했다 (파일은 메인 스레드 밖에서 확인하고 3초까지만 기다린다: `FileProbe.swift`. 테스트에서는 흉내만 냈다. README에 적어 두었다)
- [ ] **Intel Mac**에서 돌려 봤다 (빌드만 확인했다. README에 적어 두었다)
- [ ] **macOS 14**에서 돌려 봤다 (개발은 macOS 27에서 했다. README에 적어 두었다)
- [x] 최종 아트로 **30분 동안 CPU**를 쟀다 (보이는 동안 평균 2% 미만이어야 한다. 0.1.1, Apple Silicon, 전원 연결, 화면 세 대, 초당 30장: 30분 내내 하나 이상의 화면에 마을이 보였고 평균 1.3%. 0.1.0, 배터리, 화면 하나, 초당 15장: 약 1.1%)

---

## 점검표

출시할 때마다 위에서 아래로 확인한다.

**빌드**
- [ ] `main`에 있고, `git status --short`에 아무것도 없고, `swift test`가 두 설정에서 모두 통과하고, push했다
- [ ] 두 README([영어](../README.md), [한국어](i18n/README.ko.md))의 새 소식에 이번 버전을 적었다
- [ ] `DV_VERSION`을 정했고, **`DV_BUILD`를 지난번보다 올렸다**
- [ ] 개발용 앱을 종료했다
- [ ] `bundle.sh` 마지막 줄에 `release`, `x86_64 arm64`, `updates from …`가 있고 `WARNING`이 없다
- [ ] 서명에 `Developer ID Application`, `Timestamp=`, `runtime`이 있다

**공증**
- [ ] `status: Accepted`
- [ ] `stapler validate`가 통과하고 `spctl`에 `Notarized Developer ID`가 나온다
- [ ] DMG에서 설치해 실행해 봤다 (안내 창, 권한, 마을, 파일 하나 버려 보기)

**업데이트 목록**
- [ ] `staple`한 **뒤에** `generate_appcast`를 돌렸다
- [ ] `appcast.xml`에 `edSignature`와 번들 ID가 있고 버전과 주소가 맞다
- [ ] `sign_update --verify`가 통과했고, 그 뒤로 `appcast.xml`을 고치지 않았다

**공개**
- [ ] 초안에 DMG와 `appcast.xml`이 **둘 다** 있다
- [ ] 공개했고, pre-release가 아니다
- [ ] `curl`로 본 목록에 새 버전이 나온다
- [ ] Safari로 받은 DMG에서 설치해 실행해 봤다
- [ ] 이전 버전에서 **업데이트 확인…** 으로 실제로 업데이트됐다
- [ ] 업데이트한 뒤에도 휴지통 권한이 켜져 있다
- [ ] 웹사이트의 내려받기 버튼이 새 버전을 받는다 (사이트를 공개했다면)
- [ ] 개발용 앱을 다시 만들어 두었다

**처음 한 번**
- [ ] [첫 공개 전에](#첫-공개-전에) 목록을 끝냈다
- [x] Sparkle 비밀 키를 백업했고, 꺼낸 파일을 지웠다
