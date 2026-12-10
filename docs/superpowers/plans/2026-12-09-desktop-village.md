# 바탕화면 마을 (가칭 DesktopVillage) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** macOS 바탕화면 레벨에서 도는 방치형 픽셀 마을을, 임시 아트로 처음부터 끝까지 동작하는 빌드로 만든다 (휴지통 감지 → 연구 → 성장 → 유물 → 원정, 메뉴 막대·설정·저장·시스템 배경화면·업데이트 연결 포함).

**Architecture:** SwiftPM 패키지 하나. 게임 규칙·분류·레이아웃·주민 시뮬레이션은 AppKit 없는 순수 라이브러리 `VillageCore`에 두고 Swift Testing으로 단위 테스트한다. `VillageApp` 실행 타깃은 AppKit(창·메뉴 막대)·Core Animation(CALayer 렌더링, 앱 타이머 구동)·FSEvents(휴지통)·NSWorkspace(배경화면)·Sparkle(업데이트)로 코어를 감싸는 얇은 껍데기이며, `scripts/bundle.sh`가 `.app` 번들을 조립·서명한다. 아트는 `ArtProvider` 프로토콜 뒤에 있어 나중에 최종 아트로 교체한다.

**Tech Stack:** Swift 6 (Xcode 27 / Swift 6.4 툴체인), SwiftPM, AppKit, Core Animation (QuartzCore), SwiftUI(설정·도감 창), CoreServices FSEvents, ServiceManagement(로그인 항목), Sparkle 2, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-09-desktop-village-design.md` — 실행자는 이 계획과 스펙을 함께 읽는다.

## Global Constraints

- 최소 macOS 14 (`platforms: [.macOS(.v14)]`, Info.plist `LSMinimumSystemVersion` = `14.0`).
- 샌드박스 없음, Hardened Runtime 켬, Developer ID 서명 대상. 앱은 Dock 아이콘 없음 (`LSUIElement` = `true`).
- 네트워크: Sparkle 업데이트 확인 외 통신 금지. 분석/추적 코드 금지.
- **파일 이름을 디스크에 저장하거나 화면에 그리지 않는다.** 이름에서 뽑은 `NameFlags`와 확장자·크기·날짜만 남긴다. 중복 판별 해시는 메모리에만.
- 파일 내용을 읽지 않는다 (메타데이터만).
- 렌더링: 보일 때 최대 30fps, 저전력 모드/배터리 사용 시 15fps, 창이 완전히 가려지면 정지. 목표: Apple Silicon에서 보일 때 평균 CPU < 2%, 메모리 < 150MB.
- 마을 화면엔 글씨·깃발 등 UI 표시 없음. 마을 창은 마우스 이벤트를 받지 않는다.
- 문자열은 한국어 기본 + 영어. 모든 사용자 노출 문자열은 `L10n`을 거친다.
- 상태 저장 위치: `~/Library/Application Support/DesktopVillage/`.
- 저장소 루트 = 이 세션 폴더(`Package.swift`가 있는 곳). `.gitignore`에 `.build/`, `build/`, `.superpowers/`.

## Review Focus

1. **거대한 일괄 삭제** (예: `node_modules` 폴더 하나에 파일 수만 개) — 앱이 멈추지 않고, 폴더당 최대 500개만 세며, 화면엔 묶음(수레)으로 보인다. → Task 3·6·9 테스트.
2. **손상되었거나 더 새 버전 형식의 저장 파일** — 크래시 없이 새로 시작하되 기존 파일은 지우지 않고 백업으로 옮긴다. → Task 8 테스트.
3. **날짜 경계** (일괄 삭제 도중 자정이 지남, 시계를 과거로 돌림) — 일일 카운터가 새 날에 초기화되고 음수·역행이 없다. → Task 4 테스트.
4. **모니터 연결/해제·해상도 변경** — 화면별 설정이 디스플레이 UUID로 유지되고, 처음 보는 화면은 기본값(메인만 마을)을 따른다. → Task 7 테스트.
5. **이상한 파일 이름** (NFD로 분해된 한글 "최종", 이모지, Finder가 붙인 `파일 2.png`, `.DS_Store`) — 정규화 후 올바르게 판정되고 `.DS_Store`는 무시된다. → Task 3 테스트.

---

## 파일 구조

```
Package.swift
scripts/bundle.sh                      # .app 조립·서명
Resources/Info.plist                    # 번들 템플릿
Sources/VillageCore/
  Category.swift                        # Category, FileClassifier
  Deletion.swift                        # NameFlags, NameAnalyzer, DeletedItem, DeletionBatch
  TrashScanner.swift                    # 디렉터리 스냅샷·차이·메타데이터 읽기
  Intake.swift                          # DuplicateFilter, DeletionBatcher
  Progression.swift                     # Scoring, DailyCounter, Progression
  Landmark.swift                        # Leader, LandmarkAppearance, Landmark
  Relics.swift                          # RelicGrade, Relic, RelicCatalog, RelicRoller
  RNG.swift                             # SeededRNG
  Game.swift                            # Village, RegionID, GameState, GameEvent, Game
  Persistence.swift                     # JSONStore, SaveStore, AppSettings
  Environment.swift                     # SkyMode, SkyPhase, DayPhase, DockPlacement, GroundInset, ScreenAssignment
  Layout.swift                          # PlacedKind, PlacedItem, ArtMetrics, VillageLayout
  TownSim.swift                         # TownSim, ReplayQueue
  Snapshot.swift                        # SnapshotPolicy
  L10n.swift                            # 한/영 문자열
Sources/VillageApp/
  main.swift, AppDelegate.swift
  DesktopWindowController.swift         # 화면별 바탕화면 레벨 창 + 레이어 뷰 + 프레임 타이머 정책
  Art/ArtProvider.swift, Art/PlaceholderArt.swift
  Scene/VillageView.swift, Scene/SkyLayer.swift
  Trash/TrashWatcher.swift, Trash/TrashAccess.swift
  GameController.swift                  # 코어 Game ↔ 감시자 ↔ 장면 연결, 저장
  UI/StatusMenu.swift, UI/SettingsView.swift, UI/RelicBookView.swift, UI/OnboardingView.swift
  Wallpaper/WallpaperManager.swift
  Updates/Updater.swift
Sources/DVSpike/main.swift              # Task 2 검증용 (출시 대상 아님)
Tests/VillageCoreTests/*.swift
docs/spike-findings.md, docs/art-format.md, docs/release.md
```

공통 실행 명령: 코어 테스트 `swift test --filter <SuiteName>`, 앱 번들 `scripts/bundle.sh && open build/DesktopVillage.app`.

---

### Task 1: 패키지 뼈대 + 파일 분류

**Files:**
- Create: `Package.swift`, `.gitignore`, `Sources/VillageCore/Category.swift`, `Sources/VillageApp/main.swift`(빈 `NSApplication` 실행만), `Sources/DVSpike/main.swift`(빈 진입점), `Tests/VillageCoreTests/CategoryTests.swift`

**Interfaces:**
- Produces:
  - `public enum Category: String, Codable, CaseIterable, Sendable { case art, history, music, tech, trade, mystic }` (순서 고정 — 동점 처리에 쓰임)
  - `public enum FileClassifier { public static func category(forExtension ext: String) -> Category }` — 대소문자 무시, 빈 문자열·미등록 → `.mystic`

- [ ] **Step 1:** `git init`. `Package.swift`: tools 6.0, `platforms: [.macOS(.v14)]`, 타깃 `VillageCore`(library), `VillageApp`(executable, deps: VillageCore, Sparkle `from: "2.6.0"`), `DVSpike`(executable, deps: VillageCore), `VillageCoreTests`. `VillageApp`·`DVSpike`는 `swiftLanguageModes: [.v5]`.
- [ ] **Step 2: 실패하는 테스트** `@Suite struct CategoryTests`:
  - `classifiesKnownExtensions`: `png→art, HEIC→art, psd→art, pdf→history, hwp→history, key→history, m4a→music, mov→music, swift→tech, csv→tech, ipynb→tech, dmg→trade, zip→trade, app→trade`
  - `unknownIsMystic`: `"xyz"`, `""` → `.mystic`
- [ ] **Step 3:** `swift test --filter CategoryTests` → FAIL (심볼 없음)
- [ ] **Step 4:** `Category.swift` 구현. 확장자 표: art = png jpg jpeg heic heif gif webp svg tif tiff bmp psd raw cr2 nef / history = pdf doc docx txt md rtf pages hwp hwpx key ppt pptx xls xlsx numbers odt epub / music = mp3 m4a wav flac aac aiff ogg mp4 mov avi mkv m4v webm / tech = js ts jsx tsx py swift java kt c h cpp m go rs rb php json csv html css sql yml yaml xml sh ipynb / trade = zip dmg pkg rar 7z tar gz tgz bz2 xz iso app
- [ ] **Step 5:** `swift build && swift test --filter CategoryTests` → PASS, 빌드 경고 없음
- [ ] **Step 6:** commit `feat: package scaffold and file classification`

### Task 2: 플랫폼 검증 스파이크 (게이트)

스펙 §7의 위험 3가지를 실제 Mac에서 확인한다. **하나라도 실패하면 이후 작업을 멈추고 결과를 사용자에게 보고한다.** 사용자의 손이 필요한 단계(권한 켜기, 화면 보기)가 있다.

**Files:**
- Modify: `Sources/DVSpike/main.swift`
- Create: `scripts/bundle.sh`(Task 12에서 확장), `Resources/Info.plist`, `docs/spike-findings.md`

**Interfaces:**
- Produces: `scripts/bundle.sh <product>` — `swift build -c release --product <product>` 후 `build/<Name>.app/Contents/{MacOS,Resources,Frameworks}` 조립, `Resources/Info.plist`의 `$(BUNDLE_ID)`·`$(EXECUTABLE)` 치환, `codesign --force --options runtime --timestamp=none --sign "${DV_SIGN_IDENTITY:--}"`. 번들 ID는 `${DV_BUNDLE_ID:-dev.desktopvillage.app}` (스파이크는 `.spike` 접미사).

- [ ] **Step 1:** `security find-identity -v -p codesigning`으로 사용자의 Apple Development 또는 Developer ID 인증서를 찾아 `DV_SIGN_IDENTITY`로 쓴다 (ad-hoc 서명은 빌드마다 권한이 초기화되므로 피한다).
- [ ] **Step 2:** `DVSpike` 하위 명령 구현:
  - `trash`: `~/.Trash` 목록을 시도해 권한 여부 출력 → 권한 있으면 FSEvents(`kFSEventStreamCreateFlagFileEvents`) 스트림을 열고, 이벤트마다 디렉터리를 다시 나열해 새 항목의 확장자·크기·생성일 출력. 권한이 없으면 5초마다 재확인하다 켜지는 순간 스트림 시작.
  - `window`: 모든 화면에 `CGWindowLevelForKey(.desktopWindow)` 레벨, `ignoresMouseEvents = true`, `[.canJoinAllSpaces, .stationary, .ignoresCycle]` 테두리 없는 창 + 30fps로 사각형이 움직이는 SKView.
  - `wallpaper set <png>` / `wallpaper restore`: 화면별 `NSWorkspace.desktopImageURL(for:)`을 `/tmp/dv-orig.json`에 기록 후 설정 / 복원.
- [ ] **Step 3:** 번들 후 실행하며 확인하고 `docs/spike-findings.md`에 각 항목 통과/실패·관찰 기록:
  - 전체 디스크 접근 권한 끈 상태 → "권한 없음" 출력. 켠 뒤 재시작 없이 감시 시작.
  - Finder에서 파일 1개 / 폴더 1개 / 20개 동시 휴지통 → 각각 새 항목 출력 (지연 < 2초).
  - `window`: 바탕화면 아이콘이 창 **위에** 보이고 클릭·드래그가 된다. Space 전환, 전체화면 앱, Mission Control, "배경화면 클릭으로 데스크탑 보기"에서의 모습 기록.
  - `window` 실행 중 `ps -o %cpu,rss -p <pid>`를 5K(또는 가장 큰) 화면에서 30초간 측정 → CPU·메모리 기록.
  - `wallpaper set` 후 Mission Control·잠금 화면에 이미지가 보이는지, 다른 Space에도 적용되는지, `restore`가 원래대로 돌리는지.
- [ ] **Step 4:** 실패 항목이 있으면 멈추고 보고. 모두 통과면 commit `chore: platform spike and findings`

### Task 3: 삭제 항목 읽기

**Files:**
- Create: `Sources/VillageCore/Deletion.swift`, `Sources/VillageCore/TrashScanner.swift`, `Tests/VillageCoreTests/TrashScannerTests.swift`

**Interfaces:**
- Consumes: `FileClassifier`
- Produces:
  - `public struct NameFlags: Codable, Equatable, Sendable { finalCount: Int; isScreenshot: Bool; isUntitled: Bool; hasCopyMarker: Bool }`
  - `public enum NameAnalyzer { static func flags(for fileName: String) -> NameFlags }` — NFC 정규화 후 판정. `finalCount` = "최종" + "final"(대소문자 무시) 등장 횟수. `isScreenshot` = "스크린샷"/"Screenshot"/"Screen Shot" 포함. `isUntitled` = "Untitled"/"제목 없음"/"무제" 포함. `hasCopyMarker` = 확장자 앞이 ` 2`..` 99` 또는 "복사본"/"copy" 포함.
  - `public struct DeletedItem: Equatable, Sendable { category: Category; ext: String; sizeBytes: Int64; isDirectory: Bool; createdAt: Date?; modifiedAt: Date?; nameFlags: NameFlags; identity: Int }` — `identity`는 `Hasher`로 (원래 이름, 크기) 결합값. 이름 자체는 보관하지 않는다.
  - `public enum TrashScanner { static func entries(in dir: URL) throws -> Set<String>; static func newEntries(previous: Set<String>, current: Set<String>) -> [String]; static func readItems(at url: URL, maxFiles: Int = 500) -> [DeletedItem] }` — `entries`는 `.DS_Store`와 `.`로 시작하는 항목 제외, 권한 없으면 throw. `newEntries`는 정렬된 차집합. `readItems`: 일반 파일 → 1개, 패키지(`isPackageKey`) → 1개(확장자 기준), 폴더 → 숨김 제외 일반 파일을 재귀로 최대 `maxFiles`개, 빈 폴더 → 0개.

- [ ] **Step 1: 실패하는 테스트** (임시 디렉터리에 실제 파일 생성):
  - `nameFlagsNFD`: `"보고서_최종_최종.pdf".decomposedStringWithCanonicalMapping` → `finalCount == 2`
  - `nameFlagsMisc`: `"스크린샷 2026-12-09.png"` → isScreenshot; `"Untitled 3.txt"` → isUntitled && hasCopyMarker; `"🎉파티.mov"` → 모두 false/0
  - `ignoresDSStore`: `.DS_Store`, `a.png` 있는 폴더 → `entries == ["a.png"]`
  - `newEntriesDiff`: previous `["a"]`, current `["a","b","파일 2.png"]` → `["b","파일 2.png"]`
  - `readsFileMetadata`: 3바이트 `x.PNG` → `category == .art, ext == "png", sizeBytes == 3, isDirectory == false`
  - `folderIsExpandedAndCapped`: 하위폴더 포함 파일 600개 폴더 → `readItems(...).count == 500`
  - `packageIsSingleItem`: `Foo.app/Contents/MacOS/x` 구조 → 1개, `category == .trade`
- [ ] **Step 2:** `swift test --filter TrashScannerTests` → FAIL
- [ ] **Step 3:** 구현 (`URLResourceValues`: fileSize, creationDate, contentModificationDate, isDirectory, isPackage).
- [ ] **Step 4:** → PASS
- [ ] **Step 5:** commit `feat: trash scanning and deleted item metadata`

### Task 4: 중복 거르기 · 일괄 묶기 · 점수와 단계

**Files:**
- Create: `Sources/VillageCore/Intake.swift`, `Sources/VillageCore/Progression.swift`, `Tests/VillageCoreTests/IntakeTests.swift`, `Tests/VillageCoreTests/ProgressionTests.swift`

**Interfaces:**
- Consumes: `DeletedItem`
- Produces:
  - `public struct DuplicateFilter { init(window: TimeInterval = 86_400); mutating func admit(_ item: DeletedItem, at: Date) -> Bool }` — 같은 `identity`가 창 안에 다시 오면 false. 오래된 항목은 정리.
  - `public struct DeletionBatch: Equatable, Sendable { items: [DeletedItem]; startedAt: Date }`
  - `public struct DeletionBatcher { init(quietWindow: TimeInterval = 2); mutating func add(_ items: [DeletedItem], at: Date); mutating func flush(now: Date) -> DeletionBatch? }` — 마지막 추가 후 `quietWindow` 지나면 반환하고 비운다.
  - `public struct DailyCounter: Codable, Equatable { day: String /* yyyy-MM-dd */; count: Int; mutating func next(at: Date, calendar: Calendar) -> Int }` — 날이 바뀌면(앞으로든 뒤로든 다른 날이면) 0부터 다시, 증가 후 n 반환.
  - `public enum Scoring { static func weight(forNthFileOfDay n: Int) -> Double }` — 1...30 → 1.0, 31...100 → 0.3, 101+ → 0.1
  - `public enum Progression { static let villageThresholds: [Double] = [0, 5, 60, 150, 300, 550, 900, 1800]; static let buildingThresholds: [Double] = [1, 10, 30, 70, 150, 300, 550, 900]; static func villageLevel(totalPoints: Double) -> Int /* 1...8 */; static func buildingLevel(points: Double) -> Int /* 0...8 */; static func pointsToNextVillageLevel(totalPoints: Double) -> Double? /* Lv8이면 nil */ }` — 비교는 `1e-9` 허용 오차.

- [ ] **Step 1: 실패하는 테스트**
  - `duplicateWithin24h`: 같은 identity 0시간 → true, 23시간 → false, 25시간 → true
  - `batcherQuietWindow`: t=0 add 3개, t=1 add 2개, flush(t=2.5) → nil, flush(t=3.1) → 5개
  - `weights`: n=1,30 → 1.0; 31,100 → 0.3; 101 → 0.1
  - `dailyCounterRollsOverMidBatch`: 23:59:59에 next ×2 → 1,2; 다음날 00:00:01 → 1
  - `dailyCounterClockBackwards`: 12-10에 5회 후 12-09 시각 → 1 (음수 없음)
  - `villageLevels`: 0→1, 4.99→1, 5→2, 59.9→2, 60→3, 1799→7, 1800→8, 10_000→8
  - `buildingLevels`: 0→0, 0.3→0, 1→1, 900→8
  - `paceSimulation`: 하루 10개(모두 1.0점)로 누적 시 1일차 ≥2, 7일차 ==3, 30일차 ==5, 90일차 ==7, 180일차 ==8
  - `bulkDayIsDamped`: 하루 1,000개 점수 합 == 30 + 70×0.3 + 900×0.1 == 141 (±1e-6)
- [ ] **Step 2:** `swift test --filter "IntakeTests|ProgressionTests"` → FAIL
- [ ] **Step 3:** 구현
- [ ] **Step 4:** → PASS
- [ ] **Step 5:** commit `feat: intake filtering, scoring and progression`

### Task 5: 대표 건물 · 유물

**Files:**
- Create: `Sources/VillageCore/Landmark.swift`, `Sources/VillageCore/Relics.swift`, `Sources/VillageCore/RNG.swift`, `Tests/VillageCoreTests/LandmarkTests.swift`, `Tests/VillageCoreTests/RelicTests.swift`

**Interfaces:**
- Consumes: `Category`, `DeletedItem`, `DeletionBatch`
- Produces:
  - `public enum Leader { static func leader(points: [Category: Double], previous: Category?) -> Category? }` — 전부 0이면 nil; 최고점 동점에 `previous`가 있으면 유지, 아니면 `Category.allCases` 순서상 앞선 것.
  - `public struct LandmarkAppearance: Equatable { stage: Int; base: Category?; accents: [Category] }`
  - `public enum Landmark { static func appearance(stage: Int, history: [Category]) -> LandmarkAppearance }` — `history` 비면 base nil. base = 가장 많이 나온 분야(동점이면 그중 가장 최근). accents = base 제외, 처음 나온 순서, 중복 제거.
  - `public struct SeededRNG: RandomNumberGenerator { init(seed: UInt64) }` (SplitMix64)
  - `public enum RelicGrade: Int, Codable, CaseIterable, Comparable { case common, rare, epic, legendary }`
  - `public struct RelicContext { item: DeletedItem?; batchSize: Int; deletedAt: Date; calendar: Calendar }` — item nil이면 일괄 단위 판정.
  - `public struct Relic: Identifiable, Sendable { id: String; grade: RelicGrade; chance: Double; nameKo, nameEn, descKo, descEn: String; isGrantedOnly: Bool; condition: @Sendable (RelicContext) -> Bool }`
  - `public enum RelicCatalog { static let all: [Relic]; static func relic(id: String) -> Relic?; static let expeditionSupplyID = "expedition_supplies" }`
  - `public enum RelicRoller { static func roll(batch: DeletionBatch, alreadyFound: Set<String>, calendar: Calendar, rng: inout some RandomNumberGenerator) -> [String] }` — 항목별 컨텍스트 + 일괄 컨텍스트 1개로 각 유물을 판정, 조건 만족 시 `chance`로 굴림. 한 일괄에서 최대 1개(가장 높은 등급 우선) 반환, 이미 찾은 것·`isGrantedOnly` 제외.

- [ ] **Step 1: 실패하는 테스트**
  - `leaderTies`: `[.art:5,.tech:5]`, previous `.tech` → `.tech`; previous nil → `.art`; 전부 0 → nil
  - `landmarkAppearance`: history `[]` → base nil; `[.art,.tech,.art]` → base `.art`, accents `[.tech]`; `[.art,.tech]` → base `.tech`(동점·최근), accents `[.art]`
  - `catalogShape`: 총 30개, id 중복 없음, 등급 분포 common 14 / rare 9 / epic 5 / legendary 2, 모든 이름·설명 한/영 비어 있지 않음, `0 < chance <= 1`
  - `pinnedRelics` (id, 등급, chance, 조건): `ancient_scroll` 고대의 두루마리 rare 0.25 (생성일, 없으면 수정일이 5년 초과) / `giants_burden` 거인의 짐 rare 0.3 (≥ 1_073_741_824 바이트) / `endless_manuscript` 끝나지 않는 원고 epic 0.5 (finalCount ≥ 2) / `empty_box` 빈 상자 common 0.5 (0바이트, 폴더 아님) / `new_year_bell` 새해의 종 legendary 1.0 (1월 1일 00:00–00:59 현지) / `great_cleanup` 대청소 기념비 epic 1.0 (batchSize > 100, 일괄 단위) / `expedition_supplies` 원정대의 보급 상자 rare, `isGrantedOnly`
  - `rollerRespectsFound`: 101개 일괄 → `["great_cleanup"]`; alreadyFound에 있으면 `[]`
  - `rollerMaxOnePerBatch`: 새해 자정 + 101개 → `["new_year_bell"]`
- [ ] **Step 2:** `swift test --filter "LandmarkTests|RelicTests"` → FAIL
- [ ] **Step 3:** 구현. 나머지 23개 유물은 실행자가 짓되 스펙 원칙(메타데이터만, 파일 이름 미노출)과 위 등급 분포를 지킨다. 조건 재료: 분야, 확장자, 크기, 날짜, NameFlags, 삭제 시각(요일·시각), batchSize.
- [ ] **Step 4:** → PASS
- [ ] **Step 5:** commit `feat: landmark appearance and relic catalog`

### Task 6: 게임 상태와 규칙 (원정 포함)

**Files:**
- Create: `Sources/VillageCore/Game.swift`, `Tests/VillageCoreTests/GameTests.swift`

**Interfaces:**
- Consumes: Task 3–5 전부
- Produces:
  - `public enum RegionID: String, Codable, CaseIterable { case meadow, snowpeak, desert, seaside }`
  - `public enum RegionCatalog { static let shipped: [RegionID] = [.meadow] }`
  - `public struct Village: Codable, Equatable, Identifiable { id: UUID; region: RegionID; points: [Category: Double]; landmarkHistory: [Category]; leader: Category?; placedRelics: [String]; var totalPoints: Double; var level: Int; func buildingLevel(_ c: Category) -> Int }`
  - `public struct GameState: Codable, Equatable { schemaVersion: Int /* = 1 */; villages: [Village]; activeVillageID: UUID; daily: DailyCounter; foundRelics: Set<String>; expeditionWaiting: Bool; static func fresh() -> GameState }`
  - `public enum GameEvent: Equatable { case researched(village: UUID, category: Category, amount: Double); case buildingLevelUp(village: UUID, category: Category, level: Int); case villageLevelUp(village: UUID, level: Int); case relicFound(id: String, village: UUID); case expeditionWaiting; case villageFounded(village: UUID, region: RegionID) }`
  - `public struct Game { var state: GameState; mutating func apply(_ batch: DeletionBatch, calendar: Calendar, rng: inout some RandomNumberGenerator) -> [GameEvent]; mutating func checkExpedition(available: [RegionID]) -> [GameEvent] }`

규칙 (`apply`): 항목마다 `daily.next(at: batch.startedAt, calendar: calendar)`로 n을 얻어 `Scoring.weight`만큼 활성 마을의 분야 점수에 더한다 → 분야 레벨이 오르면 `buildingLevelUp`. 일괄 끝에 leader 갱신 → 마을 레벨이 오른 만큼 각 상승마다 `landmarkHistory`에 그 시점 leader를 추가하고 `villageLevelUp`. 유물을 굴려 활성 마을 `placedRelics`·`foundRelics`에 추가. 마지막에 `checkExpedition(RegionCatalog.shipped)`.

규칙 (`checkExpedition`): 활성 마을이 Lv8일 때 아직 마을이 없는 지역이 `available`에 있으면 새 마을(Lv1, 점수 0) 생성·활성화 → `villageFounded`; 이때 `expeditionWaiting`이 true였으면 false로 바꾸고 `expedition_supplies`를 (미보유 시) 새 마을에 지급 → `relicFound`. 새 지역이 없으면 `expeditionWaiting`을 true로(처음 한 번만 `expeditionWaiting` 이벤트). 대기 중 점수는 계속 완성된 마을에 쌓이고 레벨은 8에 머문다.

- [ ] **Step 1: 실패하는 테스트**
  - `freshState`: 마을 1개(meadow), level 1, foundRelics 비어 있음
  - `applyScoresActiveVillage`: png 3개 → art 3.0, `buildingLevelUp(art,1)` 포함
  - `landmarkHistoryRecordsLeaderPerLevelUp`: art 6개 일괄 → level 2, history `[.art]`; 이어서 tech 60개(같은 날, 점수 감쇄 반영) → 레벨 상승 수만큼 history에 그 시점 leader 추가
  - `expeditionWaitsWithoutRegion`: 활성 마을 점수 1800 이상 → 이벤트 `.expeditionWaiting` 정확히 1번, 다시 apply해도 반복 없음, 점수는 계속 증가, level 8 유지
  - `expeditionFoundsWhenRegionShips`: 대기 상태에서 `checkExpedition([.meadow,.snowpeak])` → 새 snowpeak 마을 활성화, level 1, 점수 0, `foundRelics`에 `expedition_supplies`
  - `expeditionWithoutWaitNoSupply`: 대기 없이 바로 지역이 있으면 보급 상자 없음
  - `hugeBatchIsFast`: 5,000개 일괄 apply < 0.5초
- [ ] **Step 2:** `swift test --filter GameTests` → FAIL
- [ ] **Step 3:** 구현
- [ ] **Step 4:** → PASS
- [ ] **Step 5:** commit `feat: game state, rules and expedition`

### Task 7: 환경 계산 (하늘 · Dock · 화면 배정)

**Files:**
- Create: `Sources/VillageCore/Environment.swift`, `Tests/VillageCoreTests/EnvironmentTests.swift`

**Interfaces:**
- Produces:
  - `public enum SkyPhase: String, Codable, CaseIterable { case dawn, day, sunset, night }`
  - `public enum SkyMode: Codable, Equatable { case auto; case fixed(SkyPhase) }`
  - `public enum DayPhase { static func phase(at: Date, calendar: Calendar) -> SkyPhase; static func resolve(_ mode: SkyMode, at: Date, calendar: Calendar) -> SkyPhase }` — 05:00–06:59 dawn, 07:00–16:59 day, 17:00–18:59 sunset, 그 외 night
  - `public enum DockPlacement: String, Codable, CaseIterable { case auto, aboveDock, screenBottom }`
  - `public enum GroundInset { static func points(frame: CGRect, visibleFrame: CGRect, placement: DockPlacement, assumedDockHeight: CGFloat = 70) -> CGFloat }` — bottomInset = visibleFrame.minY − frame.minY. auto: bottomInset > 10이면 bottomInset, 아니면 4. aboveDock: bottomInset > 10이면 bottomInset, 아니면 assumedDockHeight. screenBottom: 0.
  - `public enum ScreenContent: Codable, Equatable { case village(UUID); case skyOnly; case off }`
  - `public enum ScreenAssignment { static func resolve(screenIDs: [String], mainScreenID: String, saved: [String: ScreenContent], activeVillage: UUID, existingVillages: Set<UUID>) -> [String: ScreenContent] }` — 저장된 값 우선(없어진 마을을 가리키면 활성 마을로), 저장 없는 메인 → 활성 마을, 저장 없는 나머지 → off. 연결 안 된 화면의 저장값은 결과에서 빠질 뿐 지우지 않는다(호출자가 보존).

- [ ] **Step 1: 실패하는 테스트**: 경계 시각 06:59→dawn, 07:00→day, 16:59→day, 17:00→sunset, 19:00→night, 04:59→night; `fixed(.night)`은 정오에도 night / Dock 아래 표시(frame y0, visible y 80) → auto 80, screenBottom 0; Dock 숨김(visible y 4) → auto 4, aboveDock 70; Dock 왼쪽(visible y 0) → auto 4 / 화면 배정: 새 외장 모니터 → off, 메인 → 활성 마을, 저장된 마을이 사라짐 → 활성 마을
- [ ] **Step 2:** `swift test --filter EnvironmentTests` → FAIL
- [ ] **Step 3:** 구현
- [ ] **Step 4:** → PASS
- [ ] **Step 5:** commit `feat: sky phase, dock inset and screen assignment`

### Task 8: 저장 · 설정

**Files:**
- Create: `Sources/VillageCore/Persistence.swift`, `Tests/VillageCoreTests/PersistenceTests.swift`

**Interfaces:**
- Consumes: `GameState`, `SkyMode`, `DockPlacement`, `ScreenContent`
- Produces:
  - `public struct AppSettings: Codable, Equatable { dockPlacement: DockPlacement = .auto; skyMode: SkyMode = .auto; paused: Bool = false; launchAtLogin: Bool = true; screens: [String: ScreenContent] = [:]; originalWallpapers: [String: URL] = [:]; onboardingShown: Bool = false }`
  - `public final class SaveStore { init(directory: URL); func loadGame() -> GameState; func saveGame(_ s: GameState) throws; func loadSettings() -> AppSettings; func saveSettings(_ s: AppSettings) throws }` — 파일 `state.json`, `settings.json`. 저장은 원자적(`.atomic`). 파일 없음 → 기본값. 디코딩 실패 또는 `schemaVersion > 1` → 원본을 `state.unreadable-<yyyyMMdd-HHmmss>.json`으로 이름 바꿔 보존하고 `GameState.fresh()`.

- [ ] **Step 1: 실패하는 테스트**: `roundTrip`(상태·설정 저장 후 로드 동일) / `missingFilesGiveDefaults` / `corruptFileIsBackedUp`(`"{"` 기록 → fresh 반환 + `state.unreadable-*.json` 존재 + 내용 보존) / `newerSchemaIsBackedUp`(schemaVersion 2 → 같은 처리) / `noFileNamesPersisted`(이름 "비밀계획_최종.pdf"로 만든 항목을 apply 후 저장한 JSON에 "비밀계획" 없음)
- [ ] **Step 2:** `swift test --filter PersistenceTests` → FAIL
- [ ] **Step 3:** 구현
- [ ] **Step 4:** → PASS
- [ ] **Step 5:** commit `feat: save store and settings`

### Task 9: 마을 배치 · 주민 시뮬레이션

**Files:**
- Create: `Sources/VillageCore/Layout.swift`, `Sources/VillageCore/TownSim.swift`, `Tests/VillageCoreTests/LayoutTests.swift`, `Tests/VillageCoreTests/TownSimTests.swift`

**Interfaces:**
- Consumes: `Category`, `SeededRNG`
- Produces:
  - `public enum PlacedKind: Hashable { case landmark; case building(Category, level: Int); case house(variant: Int, tall: Bool); case tree(variant: Int); case relic(id: String) }`
  - `public struct PlacedItem: Equatable { kind: PlacedKind; x: Int; width: Int }` (x = 왼쪽 끝, 논리 픽셀)
  - `public protocol ArtMetrics { func width(of kind: PlacedKind, landmark: LandmarkAppearance) -> Int }`
  - `public enum VillageLayout { static func compute(level: Int, buildingLevels: [Category: Int], leader: Category?, landmark: LandmarkAppearance, relics: [String], sceneWidth: Int, metrics: ArtMetrics) -> [PlacedItem]; static func houseCount(level: Int) -> Int /* [1,2,4,6,8,10,12,14] */; static func villagerCount(level: Int) -> Int /* 2 + 2*level */ }`
    - 규칙: 대표 건물은 가운데(좌우 광장 여백 6 포함), leader 건물은 바로 오른쪽, 나머지 레벨≥1 건물은 `Category.allCases` 순서로 왼쪽·오른쪽 번갈아 바깥으로, 집은 건물 사이에 하나씩 끼운 뒤 남으면 양끝에 번갈아, 유물 기념물은 집 다음에, 나무 `level+2`개는 양끝. 간격 4 → 넘치면 2 → 그래도 넘치면 집 → 나무 순으로 빼서 `sceneWidth - 8` 안에 맞춘다. 대표 건물·연구 건물은 절대 빼지 않는다.
  - `public struct TownSim { init(villagerCount: Int, minX: Double, maxX: Double, seed: UInt64); mutating func configure(villagerCount: Int, minX: Double, maxX: Double); mutating func dropFile(category: Category, fromX: Double, fromHeight: Double, landingX: Double) -> Bool /* 화면 위 20개 초과면 false */; mutating func dropBundle(category: Category, count: Int, landingX: Double); mutating func step(dt: Double, buildingX: (Category) -> Double?) -> [SimEvent]; var villagers: [VillagerState] { get }; var files: [FileState] { get } }`
  - `public enum SimEvent: Equatable { case delivered(category: Category, count: Int, x: Double) }`
  - `public struct VillagerState { id: Int; x: Double; facing: Int; carrying: Category?; isWalking: Bool }`, `public struct FileState { id: Int; category: Category; x: Double; height: Double; isBundle: Bool; isCarried: Bool }`
    - 속도(논리 px/초): 배회 6, 주우러 감 20, 나르기 16, 중력 120. 땅에 닿은 파일은 가장 가까운 배회 중 주민이 맡는다. 해당 건물이 없으면 leader 건물로, 그것도 없으면 대표 건물 x로(호출자가 buildingX로 넘김).
  - `public struct ReplayQueue { init(maxAge: TimeInterval = 600, capacity: Int = 50); mutating func push(_ categories: [Category], at: Date); mutating func drain(now: Date) -> [[Category]] }` — 오래된 것 버림.

- [ ] **Step 1: 실패하는 테스트**: `layoutInvariants`(레벨 1...8 × leader 각 분야 × width 400에 대해 겹침 없음, 전부 [0,400) 안, 대표 건물 중앙 ±2, leader 건물이 대표 건물 바로 오른쪽, 레벨≥1인 연구 건물 전부 존재) / `layoutDropsHousesWhenNarrow`(width 200 → 연구 건물 수 그대로, 집 수 감소) / `villagerFetchesAndDelivers`(파일 1개 → 충분히 step 후 `.delivered(category, 1, x)` 1번, 그 x ≈ buildingX) / `nearestIdleVillagerClaims` / `capAndBundle`(21번째 dropFile → false, dropBundle(…, 30) 후 배달 시 count 30) / `replayQueueAgesOut`(11분 전 것은 drain 안 됨, 51개 넣으면 50개)
- [ ] **Step 2:** `swift test --filter "LayoutTests|TownSimTests"` → FAIL
- [ ] **Step 3:** 구현
- [ ] **Step 4:** → PASS
- [ ] **Step 5:** commit `feat: village layout and town simulation`

### Task 10: 앱 껍데기 · 바탕화면 창 · 프레임 정책

**Files:**
- Create: `Sources/VillageApp/AppDelegate.swift`, `Sources/VillageApp/DesktopWindowController.swift`
- Modify: `Sources/VillageApp/main.swift`, `scripts/bundle.sh`(제품 `VillageApp` → `build/DesktopVillage.app`, `Sparkle.framework`를 `Contents/Frameworks`에 복사하고 실행 파일 rpath에 `@executable_path/../Frameworks` 추가 후 프레임워크→앱 순서로 서명), `Resources/Info.plist`(`LSUIElement` true, `LSMinimumSystemVersion` 14.0, `NSDesktopFolderUsageDescription` 없음)

**Interfaces:**
- Consumes: `GroundInset`, `ScreenAssignment`
- Produces:
  - `protocol FrameDriven: AnyObject { func tick(dt: Double) }`
  - `final class DesktopWindowController { init(screen: NSScreen, content: NSView & FrameDriven); func updateFrame(for screen: NSScreen); var content: NSView & FrameDriven }` — Task 2에서 검증한 창 설정(`docs/spike-findings.md`의 Core Animation 비교 렌더러 방식). 내용 뷰는 `wantsLayer = true` 레이어 기반 `NSView`. 프레임은 앱 타이머(`DispatchSourceTimer`, 메인 큐)가 30fps로 `tick(dt:)`를 부르고, `ProcessInfo.isLowPowerModeEnabled`이거나 배터리 전원이면 15fps. 레이어 갱신은 `CATransaction.setDisableActions(true)` 안에서. `NSWindow.didChangeOcclusionStateNotification`에서 `.visible`이 빠지면 타이머를 멈춘다(다시 보이면 재개, dt는 최대 0.1초로 자름).
  - `extension NSScreen { var displayKey: String }` — `CGDisplayCreateUUIDFromDisplayID` 문자열.
  - `AppDelegate`가 `NSApplication.didChangeScreenParametersNotification`에서 화면별 창을 다시 맞춘다(새 화면 생성, 사라진 화면 창 닫기).
  - 장면 크기: 논리 픽셀 = 화면 포인트 ÷ `pixelScale`, `pixelScale` = 화면 높이(pt) ≤ 1200이면 3, 아니면 4. 논리 좌표의 루트 레이어에 `pixelScale` 배율 변환을 걸고, 모든 이미지 레이어 `magnificationFilter = .nearest`, `contentsScale` = 1(논리 픽셀 이미지).

- [ ] **Step 1:** 구현 — 이 단계에선 장면에 단색 하늘 + 땅 띠(GroundInset 반영)만.
- [ ] **Step 2:** `scripts/bundle.sh && open build/DesktopVillage.app` → 확인: 모든 화면에 하늘·땅이 바탕화면 아이콘 **아래**로 그려짐, 아이콘 클릭·드래그 정상, Dock 숨김을 켜고 끄면 땅 높이가 따라 바뀜(설정 변경 후 몇 초 안), 외장 모니터 연결/해제 시 크래시 없음, Dock에 앱 아이콘 없음.
- [ ] **Step 3:** 다른 창으로 화면을 완전히 덮은 뒤 `ps -o %cpu -p $(pgrep -f DesktopVillage.app)` → 약 0%.
- [ ] **Step 4:** commit `feat: app shell with desktop-level windows`

### Task 11: 임시 아트 · 마을 장면

**Files:**
- Create: `Sources/VillageApp/Art/ArtProvider.swift`, `Sources/VillageApp/Art/PlaceholderArt.swift`, `Sources/VillageApp/Scene/VillageScene.swift`, `Sources/VillageApp/Scene/SkyNode.swift`, `docs/art-format.md`
- Modify: `DesktopWindowController.swift`

**Interfaces:**
- Consumes: `VillageLayout`, `ArtMetrics`, `LandmarkAppearance`, `TownSim`, `SkyPhase`, `Village`
- Produces:
  - `protocol ArtProvider: ArtMetrics { func image(for kind: PlacedKind, landmark: LandmarkAppearance) -> CGImage; func villagerFrames(shirt: Int) -> [CGImage] /* 걷기 2프레임 */; func fileImage(_ c: Category, bundle: Bool) -> CGImage; func sky(_ p: SkyPhase, size: CGSize) -> CGImage }`
  - `final class PlaceholderArt: ArtProvider` — 브레인스토밍 목업(`.superpowers/brainstorm/*/content/village-growth-v2.html`)의 도형·색을 CGContext로 그려 `CGImage`를 만들고 캐시한다. 연구 건물 6분야×8단계, 대표 건물은 `base`로 골격, `accents` 각 분야의 장식 1개씩 얹기(1단계는 공통 나무 회관). 깃발·글씨 없음. 분야 색: art `#e0679a`, history `#6d86b8`, music `#d9473f`, tech `#36b59e`, trade `#d6a93a`, mystic `#9a6be0`.
  - `final class VillageView: NSView, FrameDriven { init(logicalSize: CGSize, pixelScale: CGFloat, art: ArtProvider); func show(village: Village, groundInset: CGFloat, sky: SkyPhase); func spawnDeletion(_ categories: [Category]); func snapshot() -> CGImage; var onDelivered: ((Category, Int) -> Void)? }` — 하늘·산·땅·건물처럼 움직이지 않는 것은 레이어 몇 장(가능하면 하나로 구운 배경 이미지)로, 주민·파일·반짝임만 개별 레이어로. `show`는 `VillageLayout.compute`로 배치를 다시 계산해 바뀐 레이어만 교체. `spawnDeletion`은 화면 오른쪽 위 영역에서 파일을 떨어뜨리고 21개째부터는 분야별 `dropBundle`. `tick(dt:)`에서 `TownSim.step` 후 레이어 위치·걷기 프레임 갱신. `snapshot()`은 루트 레이어를 `render(in:)`으로 화면 픽셀 크기 이미지로 그린다(Task 14).
  - `docs/art-format.md`: 논리 픽셀 단위, 스프라이트 원점(하단 중앙), 건물 최대 크기(폭 48, 높이 64 논리 px), 파일 이름 규칙 `building_<category>_<level>.png`, `landmark_base_<category|neutral>_<stage>.png` + `landmark_accent_<category>_<stage>.png`, 주민 `villager_<n>_<frame>.png`, 아틀라스 폴더 구조. 최종 아트는 이 형식으로 들어와 `AtlasArt: ArtProvider`로 교체된다.

- [ ] **Step 1:** 구현. 개발 확인용으로 환경변수 `DV_DEMO=1`이면 메뉴 없이도 3초마다 무작위 분야 파일을 `spawnDeletion`하고, `DV_DEMO_LEVEL=<1-8>`이면 그 레벨의 가짜 마을을 표시.
- [ ] **Step 2:** `DV_DEMO=1 DV_DEMO_LEVEL=1` … `8`로 실행해 확인: 레벨이 오를수록 집·나무·주민 증가, 대표 건물이 가운데, 파일이 떨어지고 주민이 주워 해당 건물로 가져가며 반짝임, 확대 시 픽셀이 흐리지 않음. 화면 확인은 `screencapture -x`로 하되, 화면 기록 권한이 없어 실패하면 `VillageView.snapshot()`을 PNG로 저장하는 `DV_DEMO_SNAPSHOT=<path>` 옵션으로 확인.
- [ ] **Step 3:** 가장 큰 화면에서 `DV_DEMO=1 DV_DEMO_LEVEL=8` 상태로 60초간 `ps -o %cpu,rss` 5초 간격 측정 → 평균 CPU < 2%, RSS < 150MB. 넘으면 정적 배경을 하나의 이미지로 굽기, 움직이는 레이어 수 줄이기 등으로 맞춘 뒤 다시 측정.
- [ ] **Step 4:** commit `feat: placeholder art and village scene`

### Task 12: 휴지통 감시 · 구경 모드 · 게임 연결

**Files:**
- Create: `Sources/VillageApp/Trash/TrashAccess.swift`, `Sources/VillageApp/Trash/TrashWatcher.swift`, `Sources/VillageApp/GameController.swift`
- Modify: `AppDelegate.swift`

**Interfaces:**
- Consumes: `TrashScanner`, `DuplicateFilter`, `DeletionBatcher`, `Game`, `SaveStore`, `ReplayQueue`, `VillageScene`
- Produces:
  - `enum TrashAccess { static var trashURLs: [URL] /* ~/.Trash + 마운트된 볼륨의 /Volumes/*/.Trashes/<uid> */; static func hasFullDiskAccess() -> Bool /* ~/.Trash 나열 시도 */; static func openPrivacySettings() /* x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles */ }`
  - `final class TrashWatcher { init(onItems: @escaping ([DeletedItem]) -> Void); func start(); func stop() }` — 루트마다 FSEvents 스트림, 이벤트 시 백그라운드 큐에서 `entries` 차이 → `readItems`. 시작 시 현재 목록을 기준선으로 삼아 기존 휴지통 내용은 세지 않는다. 볼륨 마운트/해제 알림에 따라 루트 갱신.
  - `@MainActor final class GameController: ObservableObject { @Published private(set) var state: GameState; @Published private(set) var watching: Bool; func startup(); func handle(_ items: [DeletedItem]); var viewsByScreen: [String: VillageView] }` — 권한이 없으면 `watching = false`(구경 모드: 장면은 돌지만 성장 없음)로 두고 5초마다 `hasFullDiskAccess` 재확인, 켜지면 즉시 `TrashWatcher.start()`. 권한이 꺼지면(나열 실패) 감시 중지·구경 모드. `settings.paused`면 이벤트 무시. 항목 → DuplicateFilter → Batcher(0.5초 타이머로 flush) → `Game.apply` → 즉시 저장 → 그 마을을 띄운 화면이 보이면 `VillageView.spawnDeletion`, 가려져 있으면 `ReplayQueue.push`; 창이 다시 보이면 `drain` 재생. 레벨/유물 이벤트 시 `show` 재호출. 하늘은 1분마다 `DayPhase.resolve`.

- [ ] **Step 1:** 구현.
- [ ] **Step 2:** 권한 끈 상태로 실행 → 마을은 움직이고, 파일을 버려도 아무 일 없음. 시스템 설정에서 전체 디스크 접근을 켬 → 재시작 없이 10초 안에 감시 시작.
- [ ] **Step 3:** Finder에서 png 1개 → 주민이 미술 건물로 배달. 폴더(파일 30개) → 묶음 포함 배달, 점수 반영. 같은 파일을 되돌려 놓았다 다시 버림 → 점수 늘지 않음. 다른 창으로 마을을 가린 채 3개 버린 뒤 창을 치우면 장면 재생.
- [ ] **Step 4:** 앱 종료 후 재실행 → 점수·레벨 유지. `~/Library/Application Support/DesktopVillage/state.json`에서 버린 파일 이름 검색 → 없음.
- [ ] **Step 5:** commit `feat: trash watching, observer mode and game wiring`

### Task 13: 메뉴 막대 · 설정 · 도감 · 첫 실행 안내 · 문자열

**Files:**
- Create: `Sources/VillageCore/L10n.swift`, `Tests/VillageCoreTests/L10nTests.swift`, `Sources/VillageApp/UI/StatusMenu.swift`, `Sources/VillageApp/UI/SettingsView.swift`, `Sources/VillageApp/UI/RelicBookView.swift`, `Sources/VillageApp/UI/OnboardingView.swift`
- Modify: `AppDelegate.swift`, `GameController.swift`

**Interfaces:**
- Consumes: `GameController`, `AppSettings`, `RelicCatalog`, `Progression`, `Category`, `SkyPhase`, `DockPlacement`
- Produces:
  - `public enum L10n { static var language: Language /* .ko 기본, Locale.preferredLanguages 첫 값이 en*이면 .en */; static func t(_ key: Key) -> String; enum Key: String, CaseIterable { … } }` + `Category`·`SkyPhase`·`DockPlacement`·`RelicGrade`의 `localizedName`. 분야 이름 ko: 미술 연구, 역사 연구, 음악 연구, 기술 연구, 교역 연구, 신비 연구. 마을 단계 이름 8개(ko): 야영지, 작은 마을, 마을, 큰 마을, 읍내, 도시, 큰 도시, 수도.
  - 메뉴 막대(`NSStatusItem`, 아이콘은 SF Symbol `house.lodge`): 현황(마을 단계 이름·Lv, 다음 단계까지 남은 점수 — 원정 대기 중이면 "원정대가 길을 찾는 중", 분야별 점수와 건물 Lv, 구경 모드면 "권한을 켜면 마을이 자라요" + 안내 열기), 유물 도감…, 설정…, 업데이트 확인…, 종료.
  - 설정 창(SwiftUI, `NSHostingController`): Dock 위치(자동/Dock 위/화면 맨 아래), 하늘(자동/새벽/낮/노을/밤 고정), 화면별 표시(연결된 화면 목록 × 마을/하늘만/끄기), 일시정지, 로그인 시 실행(`SMAppService.mainApp`), "원래 배경화면으로 되돌리기"(Task 14 연결), 권한 상태와 안내 다시 보기. 변경 즉시 저장·반영.
  - 도감 창: 30칸 격자, 찾은 유물은 등급 색 테두리·이름·설명, 못 찾은 유물은 "???"와 등급만.
  - 첫 실행 안내(`onboardingShown == false`일 때 1회): 무엇을 보는지(휴지통에 들어온 파일의 종류·크기·날짜), 무엇을 안 보는지(파일 내용, 파일 이름 저장 안 함, 인터넷 전송 없음), "시스템 설정 열기" 버튼, "나중에"(구경 모드로 시작).

- [ ] **Step 1: 실패하는 테스트** `L10nTests`: 모든 `Key`가 ko·en 모두 비어 있지 않음; 모든 `Category`/`SkyPhase`/`DockPlacement`/`RelicGrade` 이름이 두 언어 모두 존재; 마을 단계 이름이 정확히 8개.
- [ ] **Step 2:** `swift test --filter L10nTests` → FAIL → 구현 → PASS
- [ ] **Step 3:** UI 구현 후 번들 실행해 확인: 첫 실행 안내 1회만 표시, 설정의 각 항목이 즉시 반영(Dock 위치 바꾸면 땅 높이, 하늘 고정, 외장 모니터 하늘만), 도감에 찾은 유물 표시, 시스템 언어를 English로 두면 영어로 표시.
- [ ] **Step 4:** commit `feat: menu bar, settings, relic book and onboarding`

### Task 14: 시스템 배경화면 맞추기

**Files:**
- Create: `Sources/VillageCore/Snapshot.swift`, `Tests/VillageCoreTests/SnapshotTests.swift`, `Sources/VillageApp/Wallpaper/WallpaperManager.swift`
- Modify: `GameController.swift`, `SettingsView.swift`

**Interfaces:**
- Produces:
  - `public enum SnapshotReason: Equatable { case launch, villageLevelUp, buildingLevelUp, relicPlaced, skyPhaseChanged, settingsChanged }`
  - `public struct SnapshotPolicy { init(maxPerHour: Int = 4, minSpacing: TimeInterval = 60); mutating func shouldRefresh(_ r: SnapshotReason, now: Date) -> Bool }` — `launch`·`settingsChanged`는 항상 true(간격 제한만 적용 안 함), 나머지는 최근 1시간 4회 미만이고 직전 갱신 후 60초 이상일 때. 거절된 요청은 `pending`으로 남기고, `mutating func duePending(now: Date) -> Bool`이 허용 시점이 되면 한 번 true를 돌려주며 pending을 지운다(호출자는 1분 타이머로 확인).
  - `public enum WallpaperRestorability { static func isRestorable(_ url: URL?) -> Bool }` (VillageCore, Snapshot.swift) — nil, `/System/Library/CoreServices/DefaultDesktop.heic`, `/System/Library/Wallpapers/` 아래, 확장자 `madesktop` → false(움직이는/확장 제공 배경화면의 대체 경로), 그 외 실제 파일 → true.
  - `final class WallpaperManager { func recordOriginalsIfNeeded(settings: inout AppSettings); func apply(snapshot: CGImage, screen: NSScreen); func restoreOriginals(settings: AppSettings) -> [String] /* 복원 못 한 화면 key */; static func openWallpaperSettings() }` — 스냅샷은 `VillageView.snapshot()` → PNG를 `Application Support/DesktopVillage/Wallpapers/<displayKey>-<a|b>.png`에 번갈아 저장(같은 URL 재사용 시 macOS 캐시 문제 회피) 후 `setDesktopImageURL(_:for:options:)`(`.imageScaling: scaleAxesIndependently` 아님, `scaleProportionallyUpOrDown`). 원래 배경화면은 화면별로 최초 1회만 기록. 마을을 띄우지 않는(off) 화면은 건드리지 않는다. 복원: `isRestorable`이면 `setDesktopImageURL`로 되돌리고, 아니면 건드리지 않고 그 화면 key를 돌려주며, 호출자는 "직접 다시 골라 주세요" 안내 후 `openWallpaperSettings()`(`x-apple.systempreferences:com.apple.Wallpaper-Settings.extension`). 처음 동기화를 시작하기 전, 기록한 원래 배경화면 중 복원 불가가 있으면 첫 실행 안내(Task 13 화면에 단계 추가)에서 "지금 배경화면은 되돌릴 때 직접 다시 골라야 해요"를 알리고 동기화 켜기/끄기를 고르게 한다(끄기 → `wallpaperSync = false`).

- [ ] **Step 1: 실패하는 테스트** `SnapshotTests`: `restorability`(nil·DefaultDesktop.heic·`/System/Library/Wallpapers/x.heic`·`a.madesktop` → false, `/Users/x/Pictures/a.jpg` → true); 레벨업 5번을 61초 간격으로 → 4번만 true; 30초 간격 2번 → 두 번째 false, 그 직후 `duePending` false, 61초 뒤 `duePending` true 그다음 false; `launch`는 제한과 무관하게 true.
- [ ] **Step 2:** `swift test --filter SnapshotTests` → FAIL → 구현 → PASS
- [ ] **Step 3:** 번들 실행 확인: 실행 직후 Mission Control·잠금 화면에 마을 이미지; 레벨업 뒤 갱신; 앱 종료 후에도 마을 이미지 유지; 설정 "원래 배경화면으로 되돌리기" → 원래 배경화면 복원(움직이는 배경화면이었다면 안내 + 배경화면 설정 화면 열림) 및 이후 스냅샷 중지(설정에서 다시 켜기 전까지). **이 단계는 사용자의 실제 배경화면을 바꾸므로 컨트롤러가 사용자와 함께 진행한다.** Task 2 결과에서 Space별 적용에 한계가 있었다면 그 한계를 `docs/spike-findings.md`에 적고 현재 Space 기준으로 둔다.
- [ ] **Step 4:** commit `feat: system wallpaper snapshots and restore`

### Task 15: 업데이트 연결 · 출시 준비 문서 · 최종 확인

**Files:**
- Create: `Sources/VillageApp/Updates/Updater.swift`, `docs/release.md`
- Modify: `Resources/Info.plist`, `StatusMenu.swift`

**Interfaces:**
- Produces: `final class Updater { func checkForUpdates() }` — `SPUStandardUpdaterController`. Info.plist `SUFeedURL` = `$(DV_FEED_URL)`(bundle.sh가 환경변수로 치환, 기본 빈 값), `SUPublicEDKey` = `$(DV_SPARKLE_KEY)`, `SUEnableAutomaticChecks` = 피드가 비어 있으면 false. 피드가 비어 있으면 메뉴의 "업데이트 확인…"은 비활성.

- [ ] **Step 1:** 구현. 피드 URL이 비어 있는 개발 빌드에서 네트워크 요청이 0건인지 `nettop -p <pid> -l 1`로 확인.
- [ ] **Step 2:** `docs/release.md` 작성: Developer ID 서명(`DV_SIGN_IDENTITY="Developer ID Application: …"`), `xcrun notarytool submit … --wait` + `xcrun stapler staple`, DMG 만들기(`hdiutil create`), Sparkle `generate_keys`/`generate_appcast`, appcast·DMG를 GitHub Releases에 올리는 절차, 새 지역 추가 시 `RegionCatalog.shipped`에 추가하고 아트를 넣는 절차.
- [ ] **Step 3: 최종 확인 (전체)** `swift test` 전부 PASS. 번들 실행 상태로: 권한 켜기 → png·pdf·m4a·js·dmg·xyz 각 1개 버리기 → 여섯 분야 건물 등장; 1GB 파일과 0바이트 파일 버려 유물 판정 동작(확률이므로 여러 번) 확인; 30분간 그대로 두고 평균 CPU < 2%, RSS < 150MB(보일 때), 가려졌을 때 ≈0%; 재부팅 후 로그인 시 자동 실행.
- [ ] **Step 4:** commit `feat: sparkle updater wiring and release docs`
