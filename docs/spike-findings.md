# 플랫폼 검증 스파이크 결과 (Task 2, 스펙 §7)

날짜: 2026-12-09 · 호스트: macOS 27 (Darwin 27.0.0), Apple M2 Pro, Xcode 27 / Swift 6.4.2 · 전원: AC, 저전력 모드 꺼짐

> 여기서 쓴 시험용 앱 `DVSpike`는 저장소에서 지웠다. 코드는 git 기록에 있다: `git show 9ffc6ff:Sources/DVSpike/main.swift`. 아래의 `DVSpike` 명령은 그때의 기록이다.

## 요약

| # | 위험 (스펙 §7) | 결과 |
|---|---|---|
| 1 | 휴지통 감시 (FDA 없음 감지) | **통과**: "NO PERMISSION" 출력, 5초마다 재확인 |
| 1 | 휴지통 감시 (FDA 켠 뒤: 파일 1개 / 폴더 1개 / 20개, 지연) | **통과**: 22개 항목 모두 확장자·크기·생성일과 함께 출력됨. 최대 지연 0.32초 (목표 < 2초, `FileManager.trashItem` 경로). Finder 경로도 **통과** (2026-12-09, 사용자가 Finder에서 직접 버린 파일 1개가 감지됨. 지연은 잴 수 없었음) |
| 1 | 권한을 켠 뒤 재시작 없이 감시 시작 | **부분 확인**: 실행을 나눠서 확인함 (권한 전 NO PERMISSION → 권한 후 permission OK). 같은 프로세스 안의 5초 재확인 경로는 구현되어 있다. 실행 중에 권한을 켜는 실험은 다시 하지 않았다 (사용자가 권한을 다시 껐다 켜야 하므로) |
| 2 | 바탕화면 레벨 창: 아이콘 아래 레이어, 클릭 통과 | **통과 (프로그램으로 확인)**: 창 레이어 −2147483623 < Finder 아이콘 레이어 −2147483603, `ignoresMouseEvents = true` |
| 2 | 화면으로 보는 확인 (아이콘이 위에 보이는지, Space·전체화면·Mission Control·배경화면 클릭으로 데스크탑 보기) | **통과 (2026-12-09, 사용자 확인)**: 아이콘이 위에 보이고 클릭·드래그됨, Space 전환, Mission Control, 배경화면 클릭 모두 정상. 전체화면 앱은 묻지 않음 |
| 2 | 시스템 배경화면 설정 / 원래 배경화면 복원 | **결정됨, 시험은 Task 14로 미룸**: 이 Mac의 배경화면은 `desktopImageURL(for:)`로 기록·복원할 수 없다. 사용자 결정: 동기화는 유지하고, 미리 경고한 뒤 복원은 사용자가 직접 하도록 안내한다. 나중에 실제로 써 보니 **처음에는 한 화면만 바꿔도 모든 화면의 배경화면이 바뀌었다** (§2b) |
| 3 | 성능: SpriteKit 30fps가 §5.2 예산(CPU 평균 < 2%, 메모리 < 150MB) 안에 드는지 | **SpriteKit 실패 (CPU) → 결정: Core Animation**: SpriteKit은 화면 1개 30fps 약 5–6%, 15fps에서도 약 4%. Core Animation은 0.5–1.0%. 메모리는 통과 (약 40–50MB) |

**게이트 판정:** 처음 판정은 BLOCKED였다. 위험 3(CPU)이 SpriteKit에서 예산을 넘었고, 위험 2의 배경화면 복원은 이 Mac의 기본 배경화면에서 손실이 생겼기 때문이다. 사용자가 둘 다 결정했다: 렌더러는 Core Animation, 배경화면은 동기화 유지 + 미리 경고 + 안내에 따른 직접 복원. 이후 휴지통 검사가 FDA를 켠 상태에서 통과했다 (`FileManager.trashItem` 경로와 Finder 경로 모두).

**아직 닫히지 않은 항목:**
- 전체화면 앱이 떠 있을 때 바탕화면 창의 동작: 사용자에게 묻지 않음 (§2)
- 배경화면 시험: Task 14
- 다시 서명해도 FDA가 유지되는지: 미확인, **Task 12 전에 확인 필요**
- 실제 장면 CPU 재측정: Task 11 (§3)

## 빌드와 서명

- (스파이크 때의 기록. 지금 `scripts/bundle.sh`는 인자 없이 VillageApp만 만든다) `scripts/bundle.sh <product>`: `swift build -c release --product <product>` 실행 → `build/<Name>.app/Contents/{MacOS,Resources,Frameworks}` 조립 → `Resources/Info.plist`의 `$(BUNDLE_ID)`, `$(EXECUTABLE)`, `$(APP_NAME)` 치환 → `codesign --force --options runtime --timestamp=none --sign "${DV_SIGN_IDENTITY:--}"` → `codesign --verify --strict`.
  - `DVSpike` → `build/DVSpike.app`, 번들 ID `${DV_BUNDLE_ID:-dev.desktopvillage.app}.spike`
  - `VillageApp` (기본값) → `build/DesktopVillage.app`, 번들 ID `${DV_BUNDLE_ID:-dev.desktopvillage.app}`. Sparkle.framework를 `Contents/Frameworks`에 넣고 안쪽부터 서명한다 (Task 10). ad-hoc 서명(`-`)일 때는 Hardened Runtime을 켜지 않는다. ad-hoc 서명에는 팀이 없어 라이브러리 검증이 Sparkle 로드를 막기 때문이다.
- 서명 ID: 키체인에 **Apple Development** 인증서가 하나 있다 (Developer ID Application 인증서는 없음). 사용: `DV_SIGN_IDENTITY="Apple Development"` (일치하는 ID가 하나뿐이라 부분 이름으로 충분하다). 결과: `flags=0x10000(runtime)`, Hardened Runtime 켜짐, 경고 없이 빌드됨.
- "Apple Development"에 맞는 인증서가 둘 이상이 되면 부분 이름이 모호해진다. 그때는 `DV_SIGN_IDENTITY`에 인증서 SHA-1(`security find-identity -v -p codesigning`의 40자리 해시)을 넣는다.
- `--timestamp=none`은 로컬 개발 빌드 전용이다. Developer ID 서명·공증 빌드는 보안 타임스탬프(`--timestamp`)를 써야 한다 (`bundle.sh`에 주석으로도 남김).
- 다시 빌드하거나 다시 서명한 뒤에도 FDA가 유지되는지는 **아직 확인하지 않았다.** Task 12 전에 확인해야 한다.
- **반드시 LaunchServices로 실행한다:** `open -n --stdout <log> --stderr <log> build/DVSpike.app --args <subcommand>`. TCC는 *책임(responsible) 프로세스*를 기준으로 권한을 판단한다. 셸에서 `build/DVSpike.app/Contents/MacOS/DVSpike`를 직접 실행하면 셸 쪽 앱이 책임 프로세스가 되어, `DVSpike.app`에 FDA가 있어도 NO PERMISSION이 나온다. `open`으로 띄우면 `DVSpike.app` 자신이 책임 프로세스가 된다 (컨트롤러가 확인함).
- FDA가 부여된 뒤에는 `DVSpike.app`을 다시 빌드하거나 다시 서명하지 않았다. 다시 서명해도 권한이 유지되는지는 아직 확인하지 않았다.

## 1. 휴지통 감시 (`DVSpike trash`)

구현: `~/.Trash`를 `contentsOfDirectory`로 나열해 본다. 실패하면 "NO PERMISSION"을 출력하고 5초 뒤 다시 확인한다. 성공하면 `FSEventStreamCreate`를 `kFSEventStreamCreateFlagFileEvents | NoDefer | UseCFTypes` 플래그, 지연 0.3초로 열고 메인 큐에 붙인다. 이벤트가 오면 디렉터리를 다시 나열해 이전 목록과 비교하고, 새 항목마다 확장자, 크기(폴더는 하위 항목 수와 합계), 생성일을 ms 타임스탬프와 함께 출력한다.

### FDA 없음: 통과

```
[06:09:59.494] trash: watching /Users/<user>/.Trash
[06:09:59.515] trash: NO PERMISSION (NSCocoaErrorDomain 257) — rechecking in 5 s
[06:10:04.765] trash: NO PERMISSION (NSCocoaErrorDomain 257) — rechecking in 5 s
[06:10:10.015] trash: NO PERMISSION (NSCocoaErrorDomain 257) — rechecking in 5 s
```

권한이 없을 때는 `NSCocoaErrorDomain 257`(NSFileReadNoPermissionError)로 확실하게 구분된다. 구경 모드로 전환하는 신호로 쓸 수 있다.

### FDA 켬: 통과 (2026-12-09 06:27, 사용자가 `build/DVSpike.app`에 FDA를 부여한 뒤)

방법: `.superpowers/sdd/2026-12-09-desktop-village/spike/trash-test.sh`. 스크립트는 `spike/trash-test/run-<ts>/` 아래에 직접 만든 임시 파일만 다룬다. `open -n … --args trash`로 감시를 띄운 뒤, `swift trash-items.swift`로 `FileManager.trashItem`을 호출한다. 이 헬퍼는 휴지통에 보내기 **직전**에 `TEST trashing` 시각을 찍는다. 그 시각과 감시 쪽 `NEW` 시각을 합친 타임라인으로 지연을 잰다. 다른 파일은 휴지통에 보내지 않았다. 테스트 항목은 휴지통에 그대로 둔다 (비우지 않음).

```
[06:27:44.166] trash: permission OK (21 existing items) — starting FSEvents stream
[06:27:44.168] trash: stream started
[06:27:47.464] TEST trashing single (1 item(s))
[06:27:47.539] trash: 2 event(s) → 1 new, 0 removed
[06:27:47.540]   NEW file   name=dv-single.txt ext=txt bytes=5 created=2026-12-09T13:27:44Z
[06:27:48.091] trash: 1 event(s) → 0 new, 0 removed
[06:27:51.769] TEST trashing folder (1 item(s))
[06:27:51.792] trash: 2 event(s) → 1 new, 0 removed
[06:27:51.794]   NEW folder name=dv-folder ext=- items=3 bytes=600 created=2026-12-09T13:27:44Z
[06:27:56.015] TEST trashing batch20 (20 item(s))
[06:27:56.035] trash: 9 event(s) → 12 new, 0 removed
[06:27:56.035]   NEW file   name=dv-batch-01.log ext=log bytes=7 created=2026-12-09T13:27:44Z
  … dv-batch-02 … 12.log (06:27:56.036–.040)
[06:27:56.335] trash: 13 event(s) → 8 new, 0 removed
[06:27:56.336]   NEW file   name=dv-batch-13.log ext=log bytes=7 created=2026-12-09T13:27:44Z
  … dv-batch-14 … 20.log (06:27:56.336–.339)
[06:27:58.991] trash: 17 event(s) → 0 new, 0 removed
[06:27:59.292] trash: 5 event(s) → 0 new, 0 removed
```

| 경우 | 새 항목 | 지연 (휴지통 보냄 → NEW 출력) | 결과 |
|---|---|---|---|
| 파일 1개 | 1 (`txt`, 5 B, 생성일) | 76 ms | 통과 |
| 폴더 1개 (안에 파일 3개) | 1 (`folder`, items=3, 600 B = 100+200+300) | 25 ms | 통과 |
| 20개 동시 | 20 (`log`, 7 B씩), 콜백 2번 (12 + 8) | 첫 항목 20 ms, 마지막 항목 324 ms | 통과 |

### Finder 경로: 통과 (2026-12-09, 사용자가 직접 확인)

`trash` 감시를 띄운 상태에서 사용자가 Finder로 파일 1개를 직접 휴지통에 버렸고, 감시가 새 항목으로 감지했다. 버린 시각을 기록할 수 없어 지연은 재지 못했다. 아래는 그 전에 `osascript`로 시도했다가 실패한 기록이다.

위의 20/1/1 검사는 모두 `FileManager.trashItem`을 썼다. Finder를 거치는 경로는 따로 시험했다 (06:30–06:33):

```
open -n --stdout ".../spike/finder-test.out" --stderr ".../spike/finder-test.err" build/DVSpike.app --args trash
osascript -e 'tell application "Finder" to delete POSIX file "<repo>/.superpowers/sdd/2026-12-09-desktop-village/spike/trash-test/finder-1796823058/dv-finder.md"'
```

```
[06:30:58.549] trash: permission OK (43 existing items) — starting FSEvents stream
[06:30:58.551] trash: stream started
[06:31:01.547] TEST osascript Finder delete start
[06:33:01.722] TEST osascript returned
29:314: execution error: Finder에 오류 발생: AppleEvent 시간이 초과되었습니다. (-1712)
```

`osascript`는 120초 동안 막혀 있다가 `-1712`(AppleEvent 시간 초과)로 끝났다. 그동안 `UserNotificationCenter`가 떠 있었다. 호스트 앱이 Finder를 제어하도록 허용할지 묻는 **자동화(Apple Events) 동의 창**이 사용자 화면에 떴을 가능성이 높다. 에이전트는 이 창을 승인할 수 없으므로 다시 시도하지 않았다. 파일은 휴지통에 들어가지 않았고, `trash` 로그에도 새 항목이 없다 (예상대로).

### 시험하지 않은 것
- **외장 볼륨 휴지통** (`/Volumes/<X>/.Trashes/<uid>`): 시험하지 않았다. 스파이크는 `~/.Trash`만 감시한다. 외장 디스크에서 버린 파일은 이 감시에 잡히지 않는다.
- **큰 휴지통에서 다시 나열하는 비용:** 이벤트가 올 때마다 `~/.Trash` 전체를 다시 나열해 비교하므로 비용이 항목 수에 비례한다 (O(n)). 검사 당시 휴지통 항목은 21–43개였다. 항목이 수천 개일 때의 지연과 CPU는 측정하지 않았다.

관찰 (Task 5/6 구현에 참고):
- 한 번에 버린 묶음도 **여러 콜백으로 나뉘어** 온다 (20개 → 12 + 8, 약 0.3초 간격 = 스트림 지연 설정값). "콜백 1번 = 사용자 동작 1번"으로 가정하면 안 된다. 묶음 단위가 필요하면 짧은 디바운스가 필요하다.
- 새 항목이 없는 뒤늦은 이벤트(`0 new, 0 removed`)가 1–3초 뒤에 온다 (`.DS_Store` 등 휴지통 메타데이터 갱신으로 추정). 이벤트 수가 아니라 **디렉터리 목록 비교**로 새 항목을 판단해야 한다 (스파이크가 이미 그렇게 함).
- 폴더는 최상위 항목 하나로 들어오며, 안의 파일 수와 크기는 직접 순회해서 얻는다.
- `created`는 원본 파일의 생성일이 그대로 유지된다 (휴지통에 들어간 시각이 아님).

### 권한을 켠 뒤 재시작 없이 시작: 부분 확인

- 실행을 나눠서 관찰했다: 06:09–06:10 실행에서는 `NO PERMISSION (NSCocoaErrorDomain 257)`. 사용자가 FDA를 켠 뒤의 실행(컨트롤러의 실행, 그리고 06:27:44 실행)에서는 `permission OK (21 existing items)`. 두 실행 사이에 앱을 다시 빌드하거나 서명하지 않았다.
- 같은 프로세스 안에서 전환하는 경로(목록 실패 → 5초마다 재확인 → 성공하면 즉시 스트림 시작)는 `TrashWatcher.checkPermission()`에 구현되어 있다. 권한 없음 상태에서 5초 재확인이 계속 도는 것도 확인했다.
- **실행 중에 권한을 켜는 실험은 다시 하지 않았다** (사용자가 권한을 껐다 다시 켜야 하므로). 확인하려면: FDA를 끄고 → `open -n --stdout "$PWD/.superpowers/sdd/2026-12-09-desktop-village/spike/fda-on.out" build/DVSpike.app --args trash` 실행 → FDA를 켠다 → 5초 안에 같은 로그에 `permission OK … stream started`가 나오는지 본다. macOS가 "종료 후 다시 열기"를 묻는지도 기록한다.

## 2. 바탕화면 레벨 창 (`DVSpike window [seconds] [fps] [all|main|<index>] [sk|ca]`)

구현: 화면마다 테두리 없는 `NSWindow`를 만든다. `level = CGWindowLevelForKey(.desktopWindow)`, `ignoresMouseEvents = true`, `collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]`, 불투명이고 그림자는 없다. 내용은 `SKView` (`preferredFramesPerSecond = 30`)이고 노란 사각형이 튕겨 다닌다. `.accessory` 정책이라 Dock 아이콘은 없다. 비교용 `ca` 렌더러는 레이어 기반 `NSView`의 하위 `CALayer`를 앱 타이머로 움직인다.

### 레이어 순서: 통과 (CGWindowListCopyWindowInfo)

```
layer=-2147483603 owner=Finder        win=36   bounds=0,0 2560x1440        ← 바탕화면 아이콘 (kCGDesktopIconWindowLevel)
layer=-2147483603 owner=Finder        win=3327 bounds=-1728,0 1728x1117
layer=-2147483603 owner=Finder        win=3365 bounds=2560,0 2560x1440
layer=-2147483623 owner=DVSpike       win=4258 bounds=2560,0 2560x1440     ← 스파이크 창 (kCGDesktopWindowLevel)
layer=-2147483623 owner=DVSpike       win=4257 bounds=-1728,0 1728x1117
layer=-2147483623 owner=DVSpike       win=4256 bounds=0,0 2560x1440
layer=-2147483624 owner=WindowManager win=3297 bounds=0,0 2560x1440        ← 시스템 배경화면/데스크탑 레이어
layer=-2147483626 owner=Window Server win=891  bounds=0,0 2560x1440
```

화면 3개 모두에서 스파이크 창은 Finder 아이콘 창보다 **아래**, 시스템 배경화면 레이어(`WindowManager`)보다 **위**에 있다. 스파이크 로그: `ignoresMouseEvents=true`, `level=-2147483623`.

### 화면으로 보는 확인: 통과 (2026-12-09, 사용자 확인)

`screencapture`는 이 세션에서 실패했고 ("could not create image from display": 호스트 앱에 화면 기록 권한이 없음) 실제 바탕화면 클릭도 허용되지 않아, 사용자가 직접 보고 확인했다.

| 항목 | 결과 |
|---|---|
| 바탕화면 아이콘이 창 위에 보이고 클릭·드래그됨 | 통과 |
| Space 전환 | 통과 |
| Mission Control | 통과 |
| 배경화면 클릭으로 데스크탑 보기 | 통과 |
| 전체화면 앱 | 묻지 않음 |

확인을 부탁하며 적었던 목록 (답을 받은 것은 위 표뿐이다):

- 초록 배경과 움직이는 노란 사각형 **위에** 바탕화면 아이콘이 보이는가? 아이콘 클릭, 드래그, 이름 바꾸기, 바탕화면 우클릭 메뉴, 드래그 선택이 되는가?
- Space 전환 (Ctrl+←/→): 모든 Space에 창이 있는가? 전환 애니메이션 중에 깜빡이거나 같이 미끄러지는가?
- 전체화면 앱: 그 Space에서는 보이지 않아야 하고, 나오면 그대로 있어야 한다.
- Mission Control: 창 목록에 끼지 않는가? 배경 자리에는 무엇이 보이는가 (스파이크 창인가, 시스템 배경화면인가)?
- "배경화면 클릭으로 데스크탑 보기" (시스템 설정 → 데스크탑 및 Dock): 바탕화면 빈 곳을 클릭했을 때 창이 치워지고 스파이크 창이 보이는가? 클릭이 스파이크 창에 먹히지 않고 이 기능이 동작하는가? (`WindowManager` 레이어가 스파이크 창 아래에 있으므로, 빈 곳 클릭이 Finder 아이콘 창 → WindowManager로 전달되는지가 관건이다.)

## 2b. 시스템 배경화면 (`DVSpike wallpaper set <png> | restore | show`)

구현: `set`은 화면별 `desktopImageURL(for:)`과 `desktopImageOptions(for:)`를 `/tmp/dv-orig.json`에 기록한 뒤 (파일이 이미 있으면 덮어쓰지 않는다) 모든 화면에 PNG를 설정한다. `restore`는 기록을 화면 번호(없으면 이름)로 맞춰 되돌린 뒤 URL이 일치하는지 검사하고, 일치하면 json을 지운다. 테스트 이미지: `.superpowers/sdd/2026-12-09-desktop-village/spike/test-wallpaper.png` (2560×1440).

### 실행하지 않은 이유: 복원이 원래대로 돌아가지 않는다

`wallpaper show` (읽기만 함):

```
screen=2 LG ULTRAGEAR            url=file:///System/Library/CoreServices/DefaultDesktop.heic scaling=- clip=-
screen=1 Built-in Retina Display url=file:///System/Library/CoreServices/DefaultDesktop.heic scaling=- clip=-
screen=3 H27T27                  url=file:///System/Library/CoreServices/DefaultDesktop.heic scaling=- clip=-
```

`DefaultDesktop.heic` → `/System/Library/Wallpapers/.default/DefaultAerial.heic`. 실제 배경화면 설정(`~/Library/Application Support/com.apple.wallpaper/Store/Index.plist`, 읽기만 함)은 `Provider = com.apple.NeptuneOneExtension`, `Files = []`, 옵션은 색상과 `Crop` 배치이며 `Type = individual`이다. 즉 지금 배경화면은 **확장 기능이 제공하는 배경화면**(macOS 27 기본 동적/에어리얼 계열)이고, `desktopImageURL(for:)`은 대체용 정지 이미지 경로만 돌려준다.

따라서 `set` 뒤 `restore`를 하면 기록된 URL(`DefaultDesktop.heic`)을 **정지 이미지 배경화면**으로 설정하게 된다. 원래의 확장 기능 배경화면으로는 돌아가지 않는다. 그런데도 URL 비교로는 "복원됨"으로 보인다. 사용자의 배경화면을 되돌릴 수 없게 바꿀 수 있어서 실행하지 않았다. **스펙 §5.1의 "원래 배경화면 기록·복원" 설계는 macOS 14+ 기본 배경화면(에어리얼/동적/확장)을 쓰는 사용자에게 그대로는 동작하지 않는다.**

**사용자 결정 (2026-12-09): (a)를 택함.** 동기화는 유지한다. 처음 설정하기 전에 미리 경고하고, 복원할 때는 사용자가 배경화면 설정 패널에서 직접 다시 고르도록 안내한다. 배경화면 set/restore를 눈으로 보는 확인은 사용자와 함께 Task 14에서 한다 (이번 스파이크에서는 실행하지 않음).

검토했던 선택지:
- (a) 복원할 때 원래 배경화면이 파일이 아니면 (기록된 URL이 `/System/Library/CoreServices/DefaultDesktop.heic`이거나 확장 제공자인 경우) 시스템 설정의 배경화면 패널을 열어 사용자가 다시 고르게 안내한다. 처음 설정하기 전에 미리 경고한다.
- (b) `Index.plist`를 백업했다가 되돌리고 `WallpaperAgent`를 재시작한다. 비공개 형식이라 OS 업데이트마다 깨질 수 있어 권하지 않는다.
- (c) 시스템 배경화면 동기화를 뺀다. 바탕화면 레벨 창이 이미 바탕화면 전체를 그리므로, 잃는 것은 Mission Control, 잠금 화면, Stage Manager, 앱이 꺼진 동안의 모습뿐이다.

### macOS 27에서 실제로 일어난 일: 처음 바꿀 때 모든 화면이 바뀌었다 (2026-12-09, Task 14)

앞서 이 자리에는 "그 화면의 현재 Space에만 적용될 수 있다"고 적혀 있었다. 실제로는 반대였다.

- **17:53, 첫 번째 변경.** 화면 3개가 모두 동적 배경화면이었고, 마을은 메인 화면에만 떠 있었다. 앱은 메인 화면에 `setDesktopImageURL(_:for:)`를 **한 번** 불렀다.
- 1초 뒤 배경화면 설정(`Index.plist`)에는 **모든 화면, 모든 Space, 시스템 기본값**의 배경화면이 앱의 그림으로 기록되어 있었고 `LastSet` 시각도 모두 같았다. `desktopImageURL(for:)`도 세 화면 모두 앱의 파일을 돌려주었다. 그래서 동의 없이 두 화면의 배경화면이 사라졌다.
- 바꾼 직후(4ms 뒤)의 `desktopImageURL(for:)`은 **이전 값**을 돌려준다. 몇 초 뒤에 읽어야 한다.
- **18:36, 그다음 변경.** 앱이 메인 화면의 그림을 다시 바꿨더니 이번에는 **그 화면만** 바뀌었다. 다른 두 화면의 그림과 `LastSet` 시각은 그대로였다.
- 그러므로 첫 번째 변경만 퍼졌다. 그때는 화면별 설정이 하나도 없었고, 첫 변경 뒤에는 화면마다 생겼다. 이것이 이유로 보이지만 한 번씩 본 것뿐이다.

앱은 두 경우 모두에 맞춘다 (R31, `WallpaperRules.swift`): 한 번의 변경이 연결된 모든 화면에 미칠 수 있다고 보고 동의와 기록도 모든 화면에 대해 한다. 변경 몇 초 뒤에 모든 화면을 다시 보고, 영향을 받지 않은 화면은 기억해 둔다. 복원도 다른 화면을 바꿀 수 있으므로, 다시 보아 확인된 화면의 기록만 지운다. 다른 Space의 배경화면은 읽을 방법이 없어 기록하지 못한다.

연결하지 않은 모니터도 바뀔 수 있다고 본다 (확인한 것은 아니다). 그래서 앱은 모니터가 연결되어 있는 동안 그 배경화면을 기억해 두고(`AppSettings.seenDisplays`), 연결이 끊긴 뒤에 배경화면을 바꿀 때도 되돌릴 수 있으면 기록하고, 되돌릴 수 없으면 먼저 묻는다. 앱이 떠 있는 동안 한 번도 연결한 적이 없는 모니터는 알 방법이 없어서, 설정과 질문 창에서 먼저 연결하라고 알린다.

시험 명령 (**주의: 모든 화면과 Space의 배경화면이 바뀐다.** 사용자와 함께일 때만 쓴다):

```
build/DVSpike.app/Contents/MacOS/DVSpike wallpaper set "$PWD/.superpowers/sdd/2026-12-09-desktop-village/spike/test-wallpaper.png"
# 확인: Mission Control, 잠금 화면(⌃⌘Q), 다른 Space에 테스트 이미지가 보이는지
build/DVSpike.app/Contents/MacOS/DVSpike wallpaper restore
# 그 뒤 시스템 설정 → 배경화면에서 원래 배경화면을 다시 고른다 (위의 이유 때문에 필요)
```

## 3. 성능 (`window` 실행 중 `ps -o %cpu,rss`, 5초 간격 7회 = 30초; RSS는 KB→MiB 환산)

화면: LG ULTRAGEAR 2560×1440 @1x (메인), 내장 Liquid Retina XDR 3456×2234 (1728×1117 @2x, 가장 많은 픽셀), H27T27 2560×1440 @1x. 5K 모니터는 없다. 측정 스크립트: `.superpowers/sdd/2026-12-09-desktop-village/spike/measure-window.sh <label> <fps> <all|main|index> [sk|ca]`.

| 렌더러 | 화면 | fps | DVSpike CPU 평균 | RSS 평균 |
|---|---|---|---|---|
| SpriteKit | 3개 모두 | 30 | **12.7%** (11.1–13.5) | 47 MB |
| SpriteKit | 3개 모두 (다른 회차) | 30 | 12.7% | 48 MB |
| SpriteKit | 메인 (2560×1440) | 30 | **5.1%**, 5.8% (두 회차) | 38–44 MB |
| SpriteKit | 내장 Retina (3456×2234 px) | 30 | **6.2%** | 45 MB |
| SpriteKit | 메인 | 15 | **4.2%** | 41 MB |
| Core Animation (앱 타이머) | 메인 | 30 | **0.5%** | 38 MB |
| Core Animation (앱 타이머) | 3개 모두 | 30 | **1.0%** | 42 MB |

- 장면은 사각형 하나와 글자 하나뿐인 가장 가벼운 경우다. 실제 마을은 이보다 무겁다.
- 15fps로 낮춰도 CPU가 거의 그대로다 (5.1% → 4.2%). SKView의 프레임당 고정 비용이 크다는 뜻이다. 저전력 모드에서 15fps로 낮추는 것만으로는 예산에 들어가지 않는다.
- 메모리는 모든 경우 150MB 예산 안에 든다.
- WindowServer CPU도 같이 샘플링했지만, 기준선(스파이크 없음)에서 평균 26%이고 10–43% 사이를 오갈 만큼 사용자 작업에 따른 변동이 컸다. 그래서 합성 비용 차이는 이 방법으로 분리할 수 없다 (참고값 SK 메인 11.0%, CA 메인 8.7%, CA 전체 22.5%, SK 전체 19.8%). 원본: 같은 폴더의 `cpu-*.txt`.
- **결론:** SpriteKit `SKView` 30fps는 §5.2의 "보이는 동안 평균 CPU 2% 미만"을 화면 1개에서도 2–3배 넘는다. 같은 움직임을 Core Animation 레이어와 앱 타이머로 그리면 예산 안에 든다 (0.5–1.0%). **사용자 결정 (2026-12-09): 렌더러는 Core Animation**으로 한다 (CALayer 기반, 앱 타이머로 구동).
- **측정 방법의 한계:** `ps -o %cpu`는 macOS에서 감쇠 평균(decayed average)이라 실행 직후의 시작 비용이 섞인다. 격차가 크기 때문에(SpriteKit 5–6% vs CA 0.5%) 결정은 그대로 유효하다. 하지만 CA의 "통과"는 **사각형 하나짜리 장면**에서 나온 값이다. 실제 마을 장면은 **Task 11에서 다시 측정**해야 하고, 그때는 구간 차이로 재는 방법을 쓴다. 예: `top -l 2 -s 5 -stats pid,cpu -pid <pid>`의 두 번째 표본, 또는 `ps -o cputime=` 두 시점의 차이 ÷ 경과 시간. 측정은 시작 후 몇 초 지난 뒤부터 한다.

## 정리 상태

- 측정 후 남은 스파이크 프로세스 없음 (`pgrep -lf DVSpike` → 없음).
- 배경화면은 바꾸지 않았다. `/tmp/dv-orig.json`은 만들지 않았다.
- 휴지통: 06:27 검사에서 스크립트가 만든 테스트 항목만 보냈다 (`dv-single.txt`, `dv-folder`, `dv-batch-01…20.log`). 사용자가 비울 수 있도록 그대로 둔다. 다른 파일은 건드리지 않았다.
- 06:27 검사 뒤 `trash` 프로세스를 종료했다. Finder 경로 시험(06:30–06:33) 뒤에도 종료했다. `trash-test/finder-1796823058/dv-finder.md`는 휴지통에 들어가지 않고 그 자리에 남아 있다.
