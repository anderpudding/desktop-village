# 플랫폼 검증 스파이크 결과 (Task 2, 스펙 §7)

날짜: 2026-12-09 · 호스트: macOS 27 (Darwin 27.0.0), Apple M2 Pro, Xcode 27 / Swift 6.4.2 · 전원: AC, 저전력 모드 꺼짐

## 요약

| # | 위험 (스펙 §7) | 결과 |
|---|---|---|
| 1 | 휴지통 감시 (FDA 없음 감지) | **통과**: "NO PERMISSION" 출력, 5초마다 재확인 |
| 1 | 휴지통 감시 (FDA 켠 뒤: 이벤트, 지연, 재시작 없이 시작) | **PENDING USER**: `build/DVSpike.app`에 전체 디스크 접근 권한 부여 필요 |
| 2 | 바탕화면 레벨 창: 아이콘 아래 레이어, 클릭 통과 | **통과 (프로그램으로 확인)**: 창 레이어 −2147483623 < Finder 아이콘 레이어 −2147483603, `ignoresMouseEvents = true` |
| 2 | 화면으로 보는 확인 (아이콘이 위에 보이는지, Space·전체화면·Mission Control·배경화면 클릭으로 데스크탑 보기) | **PENDING USER visual check** |
| 2 | 시스템 배경화면 설정 / 원래 배경화면 복원 | **실행 안 함, 결정 필요**: 이 Mac의 배경화면은 `desktopImageURL(for:)`로 기록·복원할 수 없음 (아래 참고) |
| 3 | 성능: SpriteKit 30fps가 §5.2 예산(CPU 평균 < 2%, 메모리 < 150MB) 안에 드는지 | **실패 (CPU)**: 화면 1개 30fps 약 5–6%, 15fps에서도 약 4%. 메모리는 통과 (약 40–50MB) |

**게이트 판정: BLOCKED.** 위험 3(CPU)이 SpriteKit에서 예산을 넘고, 위험 2의 배경화면 복원은 이 Mac의 기본 배경화면에서 손실이 생긴다. 둘 다 계속 진행하기 전에 사용자의 결정이 필요하다.

## 빌드와 서명

- `scripts/bundle.sh <product>`: `swift build -c release --product <product>` 실행 → `build/<Name>.app/Contents/{MacOS,Resources,Frameworks}` 조립 → `Resources/Info.plist`의 `$(BUNDLE_ID)`, `$(EXECUTABLE)`, `$(APP_NAME)` 치환 → `codesign --force --options runtime --timestamp=none --sign "${DV_SIGN_IDENTITY:--}"` → `codesign --verify --strict`.
  - `DVSpike` → `build/DVSpike.app`, 번들 ID `${DV_BUNDLE_ID:-dev.desktopvillage.app}.spike`
  - `VillageApp` (기본값) → `build/DesktopVillage.app`, 번들 ID `${DV_BUNDLE_ID:-dev.desktopvillage.app}`. Sparkle 임베드는 스크립트에 표시한 자리에 추가한다.
- 서명 ID: 키체인에 **Apple Development** 인증서가 하나 있다 (Developer ID Application 인증서는 없음). 사용: `DV_SIGN_IDENTITY="Apple Development"` (일치하는 ID가 하나뿐이라 부분 이름으로 충분하다). 결과: `flags=0x10000(runtime)`, Hardened Runtime 켜짐, 경고 없이 빌드됨.
- 실행은 `open -n build/DVSpike.app --stdout <log> --stderr <log> --args <subcommand>`로 한다. 터미널에서 실행 파일을 직접 띄우면 TCC가 **터미널 앱**을 책임 프로세스로 보기 때문에 FDA 결과가 틀릴 수 있다.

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

### PENDING USER: grant Full Disk Access to build/DVSpike.app

사용자가 할 일: 시스템 설정 → 개인정보 보호 및 보안 → 전체 디스크 접근 권한 → `+` → 저장소의 `build/DVSpike.app` 추가. Apple Development로 서명했기 때문에, 다시 빌드해도 권한이 유지되어야 한다. 이것도 같이 확인할 항목이다.

이후 컨트롤러가 실행할 명령 (저장소 루트에서). 스크립트는 `.superpowers/sdd/2026-12-09-desktop-village/spike/`에 있다 (gitignore 대상).

- **권한을 켠 뒤 재시작 없이 감시 시작:** 권한을 켜기 **전에** `open -n build/DVSpike.app --stdout "$PWD/.superpowers/sdd/2026-12-09-desktop-village/spike/fda-on.out" --args trash`를 실행한다. 그다음 사용자가 권한을 켠다. 기대 결과: 5초 안에 같은 프로세스가 `permission OK … starting FSEvents stream` → `stream started`를 출력한다. (macOS가 "종료 후 다시 열기"를 묻는다면 그것도 기록한다.) 확인 후 `pkill -f "DVSpike.app/Contents/MacOS/DVSpike trash"`.
- **파일 1개 / 폴더 1개 / 20개 동시:** `.superpowers/sdd/2026-12-09-desktop-village/spike/trash-test.sh`. 스크립트가 직접 만든 임시 파일만 `FileManager.trashItem`으로 휴지통에 보내고, `TEST trashing …` 시각과 `NEW …` 출력 시각을 합친 타임라인을 출력한다. 기대 결과: 각 단계마다 새 항목이 출력되고 지연은 2초 미만이다 (폴더 1개는 `NEW folder … items=3`, 20개는 `20 new`). 끝난 뒤 휴지통에 `dv-single.txt`, `dv-folder`, `dv-batch-NN.log`가 남는다.
- Finder에서 직접 버리는 경우: 위 스크립트가 만든 형태의 임시 파일을 Finder에서 선택해 ⌘⌫로 버리고 `trash` 로그를 본다. (`osascript`로 Finder를 조종하면 자동화 권한 창이 뜨므로 쓰지 않았다.)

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

### PENDING USER visual check

`screencapture`는 이 세션에서 실패했다 ("could not create image from display": 호스트 앱에 화면 기록 권한이 없음). 실제 바탕화면 클릭은 허용되지 않았다. 사용자가 `open -n build/DVSpike.app --args window 120`을 실행하고 다음을 기록한다.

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

사용자가 결정할 선택지:
- (a) 복원할 때 원래 배경화면이 파일이 아니면 (기록된 URL이 `/System/Library/CoreServices/DefaultDesktop.heic`이거나 확장 제공자인 경우) 시스템 설정의 배경화면 패널을 열어 사용자가 다시 고르게 안내한다. 처음 설정하기 전에 미리 경고한다.
- (b) `Index.plist`를 백업했다가 되돌리고 `WallpaperAgent`를 재시작한다. 비공개 형식이라 OS 업데이트마다 깨질 수 있어 권하지 않는다.
- (c) 시스템 배경화면 동기화를 뺀다. 바탕화면 레벨 창이 이미 바탕화면 전체를 그리므로, 잃는 것은 Mission Control, 잠금 화면, Stage Manager, 앱이 꺼진 동안의 모습뿐이다.

사용자가 (a)나 (c)에서 시험을 승인하면 실행할 명령 (PENDING USER visual check 포함):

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
- **결론:** SpriteKit `SKView` 30fps는 §5.2의 "보이는 동안 평균 CPU 2% 미만"을 화면 1개에서도 2–3배 넘는다. 같은 움직임을 Core Animation 레이어와 앱 타이머로 그리면 예산 안에 든다 (0.5–1.0%). 렌더링 방식(SpriteKit 유지 + 예산 완화, 또는 CALayer 기반 렌더러로 변경)을 결정해야 한다.

## 정리 상태

- 측정 후 남은 스파이크 프로세스 없음 (`pgrep -lf DVSpike` → 없음).
- 배경화면은 바꾸지 않았다. `/tmp/dv-orig.json`은 만들지 않았다.
- 휴지통에 아무것도 보내지 않았다.
