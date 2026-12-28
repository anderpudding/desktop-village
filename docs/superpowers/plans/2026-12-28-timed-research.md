# 시간이 걸리는 연구 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 파일을 버리면 분야별 연구가 시작되고, 10분~2시간 뒤 연구가 끝날 때 점수와 유물이 마을에 반영된다.

**Architecture:** 진행 중인 연구(`Study`)를 `Village` 안에 분야마다 하나씩 저장한다. `Game.apply`는 연구를 시작하거나 합치기만 하고, 새 `Game.completeStudies(now:)`가 끝난 연구의 점수와 유물을 반영한다. 남은 시간은 저장한 시각에서 계산하고, 완료 확인은 이미 5초마다 도는 타이머에 얹는다.

**Tech Stack:** Swift 6 툴체인, SwiftPM, AppKit, Core Animation, SwiftUI(메뉴), Swift Testing

**Spec:** `docs/superpowers/specs/2026-12-28-timed-research-design.md` (승인됨). 실행자는 이 계획과 함께 읽는다.

## Global Constraints

- 연구 시간(분) = `min(120, 10 + 4 × (파일 수 − 1))`. 새 마을의 첫 정리는 파일 수와 상관없이 1분.
- 점수, 단계 문턱값, 하루 체감 감소, 유물의 조건과 확률은 바꾸지 않는다.
- 수령 버튼, 대기열 화면, 시간 단축, 완료 알림을 넣지 않는다. 유물이 기다린다는 힌트도 주지 않는다.
- 저장 파일에 버린 파일의 이름, 크기, 날짜, 해시를 넣지 않는다.
- `SaveStore.currentSchemaVersion`은 1로 유지한다.
- 새 타이머와 새 그림을 만들지 않는다. 보이는 동안 평균 CPU 2% 미만.
- 사용자에게 보이는 문구는 모두 `L10n`을 거치고 한국어와 영어를 함께 넣는다.
- 개발용 스위치는 `#if !DV_RELEASE` 안에만 둔다.
- 코드 주석은 주변 코드처럼 영어로, 이유만 짧게 쓴다.
- `.vscode/`는 커밋하지 않는다.

## Review Focus

1. **연구 중에 앱이 강제 종료됨**: 종료 처리를 거치지 않아도 연구가 디스크에 남아 있다. → Task 3
2. **저장 파일의 `studies`만 읽을 수 없음** (다른 버전의 분야 이름 등): 진행 중인 연구만 버리고 마을은 살린다. 마을 전체를 "망가진 파일"로 치우면 안 된다. → Task 1
3. **연구가 끝난 바로 그때 같은 분야를 또 버림**: 먼저 완료하고 새 연구를 시작한다. 점수를 잃거나 두 번 받지 않는다. → Task 3
4. **연구 중에 활성 마을이 새 지역으로 바뀜**: 이전 마을의 연구가 그 마을에서 끝난다. → Task 3
5. **화면이 가려진 동안 연구가 시작되거나 끝남**: 다시 보일 때 표시가 실제 연구와 맞고, 켜진 채 남지 않는다. → Task 5

---

## 파일 구조

| 파일 | 할 일 |
|---|---|
| `Sources/VillageCore/Study.swift` (새로) | `Study`, `ResearchTime`: 연구 하나의 데이터와 시간 계산 |
| `Sources/VillageCore/Progression.swift` | `Scoring.Tier`: 점수 구간 |
| `Sources/VillageCore/Relics.swift` | 당첨된 유물이 어느 분야에서 나왔는지 |
| `Sources/VillageCore/Game.swift` | 연구 시작, 합치기, 완료 |
| `Sources/VillageCore/GameKeeper.swift`, `Sources/VillageApp/GameController.swift` | 저장과 완료 시점 |
| `Sources/VillageCore/VillageStatus.swift`, `L10n.swift` | 메뉴의 남은 시간 |
| `Sources/VillageApp/Scene/StudySigns.swift` (새로) | 어느 분야의 연구 표시를 켜고 끌지 |
| `Sources/VillageApp/Scene/VillageScene.swift`, `ResidentWindowWarmth.swift`, `Sources/VillageCore/Layout.swift` | 반짝임, 창문 빛 |

시작하기 전에: `main`에서 브랜치 `feat/timed-research`를 만들고, 스펙과 이 계획을 `docs: design and plan for timed research`로 커밋한다.

---

### Task 1: 연구 하나의 데이터와 시간

**Files:**
- Create: `Sources/VillageCore/Study.swift`
- Modify: `Sources/VillageCore/Progression.swift` (`Scoring`), `Sources/VillageCore/Game.swift` (`Village`)
- Test: `Tests/VillageCoreTests/StudyTests.swift`, `Tests/VillageCoreTests/GameTests.swift`

**Interfaces — Produces:**

```swift
extension Scoring {
    public enum Tier: CaseIterable, Sendable { case full, reduced, minimal; public var weight: Double }  // 1, 0.3, 0.1
    public static func tier(forNthFileOfDay n: Int) -> Tier      // weight(forNthFileOfDay:) now uses this
}
public enum ResearchTime {
    public static let firstTidy: TimeInterval = 60
    public static func duration(files: Int) -> TimeInterval      // fewer than 1 counts as 1
}
public struct Study: Codable, Equatable, Sendable {
    public var startedAt: Date
    public var full: Int, reduced: Int, minimal: Int             // files per tier
    public var fixedDuration: TimeInterval?                      // first tidy-up, or the development switch
    public var relics: [String]
    public init(startedAt: Date, fixedDuration: TimeInterval? = nil)   // no files, no relics
    public mutating func add(_ tier: Scoring.Tier)
    public var fileCount: Int { get }
    public var weights: [Double] { get }                         // one per file, largest first
    public var duration: TimeInterval { get }                    // fixedDuration ?? ResearchTime.duration(files:)
    public var endsAt: Date { get }
}
// Village
public var studies: [Category: Study]                            // init parameter `studies: = [:]`, last
```

- [ ] **Step 1: 실패하는 테스트 쓰기** (`StudyTests.swift`)

```swift
@Test(arguments: [(0, 10), (1, 10), (5, 26), (10, 46), (28, 118), (29, 120), (1000, 120)])
func researchTime(files: Int, minutes: Int) {
    #expect(ResearchTime.duration(files: files) == Double(minutes) * 60)
}

@Test func aStudyAddsUpItsFiles() {
    let start = Date(timeIntervalSince1970: 1_800_000_000)
    var study = Study(startedAt: start)
    for tier in [Scoring.Tier.minimal, .full, .reduced, .full] { study.add(tier) }
    #expect(study.fileCount == 4)
    #expect(study.weights == [1, 1, 0.3, 0.1])
    #expect(study.endsAt == start.addingTimeInterval(22 * 60))
    study.fixedDuration = 60
    #expect(study.endsAt == start.addingTimeInterval(60))
}
```

`GameTests.swift`에 더한다:

```swift
@Test func studiesSurviveASave() throws {
    var state = GameState.fresh()
    var study = Study(startedAt: wed, fixedDuration: 60)
    study.add(.full)
    study.relics = ["empty_box"]
    state.villages[0].studies[.art] = study
    let data = try JSONEncoder().encode(state)
    #expect(try JSONDecoder().decode(GameState.self, from: data) == state)
}

@Test func unreadableStudiesDoNotCostTheVillage() throws {
    let id = UUID().uuidString
    let json = """
    {"schemaVersion":1,"activeVillageID":"\(id)","villages":[{"id":"\(id)","points":{"art":42},\
    "studies":{"alchemy":{"startedAt":"soon"}}}]}
    """
    let state = try JSONDecoder().decode(GameState.self, from: Data(json.utf8))
    #expect(state.villages[0].points[.art] == 42)
    #expect(state.villages[0].studies.isEmpty)
}
```

기존 `decodeToleratesMissingOptionalKeys`에 `#expect(s.villages[0].studies.isEmpty)`를 더한다.

- [ ] **Step 2: 실패 확인.** `swift test --filter "StudyTests|GameTests|researchTime|aStudyAddsUpItsFiles"` → `Study`를 찾을 수 없다는 컴파일 오류
- [ ] **Step 3: 구현.** 위 인터페이스대로 쓴다. `Village`의 디코딩에서 `studies`는 `(try? c.decodeIfPresent(...)) ?? [:]`에 해당하게 처리해, 없거나 읽을 수 없으면 빈 값이 되게 한다.
- [ ] **Step 4: 통과 확인.** `swift test` → 모두 통과
- [ ] **Step 5: 커밋.** `feat: a study and how long it takes`

---

### Task 2: 유물이 나온 분야

**Files:**
- Modify: `Sources/VillageCore/Relics.swift` (`RelicRoller`), `Sources/VillageCore/Game.swift` (호출하는 곳)
- Test: `Tests/VillageCoreTests/RelicTests.swift`

**Interfaces — Produces:**

```swift
public struct RelicFind: Equatable, Sendable {
    public var id: String
    public var category: Category      // whose study brings it to light
}
// RelicRoller.roll(batch:alreadyFound:calendar:rng:) -> RelicFind?   (was [String])
```

- [ ] **Step 1: 테스트 고치고 더하기.** 기존 기대값 `["x"]`는 `?.id == "x"`로, `[]`와 `.isEmpty`는 `== nil`로 바꾼다. `rollerNeverReturnsGrantedOnly`는 `?.id != "expedition_supplies"`로 바꾼다. 더할 테스트:

```swift
@Test func aRelicBelongsToTheFileThatHeldIt() {
    var rng = AlwaysZero()
    let batch = DeletionBatch(items: [item(category: .art), item(category: .art), item(size: 0, category: .mystic)],
                              startedAt: wed)
    #expect(RelicRoller.roll(batch: batch, alreadyFound: [], calendar: seoul(), rng: &rng)
            == RelicFind(id: "empty_box", category: .mystic))
}

@Test func aRelicOfTheWholeBatchGoesToTheLargestCategory() {
    func find(_ tech: Int, _ art: Int) -> RelicFind? {
        var rng = AlwaysZero()
        let files = Array(repeating: item(category: .tech), count: tech) + Array(repeating: item(category: .art), count: art)
        return RelicRoller.roll(batch: DeletionBatch(items: files, startedAt: wed), alreadyFound: [],
                                calendar: seoul(), rng: &rng)
    }
    #expect(find(61, 60) == RelicFind(id: "great_cleanup", category: .tech))
    #expect(find(60, 60) == RelicFind(id: "great_cleanup", category: .art))   // a tie: declaration order
}
```

`item(...)`의 인자 이름과 순서는 파일에 있는 도우미에 맞춘다.

- [ ] **Step 2: 실패 확인.** `swift test --filter RelicTests` → 컴파일 오류
- [ ] **Step 3: 구현.** 확률을 뽑는 순서와 횟수는 그대로 두고, 당첨된 `RelicContext`의 `item?.category`를 함께 기억한다. 묶음 전체의 당첨이면 파일이 가장 많은 분야(같으면 `Category.allCases` 순서)를 쓴다. `Game.apply`는 지금처럼 바로 반영하되 `RelicFind?`를 받게만 고친다.
- [ ] **Step 4: 통과 확인.** `swift test` → 모두 통과
- [ ] **Step 5: 커밋.** `refactor: relics know which kind of file held them`

---

### Task 3: 연구를 시작하고, 합치고, 끝내기

이 작업이 끝나면 앱에서 실제로 시간이 걸린다. `Game`의 동작이 바뀌면 `GameKeeper`와 `GameController`도 함께 바뀌어야 하므로 한 작업으로 묶는다.

**Files:**
- Modify: `Sources/VillageCore/Game.swift`, `Sources/VillageCore/GameKeeper.swift`, `Sources/VillageApp/GameController.swift`
- Create: `Tests/VillageCoreTests/Finishing.swift` (테스트 도우미), `Tests/VillageCoreTests/TimedResearchTests.swift`
- Test: `GameTests.swift`, `GameKeeperTests.swift`, `PersistenceTests.swift`

**Interfaces**
- Consumes: Task 1의 `Study`, `ResearchTime`, `Scoring.tier`, `Village.studies`; Task 2의 `RelicFind`
- Produces:

```swift
// Game
public mutating func apply(_ batch: DeletionBatch, now: Date, calendar: Calendar,
                           rng: inout some RandomNumberGenerator) -> [GameEvent]   // events of studies that were due
public mutating func completeStudies(now: Date) -> [GameEvent]
// GameState
public func hasDueStudy(now: Date) -> Bool        // also true when a start lies in the future
// GameKeeper
public func apply(_ batch: DeletionBatch, now: Date, calendar: Calendar, then: @escaping @Sendable (Outcome) -> Void)
public func completeStudies(now: Date, then: @escaping @Sendable (Outcome) -> Void)
public func startup(now: Date, available: [RegionID]) -> Outcome    // replaces checkExpedition(available:)
public func finish(_ batch: DeletionBatch?, now: Date, calendar: Calendar) -> GameState
```

- [ ] **Step 1: 테스트 도우미 쓰기** (`Finishing.swift`)

```swift
extension Game {
    /// Throws the batch away and lets every study run its course.
    mutating func applyAndFinish(_ batch: DeletionBatch, calendar: Calendar,
                                 rng: inout some RandomNumberGenerator) -> [GameEvent] {
        apply(batch, now: batch.startedAt, calendar: calendar, rng: &rng)
            + completeStudies(now: batch.startedAt.addingTimeInterval(7200))
    }
}
```

- [ ] **Step 2: 실패하는 새 테스트 쓰기** (`TimedResearchTests.swift`)

`GameTests.swift` 위쪽의 `seoul`, `date`, `items`, `wed`, `batch` 도우미와 같은 것을 이 파일에도 `private`로 둔다. `later(_ minutes: Double)`은 `wed`에서 그만큼 지난 때다. `started()`는 `points[.trade] = 1`인 마을을 가진 `Game`이고(첫 정리가 아님), `throwAway(_ game: inout Game, _ batch: DeletionBatch, at: Date) -> [GameEvent]`은 `SeededRNG(seed: 1)`로 `apply`를 부른다.

```swift
@Test func pointsArriveOnceWhenTheStudyEnds() {
    var g = started()
    let id = g.state.activeVillageID
    #expect(throwAway(&g, batch(3, .art), at: wed).isEmpty)             // 18 minutes
    #expect(g.state.villages[0].points[.art] == nil)
    #expect(!g.state.hasDueStudy(now: later(17.9)))
    #expect(g.completeStudies(now: later(17.9)).isEmpty)
    #expect(g.state.hasDueStudy(now: later(18)))
    let events = g.completeStudies(now: later(18))
    #expect(events.contains(.researched(village: id, category: .art, amount: 3)))
    #expect(events.contains(.buildingLevelUp(village: id, category: .art, level: 1)))
    #expect(g.state.villages[0].points[.art] == 3)
    #expect(g.state.villages[0].studies.isEmpty)
    #expect(g.completeStudies(now: later(19)).isEmpty)
}

@Test func moreFilesJoinTheStudyUnderWay() {
    var g = started()
    _ = throwAway(&g, batch(1, .art), at: wed)
    _ = throwAway(&g, batch(1, .art), at: later(9))
    #expect(g.state.villages[0].studies[.art]?.endsAt == later(14))
    _ = throwAway(&g, batch(100, .art), at: later(13))
    #expect(g.state.villages[0].studies[.art]?.endsAt == later(120))    // never past two hours from the start
}

@Test func filesThrownAwayAsAStudyEndsBeginANewOne() {
    var g = started()
    _ = throwAway(&g, batch(1, .art), at: wed)
    let events = throwAway(&g, batch(1, .art), at: later(10))
    #expect(events.contains(.researched(village: g.state.activeVillageID, category: .art, amount: 1)))
    #expect(g.state.villages[0].points[.art] == 1)
    #expect(g.state.villages[0].studies[.art]?.startedAt == later(10))
    #expect(g.state.villages[0].studies[.art]?.fileCount == 1)
}

@Test func theFirstTidyUpTakesAMinute() {
    var g = Game(state: .fresh())
    _ = throwAway(&g, DeletionBatch(items: items(3, .art) + items(40, .tech), startedAt: wed), at: wed)
    _ = throwAway(&g, batch(5, .art), at: wed.addingTimeInterval(30))
    _ = throwAway(&g, batch(1, .music), at: wed.addingTimeInterval(30))
    let studies = g.state.villages[0].studies
    #expect(studies[.art]?.endsAt == later(1))
    #expect(studies[.tech]?.endsAt == later(1))
    #expect(studies[.music]?.duration == 600)                           // no longer the first
    _ = g.completeStudies(now: later(1))
    _ = throwAway(&g, batch(1, .art), at: later(2))
    #expect(g.state.villages[0].studies[.art]?.duration == 600)
}

@Test func theDayOfThrowingAwayCounts() {
    let night = date(2026, 3, 11, 23)
    var g = started()
    _ = throwAway(&g, batch(40, .art, at: night), at: night)            // ends at 1 in the morning
    _ = g.completeStudies(now: night.addingTimeInterval(7200))
    #expect(abs((g.state.villages[0].points[.art] ?? 0) - 33) < 1e-6)
    #expect(g.state.daily == DailyCounter(day: "2026-03-11", count: 40))
}

@Test func studiesThatEndedMeanwhileCountInTheOrderTheyEnded() {
    var g = started()
    g.state.villages[0].points = [:]                                    // so that 5 points are the next level
    var long = Study(startedAt: wed), short = Study(startedAt: wed)
    for _ in 0..<10 { long.add(.full) }
    for _ in 0..<5 { short.add(.full) }
    g.state.villages[0].studies = [.art: long, .tech: short]
    _ = g.completeStudies(now: later(600))
    #expect(g.state.villages[0].landmarkHistory == [.tech])
}

@Test func aRelicWaitsForItsStudyAndIsNotFoundTwice() {
    let empty = DeletedItem(category: .mystic, ext: "xyz", sizeBytes: 0, isDirectory: false,
                            createdAt: nil, modifiedAt: nil, nameFlags: none, identity: 1)
    struct AlwaysZero: RandomNumberGenerator { mutating func next() -> UInt64 { 0 } }
    var rng = AlwaysZero()
    var g = started()
    for minute in [0.0, 1] {
        _ = g.apply(DeletionBatch(items: [empty], startedAt: later(minute)), now: later(minute), calendar: seoul(), rng: &rng)
    }
    #expect(g.state.foundRelics.isEmpty)
    #expect(g.state.villages[0].studies[.mystic]?.relics == ["empty_box"])
    let events = g.completeStudies(now: later(14))
    #expect(events.filter { $0 == .relicFound(id: "empty_box", village: g.state.activeVillageID) }.count == 1)
    #expect(g.state.foundRelics == ["empty_box"])
    #expect(g.state.villages[0].placedRelics == ["empty_box"])
}

@Test func aClockSetBackStartsTheWaitAgain() {
    var g = started()
    _ = throwAway(&g, batch(1, .art), at: wed)
    let earlier = wed.addingTimeInterval(-86_400)
    #expect(g.state.hasDueStudy(now: earlier))
    #expect(g.completeStudies(now: earlier).isEmpty)
    #expect(g.state.villages[0].studies[.art]?.startedAt == earlier)
    #expect(!g.completeStudies(now: earlier.addingTimeInterval(600)).isEmpty)
}

@Test func aVillageLeftBehindStillFinishesItsStudies() {
    var g = started()
    let old = g.state.activeVillageID
    _ = throwAway(&g, batch(1, .art), at: wed)
    let new = Village(region: .snowpeak)
    g.state.villages.append(new)
    g.state.activeVillageID = new.id
    let events = g.completeStudies(now: later(10))
    #expect(events.contains(.researched(village: old, category: .art, amount: 1)))
    #expect(g.state.villages[0].points[.art] == 1)
    #expect(g.state.villages[1].points.isEmpty)
}
```

- [ ] **Step 3: 기존 테스트 옮기기**
  - `GameTests.swift`: 모든 `apply(` 호출을 `applyAndFinish(`로 바꾼다. 기대값은 아래 하나만 바뀐다.
  - `aTieAtTheEndOfABatchKeepsTheEarlierLeader`: 함께 끝난 연구는 `Category.allCases` 순서로 반영되므로 `leader == .art`, `landmarkHistory == [.art]`가 된다. 이름도 `studiesThatEndTogetherCountInDeclarationOrder`로 바꾼다.
  - `PersistenceTests.swift`: `playedState()`는 `applyAndFinish`를 쓴다. `noFileNamesPersisted`는 `apply(..., now: fixedNow, ...)`를 써서 **연구가 진행 중인 채로** 저장하고, `state.json`에 `studies`가 있으며 `sizeBytes`, `createdAt`, `modifiedAt`, `identity`가 없는지도 확인한다.
  - `GameKeeperTests.swift`: `apply` 뒤에 점수를 보던 테스트는 `completeStudies(now: noon + 7200)`의 결과를 본다. `expeditionLeavesAtStartup`은 `startup(now: noon, available:)`을 쓴다. `finish`에는 `now: noon`을 넘긴다. `settingsAreSavedAndRetried`와 `finishScoresTheLastBatchBeforeReturning`은 점수 대신 `studies[.tech]?.fileCount`(각각 1, 3)를 확인한다. 더할 테스트:

```swift
/// The app may be killed, so nothing may wait for quitting.
@Test func aStudyIsOnDiskAsSoonAsItBegins() async {
    defer { clean() }
    _ = await apply(batch(3), to: keeper())
    #expect(store.loadGame().villages[0].studies[.tech]?.fileCount == 3)
}

@Test func startupFinishesWhatEndedWhileTheAppWasOff() async {
    defer { clean() }
    _ = await apply(batch(3), to: keeper())
    let out = keeper(store.loadGame()).startup(now: noon.addingTimeInterval(86_400), available: [.meadow])
    #expect(out.state.villages[0].points[.tech] == 3)
    #expect(store.loadGame() == out.state)
}
```

- [ ] **Step 4: 실패 확인.** `swift test` → `apply(now:)`가 없다는 컴파일 오류
- [ ] **Step 5: `Game` 구현**
  - `apply` 순서: ① `completeStudies(now:)` ② 활성 마을의 `totalPoints == 0 && studies.isEmpty`면 첫 정리로 본다(묶음 전체에 한 번만 판단) ③ 파일마다 `daily.next`와 `Scoring.tier`로 구간을 정해 그 분야의 연구에 `add`. 연구가 없으면 `Study(startedAt: now, fixedDuration: 첫 정리면 ResearchTime.firstTidy)`로 만든다 ④ 유물을 뽑아 `RelicFind.category`의 연구에 넣는다. `alreadyFound`는 `foundRelics`와 모든 마을의 `studies`에 든 유물을 합친 것이다.
  - `completeStudies` 순서: ① 모든 마을에서 `startedAt > now`인 연구는 `startedAt = now`로 바꾼다 ② `endsAt <= now`인 연구를 모든 마을에서 모아 `(endsAt, Category.allCases 순서)`로 정렬한다 ③ 하나씩 `studies`에서 빼고, 지금 `apply`에 있는 파일별 점수·1등·단계 상승 코드에 `study.weights`를 차례로 넣는다 ④ 아직 찾지 않은 유물을 그 마을에 놓는다 ⑤ 하나라도 끝났으면 마지막에 `checkExpedition(available: RegionCatalog.shipped)`를 한 번 부른다.
  - 연구 하나의 이벤트 순서는 지금과 같다: `researched`, `buildingLevelUp`, `villageLevelUp`, `relicFound`.
- [ ] **Step 6: `GameKeeper`와 `GameController` 구현**
  - `GameKeeper.completeStudies`와 `startup`은 상태가 실제로 바뀌었을 때만 저장한다. `startup`은 `completeStudies(now:)` 다음에 `checkExpedition(available:)`을 부른다.
  - `GameController.startup()`은 `keeper.startup(now: Date(), available: RegionCatalog.shipped)`를 쓴다. 저장을 읽는 곳에서 완료하면 안 된다. `AppWindows`가 "새 유물"의 기준을 만든 뒤여야 하기 때문이다.
  - `accessTimer`가 울릴 때마다 `checkAccess()` 다음에 `state.hasDueStudy(now: Date())`를 보고, 참이면 `keeper.completeStudies`를 부른 뒤 지금의 `flush()`처럼 메인 큐에서 `show`한다. 일시정지나 권한과 상관없이 확인한다.
- [ ] **Step 7: 통과 확인.** `swift test` → 모두 통과. `swift build` → 경고 없음
- [ ] **Step 8: 커밋.** `feat: research takes time`

---

### Task 4: 메뉴에 남은 시간 보여 주기

**Files:**
- Modify: `Sources/VillageCore/VillageStatus.swift`, `Sources/VillageCore/L10n.swift`, `Sources/VillageApp/UI/UISnapshots.swift`
- Test: `Tests/VillageCoreTests/VillageStatusTests.swift`

**Interfaces**
- Consumes: `Village.studies`, `Study.endsAt`, `Study.duration`
- Produces: `VillageStatus.init(_ state: GameState, now: Date = Date(), in language: Language = L10n.language)`, `static func studying(_ left: TimeInterval, in: Language) -> String`

문구 (`L10n.Key`):

| Key | 한국어 | 영어 |
|---|---|---|
| `studyingSoon` | `연구 중 · 곧 끝나요` | `Studying · almost done` |
| `studyingMinutes` | `연구 중 · 약 %@분 남음` | `Studying · about %@ min left` |
| `studyingHours` | `연구 중 · 약 %@시간 남음` | `Studying · about %@ hr left` |
| `studyingHoursMinutes` | `연구 중 · 약 %1$@시간 %2$@분 남음` | `Studying · about %1$@ hr %2$@ min left` |

- [ ] **Step 1: 실패하는 테스트 쓰기**

```swift
@Test(arguments: [
    (-5.0, "연구 중 · 곧 끝나요", "Studying · almost done"),
    (60, "연구 중 · 곧 끝나요", "Studying · almost done"),
    (61, "연구 중 · 약 2분 남음", "Studying · about 2 min left"),
    (3540, "연구 중 · 약 59분 남음", "Studying · about 59 min left"),
    (3541, "연구 중 · 약 1시간 남음", "Studying · about 1 hr left"),
    (4800, "연구 중 · 약 1시간 20분 남음", "Studying · about 1 hr 20 min left"),
    (7200, "연구 중 · 약 2시간 남음", "Studying · about 2 hr left"),
])
func timeLeft(seconds: Double, ko: String, en: String) {
    #expect(VillageStatus.studying(seconds, in: .ko) == ko)
    #expect(VillageStatus.studying(seconds, in: .en) == en)
}

@Test func aStudyShowsItsTimeInPlaceOfTheNextLevel() {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    var s = state([.art: 42, .history: 21])
    var study = Study(startedAt: now)
    study.add(.full)
    s.villages[0].studies[.art] = study
    let status = VillageStatus(s, now: now, in: .ko)
    #expect(status.research[0].points == "42점")
    #expect(status.research[0].next == "연구 중 · 약 10분 남음")
    #expect(status.research[1].next == "다음 Lv까지 9점")
    // Until the start is moved, a clock set back must not promise more than the study takes.
    #expect(VillageStatus(s, now: now.addingTimeInterval(-86_400), in: .ko).research[0].next == "연구 중 · 약 10분 남음")
}
```

- [ ] **Step 2: 실패 확인.** `swift test --filter VillageStatusTests` → 컴파일 오류
- [ ] **Step 3: 구현.** 연구 중인 분야는 `Research.next`에 `studying(min(endsAt − now, duration))`을 넣는다. 최고 단계인 분야도 같다. 분은 올림한다. `StatusMenu`는 메뉴를 열 때 이미 새로 만들므로 고치지 않는다. 접근성 문구도 `next`를 읽으므로 함께 바뀐다.
- [ ] **Step 4: 메뉴 확인용 상태 더하기.** `UISnapshots.dumpMenus()`에 `dump("two studies under way", …)`를 더한다. `midGame`에 미술 10개, 음악 1개짜리 연구를 지금 시작한 상태다.
- [ ] **Step 5: 통과 확인.** `swift test` → 모두 통과. `DV_UI_SNAPSHOT=<스크래치 폴더>/ui- swift run VillageApp` 출력에서 두 언어 모두 연구 중인 두 줄이 보이고, 유물 이야기는 없다.
- [ ] **Step 6: 커밋.** `feat: the menu says how long a study still takes`

---

### Task 5: 마을에 연구 표시하기

**Files:**
- Create: `Sources/VillageApp/Scene/StudySigns.swift`
- Modify: `Sources/VillageCore/Layout.swift`, `Sources/VillageApp/Scene/ResidentWindowWarmth.swift`, `Sources/VillageApp/Scene/VillageScene.swift`
- Test: `Tests/VillageAppTests/StudySignsTests.swift`, `Tests/VillageCoreTests/LayoutTests.swift`

**Interfaces — Produces:**

```swift
// VillageLayout: the index behind deliveryX, which now uses it
public static func deliveryIndex(for category: Category, leader: Category?, items: [PlacedItem]) -> Int?

/// Which categories show that they are being studied.
struct StudySigns {
    private(set) var showing: Set<Category>
    /// The studies of the village on screen, by when they began. Returns those that ended since the last call;
    /// none when `village` is another one than before.
    mutating func follow(village: UUID?, studies: [Category: Date]) -> [Category]
    /// Turns on the signs whose files are no longer on their way.
    mutating func light(inTransit: Set<Category>)
}

// ResidentWindowWarmth: what the existing advance(dt:residents:reducedMotion:) now calls
mutating func advance(dt: Double, occupied: Set<Int>, reducedMotion: Bool)

// VillageView, for tests
var studySignsInTown: Set<Category> { get }
var studyWindowWarmth: [Int: Double] { get }
var sparklesInTown: Int { get }
```

- [ ] **Step 1: 실패하는 테스트 쓰기** (`StudySignsTests.swift`)

```swift
private let a = UUID(), b = UUID(), t0 = Date(timeIntervalSince1970: 0), t1 = Date(timeIntervalSince1970: 600)

@Test func aSignWaitsForTheFilesAndThenStays() {
    var signs = StudySigns()
    #expect(signs.follow(village: a, studies: [.art: t0]).isEmpty)
    signs.light(inTransit: [.art])
    #expect(signs.showing.isEmpty)
    signs.light(inTransit: [])
    #expect(signs.showing == [.art])
    signs.light(inTransit: [.art])          // more files for the same study
    #expect(signs.showing == [.art])
}

@Test func aSignGoesOutWhenTheStudyEnds() {
    var signs = StudySigns()
    _ = signs.follow(village: a, studies: [.art: t0, .tech: t0])
    signs.light(inTransit: [])
    #expect(signs.follow(village: a, studies: [.tech: t0]) == [.art])
    #expect(signs.showing == [.tech])
    #expect(signs.follow(village: a, studies: [.tech: t1]) == [.tech])   // ended, and the next has begun
    #expect(signs.showing.isEmpty)
}

@Test func anotherVillageStartsAfresh() {
    var signs = StudySigns()
    _ = signs.follow(village: a, studies: [.art: t0])
    signs.light(inTransit: [])
    #expect(signs.follow(village: b, studies: [:]).isEmpty)
    #expect(signs.showing.isEmpty)
}
```

같은 파일에 `VillageView`를 쓰는 테스트를 둔다. `ResidentWindowWarmthTests.realVisitsDriveWarmth…`처럼 `VillageView(logicalSize: 640×400, pixelScale: 1, art: AtlasArt(), reduceAmbientMotion:, residentSeed: 17)`과 `Village.demo(level: 8, leader: .mystic)`(`placedRelics = []`)을 쓴다. 각 테스트가 확인할 것:

| 테스트 | 확인할 것 |
|---|---|
| `theSignComesOnOnceTheFileHasArrived` | 낮. `spawnDeletion([.art])` 뒤 미술 연구가 있는 마을을 `show`. `filesInTown`에 미술 파일이 있는 동안 `studySignsInTown`은 비어 있고, 0.1초씩 최대 3000번 `tick`하는 동안 파일이 사라진 다음 `[.art]`가 된다 |
| `aStudyThatEndedUnseenLeavesNoSign` | 연구 중인 마을을 `show`하고 `tick` 없이 연구가 없는 마을(같은 `id`)을 `show`한다. `tick` 뒤 `studySignsInTown`이 비어 있다 |
| `aFinishedStudyBurstsOnce` | 표시가 켜진 뒤 연구가 없는 같은 마을을 `show`하면 `sparklesInTown`이 늘고, 같은 마을을 다시 `show`해도 더 늘지 않는다 |
| `reducedMotionShowsNoRepeatingSparkles` | `reduceAmbientMotion`이 참이면, 연구 중에 60초를 `tick`해도 `sparklesInTown == 0` |
| `atNightTheStudyKeepsItsWindowsWarm` | 밤. 5초를 `tick`하면 `studyWindowWarmth`에서 미술 건물의 항목 번호가 1이다. 연구가 끝난 마을을 `show`하고 6초를 `tick`하면 비어 있다 |
| `theWallpaperDoesNotShowStudies` | 밤. 같은 씨앗의 뷰 두 개에 연구가 있는 마을과 없는 마을을 `show`하고 똑같이 5초 `tick`한 뒤, `picture(scale: 1)!.render()!`의 픽셀 데이터가 같다 |

`LayoutTests.swift`에는 `deliveryIndex`가 자기 건물, 없으면 1등 분야의 건물, 그것도 없으면 회관의 번호를 돌려주는지 확인하는 테스트 `filesGoToTheSamePlaceAsTheirStudy`를 더한다.

- [ ] **Step 2: 실패 확인.** `swift test --filter "StudySigns|LayoutTests"` → 컴파일 오류
- [ ] **Step 3: `StudySigns`, `deliveryIndex`, `advance(dt:occupied:reducedMotion:)` 구현.** `deliveryX`는 `deliveryIndex`를 쓰게 바꾼다. 기존 레이아웃과 창문 빛 테스트는 그대로 통과해야 한다.
- [ ] **Step 4: `VillageView`에 연결**
  - `show(village:…)`와 `showScenery`: `refresh()` **다음에** `follow`를 부르고, 끝난 분야마다 `burst(at: doors[c], color: Pal.category(c), count: 14)`를 터뜨린다. 그래야 새로 생긴 건물 자리에서 터진다.
  - `tick`: `sim`을 한 단계 움직인 뒤 `light(inTransit: sim.files의 분야들)`을 부른다. 화면이 가려진 동안에는 `tick`이 없으므로, 밀린 파일이 재생되기 전에 표시가 켜지지 않는다.
  - 반짝임: 켜진 분야마다 평균 3초(±30%)에 한 번, `doors[c]`에서 좌우 5픽셀 안, 높이 8~20에 `addSparkle(vx: 0, vy: 3, life: 0.9, color: Pal.category(c))`. `vx`가 0이어야 전체 프레임 속도로 그리지 않는다. 동작 줄이기가 켜져 있으면 만들지 않는다.
  - 창문 빛: 두 번째 `ResidentWindowWarmth`인 `studyWarmth`를 켜진 분야의 `deliveryIndex`로 움직인다. 주민용 값과 분야별로 더 큰 쪽을 `ambience.sprites`에 넘긴다. `windowWarmth`를 초기화하는 곳에서 함께 초기화한다.
  - `picture(scale:includeResidentWarmth:)`: 주민의 빛만 넣어 배경을 다시 만든다. `studyWarmth`는 넣지 않는다.
- [ ] **Step 5: 통과 확인.** `swift test` → 모두 통과
- [ ] **Step 6: 커밋.** `feat: a building shows that it is studying`

---

### Task 6: 빨리 보는 스위치, 문서, 직접 확인

**Files:**
- Modify: `Sources/VillageApp/Demo.swift`, `Sources/VillageApp/AppDelegate.swift`, `Sources/VillageApp/GameController.swift`, `Sources/VillageCore/GameKeeper.swift`, `Sources/VillageCore/Game.swift`
- Modify: `README.md`, `docs/i18n/README.ko.md`, `docs/superpowers/specs/2026-12-09-desktop-village-design.md`
- Test: `Tests/VillageCoreTests/TimedResearchTests.swift`

**Interfaces — Produces:** `Game.init(state:fixedDuration: TimeInterval? = nil)`, 같은 인자를 받는 `GameKeeper.init`과 `GameController.init`(기본값 `nil`), `DemoOptions.studySeconds: TimeInterval?`

- [ ] **Step 1: 실패하는 테스트 쓰기**

```swift
@Test func aFixedDurationReplacesEveryOther() {
    var state = GameState.fresh()
    state.villages[0].points[.trade] = 1
    for start in [state, .fresh()] {
        var g = Game(state: start, fixedDuration: 15)
        _ = throwAway(&g, batch(40, .art), at: wed)
        #expect(g.state.villages[0].studies[.art]?.duration == 15)
    }
}
```

- [ ] **Step 2: 실패 확인, 구현, 통과 확인.** 새 `Study`를 만들 때 `fixedDuration ?? (첫 정리면 ResearchTime.firstTidy)`를 쓴다. `DemoOptions`는 `DV_DEMO_STUDY_SECONDS`가 0보다 큰 수일 때만 받고, `#if !DV_RELEASE` 안에 둔다. 위쪽 설명 목록에 한 줄을 더한다: `DV_DEMO_STUDY_SECONDS=<n>  every study takes n seconds; use it with DV_DATA_DIR`.
- [ ] **Step 3: 두 설정으로 테스트.** `swift test`와 `swift test -Xswiftc -DDV_RELEASE --scratch-path .build/release-flavour` → 모두 통과
- [ ] **Step 4: 문서 고치기**
  - `README.md` "How It Works"의 그림 바로 아래: `A study takes from 10 minutes to 2 hours, depending on how many files there are. It carries on while your Mac sleeps or the app is closed, and there's nothing to collect.`
  - `docs/i18n/README.ko.md` 같은 자리: `연구는 파일 수에 따라 10분에서 2시간쯤 걸려요. Mac이 잠들거나 앱을 꺼도 계속되고, 따로 받으러 갈 것도 없어요.`
  - 바탕 문서의 §5.5와 §5.7(삭제한 점수를 바로 반영한다는 줄), §5.8 첫머리에 새 스펙으로 가는 링크를 한 줄씩 단다.
- [ ] **Step 5: 앱에서 확인.** 스크래치 폴더에 `data`와 `trash`를 만들고 실행한다:

```bash
DV_DATA_DIR=<스크래치>/data DV_TRASH_DIR=<스크래치>/trash DV_DEMO_STUDY_SECONDS=40 swift run VillageApp
```

  `trash`에 시험용 파일(`a.png`, `b.txt` 등)을 만들어 넣고 확인한다:
  1. 파일이 떨어지고, 주민이 나르고, 그 뒤에 반짝임이 시작된다. 메뉴에는 "연구 중"이 보이고 점수는 그대로다.
  2. 40초쯤 뒤(최대 6초 늦음) 반짝임이 한 번 터지고 점수가 오르며 건물이 나타난다.
  3. 연구 중에 앱을 끄고 1분 뒤에 켜면 점수가 바로 올라 있다.
  4. `data/state.json`에 버린 파일의 이름, 크기, 날짜가 없다.
- [ ] **Step 6: CPU 재기.** `DV_DEMO_STUDY_SECONDS=7200`으로 켜고 여섯 분야의 파일을 하나씩 넣는다. 마을이 보이는 채로 1분 기다린 뒤, `ps -o cputime= -p <pid>`를 10분 간격으로 두 번 재서 차이를 600초로 나눈다. 2% 미만이어야 한다. 넘으면 커밋하지 말고 원인을 찾는다.
- [ ] **Step 7: 커밋.** `feat: a switch for short studies; docs for timed research`

이 브랜치를 push하거나 PR을 여는 일은 사용자가 정한다.
