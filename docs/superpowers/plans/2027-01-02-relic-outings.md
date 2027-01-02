# 유물 나들이 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 마을에 놓이던 유물을 치우고, 주민이 가끔 하나를 들고 나와 다른 주민에게 자랑한 뒤 들어간다.

**Architecture:** `TownSim`이 지금의 방문과 만남 위에 "나들이" 하나를 얹는다. 시뮬레이션은 유물 id만 알고, 머리 위로 들지 수레에 실을지는 화면 쪽 `RelicCargo`가 그림 높이로 정한다. 마을 배치(`VillageLayout`)에서는 유물 자리가 없어진다.

**Tech Stack:** Swift 6 툴체인, SwiftPM, AppKit, Core Animation, Swift Testing

**Spec:** `docs/superpowers/specs/2027-01-02-relic-outings-design.md` (승인됨). 실행자는 이 계획과 함께 읽는다.

## Global Constraints

- 나들이는 한 번에 하나. 첫 나들이까지 60초, 그다음부터 180~300초 쉰다. 걷는 시간은 최대 45초이고, 그 뒤에는 빈 문을 찾는 대로 들어간다.
- 높이 13픽셀 이하는 머리 위로, 그보다 크면 수레로. 새 그림은 빈 수레와 느낌표뿐이고 유물 PNG는 바꾸지 않는다.
- 느낌표는 유물을 자랑할 때 보는 쪽에만 1초 뜬다. 평소 인사에는 뜨지 않는다.
- 유물의 조건, 확률, 등급, 도감, 저장 형식은 바꾸지 않는다. `SaveStore.currentSchemaVersion`은 1로 유지하고 나들이는 저장하지 않는다.
- 유물을 넘기지 않은 `TownSim`은 난수를 더 쓰지 않는다. 시드에 기대는 기존 테스트가 그대로 통과해야 한다.
- 개발용 스위치는 `#if !DV_RELEASE` 안에만 둔다. 코드 주석은 영어로, 이유만 짧게 쓴다.
- `feat/relic-outings` 브랜치에서 작업하고 `.vscode/`는 커밋하지 않는다. 푸시는 사용자가 말할 때만 한다.
- 커밋 메시지 끝에 `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`를 넣는다.

## Review Focus

1. **나들이 중에 새 유물을 찾음**: 지금 나들이를 끊지 않고, 쉬는 시간 없이 바로 다음에 나온다. → Task 1
2. **나들이 중에 보이는 마을이 바뀜**: 다른 마을의 유물을 계속 들고 다니지 않는다. → Task 1
3. **45초가 지났는데 빈 문이 없음**: 사라지지 않고 걷다가, 문이 비면 들어간다. → Task 1
4. **자랑하는 중에 화면 크기나 주민 수가 바뀜**: 느낌표와 수레가 화면에 남지 않는다. → Task 1, 4
5. **저장 파일에 모르는 유물 id가 있음** (더 새 버전의 저장): 임시 그림으로 들고 나오고 멈추지 않는다. → Task 3

## File Structure

| 파일 | 맡는 일 |
|---|---|
| `Sources/VillageCore/RelicRotation.swift` (새로) | 다음에 들고 나올 유물 고르기 |
| `Sources/VillageCore/TownSim.swift` | 나들이와 자랑 |
| `Sources/VillageCore/Layout.swift`, `Sources/VillageApp/Scene/VillageFraming.swift` | 유물 자리 없애기 |
| `Sources/VillageCore/Snapshot.swift` | 배경화면을 다시 찍을 이유에서 유물 빼기 |
| `Sources/VillageApp/Scene/RelicCargo.swift` (새로) | 든 유물, 수레, 느낌표의 그림과 위치 |
| `Sources/VillageApp/Art/*` | 빈 수레 그림 |
| `Sources/VillageApp/Scene/ResidentMotion.swift`, `VillageScene.swift` | 자세와 그리기 |
| `Sources/VillageApp/RelicStudy.swift` (새로) | 눈으로 확인할 그림 뽑기 |

---

### Task 1: 나들이

**Files:**
- Create: `Sources/VillageCore/RelicRotation.swift`, `Tests/VillageCoreTests/RelicOutingTests.swift`
- Modify: `Sources/VillageCore/TownSim.swift`

**Interfaces:**
- Produces:
  - `struct RelicRotation: Sendable { mutating func follow(_ relics: [String], village: UUID) -> Bool; var hasFresh: Bool; var isEmpty: Bool; mutating func next(using rng: inout SeededRNG) -> String?; mutating func putBack(_ id: String) }` (internal). `follow`는 마을이 바뀌면 `true`. 마을을 처음 볼 때 있던 유물은 새 유물이 아니다.
  - `public mutating func TownSim.configureRelics(_ relics: [String], village: UUID)`
  - `VillagerState.relic: String?` — 유물이 눈에 보이는 동안만 값이 있다.

- [ ] **Step 1: `RelicRotation` 테스트 쓰기**
  - `everyRelicComesOnceARound`: `["a","b","c"]`에서 `next` 3번의 집합이 `["a","b","c"]`, 다음 3번도 같다.
  - `aNewRelicGoesFirst`: `["a","b"]`를 따른 뒤 `["a","b","c"]`를 따르면 `hasFresh`, `next == "c"`, 그 뒤 `!hasFresh`.
  - `anotherVillageStartsOver`: 다른 UUID로 `follow`하면 `true`, `hasFresh == false`, `next`는 새 목록에서만 나온다.
  - `anInterruptedNewRelicComesBack`: 새 유물 `"c"`를 꺼낸 뒤 `putBack("c")`하면 `next == "c"`.
- [ ] **Step 2: `swift test --filter RelicOutingTests` → 컴파일 실패 확인**
- [ ] **Step 3: `RelicRotation` 구현, 같은 명령으로 통과 확인**
- [ ] **Step 4: 나들이 테스트 쓰기.** 시뮬레이션은 `TownSim(villagerCount:8,minX:0,maxX:160,seed:17)`에 문 `(10, 40, .home)`, `(20, 120, .research)`. `step(dt:0.05)`로 돌린다.
  - `outingsAreSingleSpacedAndAlwaysEnd`: 유물 3개로 30분. 매 순간 `relic != nil`인 주민은 1명 이하. 첫 나들이는 60초 이후. 한 나들이의 끝에서 다음 시작까지 180초 이상. 모든 나들이가 90초 안에 끝나고, 끝나는 순간 그 주민의 `visit?.phase == .entering`.
  - `theRelicIsNeverInADoorway`: `relic != nil`이면 `visit`은 `nil`이거나 `.leaving`, `.approaching`.
  - `noRelicsOrNoDoorsMeansNoOuting`: 유물 `[]`, 그리고 문 `[]`에서 10분 동안 `relic`이 늘 `nil`.
  - `aFreshRelicDoesNotWait`: 나들이 중에 새 유물을 더한다. 지금 `relic`은 그대로이고, 다음 나들이는 새 유물이며 120초 안에 시작한다.
  - `switchingVillagesEndsTheOuting`: 나들이 중 다른 UUID로 `configureRelics`하면 바로 모두 `relic == nil`.
  - `aCarrierLeavesFilesToOthers`: 나들이 중 그 주민 발밑에 파일을 떨어뜨린다. 그 주민의 `carrying`은 나들이 내내 `nil`이고 60초 안에 파일이 배달된다.
  - `resizingEndsTheOuting`: 나들이 중 `configure(villagerCount:8,minX:0,maxX:100)` → 모두 `relic == nil`.
  - `aCarrierWaitsForAFreeDoor`: 문이 하나뿐인 마을에서 10분. 모든 나들이가 끝나고, 나들이 중 `relic`이 중간에 사라졌다 다시 나타나지 않는다.
  - `outingsAreReproducible`: 같은 시드 둘의 `villagers`가 5분 내내 같다.
- [ ] **Step 5: 실패 확인 후 구현**
  - 상태: `private struct Outing { resident: Int; relic: String; isFresh: Bool; elapsed: Double; shown: Bool }`, `outing: Outing?`, `outingWait = 60.0`.
  - 시작: 방문이 `.exiting → .leaving`으로 바뀌는 순간, `outing == nil`이고 유물이 있으며 (`hasFresh` 또는 `outingWait <= 0`)일 때.
  - 진행 중: 파일 배정, 평소 방문 시작, 평소 만남에서 뺀다. 돌아가려고 문에 다가갈 때도 파일을 맡지 않는다.
  - 귀가: `shown` 또는 `elapsed >= 45`이고 `visit == nil`이면 예약되지 않은 가장 가까운 문으로 `Visit`를 만든다(36픽셀 제한과 `visitorLimit`은 적용하지 않음). 빈 문이 없으면 계속 걷는다.
  - 끝: 그 방문이 `.entering`이 될 때 `outing = nil`, `outingWait = 180...300`.
  - 중단: `clearVisits()`와 마을 변경에서도 끝낸다. 자랑하지 못한 새 유물은 마을이 그대로면 `putBack`한다.
- [ ] **Step 6: `swift test --filter VillageCoreTests` 전체 통과 확인**
- [ ] **Step 7: 커밋** `feat: residents take relics out for a walk`

### Task 2: 자랑

**Files:**
- Modify: `Sources/VillageCore/TownSim.swift`
- Test: `Tests/VillageCoreTests/RelicOutingTests.swift`

**Interfaces:**
- Consumes: Task 1의 `configureRelics`, `VillagerState.relic`
- Produces: `VillagerEncounter.showsRelic: Bool`, `VillagerEncounter.isSurprised: Bool` (계산 속성: `showsRelic && !isInitiator && (0.2..<1.2).contains(elapsed)`). 유물을 든 쪽이 항상 `isInitiator`.

- [ ] **Step 1: 테스트 쓰기**
  - `aCarrierShowsTheRelicOnceThenGoesHome`: 30분 동안 자랑이 한 번 이상. 자랑하는 둘은 마주 보고 간격 9~12, 움직이지 않는다. 한 나들이에 자랑은 최대 한 번이고, 끝나면 5초 안에 그 주민의 `visit?.phase == .approaching` 또는 `.entering`.
  - `onlyTheViewerIsSurprised`: `isSurprised`인 주민은 늘 `relic == nil`이고 상대는 `relic != nil`. 한 자랑에서 `isSurprised`인 시간의 합은 1초(±0.1).
  - `ordinaryGreetingsHaveNoSurprise`: 유물 없이 10분. 만남은 있고 `showsRelic`은 늘 `false`.
  - `restingResidentsCanBeShown`: 30분 동안 직전 단계에 `isWalking == false`이던 주민이 상대가 된 자랑이 한 번 이상. 첫 시드에 없으면 시드 17~26을 합쳐서 본다.
  - `workEndsTheShowing`: 자랑 중 보는 쪽 발밑에 파일을 떨어뜨리면 다음 단계에 둘 다 `encounter == nil`이고, 보는 쪽이 `carrying`을 갖는다.
- [ ] **Step 2: 실패 확인 후 구현**
  - `Encounter.showsRelic`을 더한다. 길이는 3.0초. 평소 만남보다 먼저 찾는다.
  - 상대: `.idle`이고 `visit == nil`, 간격 9...12. 걷거나 쉬는 주민 모두. 상대의 `socialCooldown`은 보지 않는다.
  - 나들이 첫 8초에는 자랑하지 않고 평소처럼 걷는다. 그 뒤에는 `wander`의 다음 목적지를 가장 가까운 한가한 주민의 10픽셀 앞으로 잡는다. 없으면 무작위로 걷는다.
  - 자랑이 끝나거나 끊기면 `outing.shown = true`.
- [ ] **Step 3: `swift test --filter VillageCoreTests` 통과 확인**
- [ ] **Step 4: 커밋** `feat: a resident shows a relic to another`

### Task 3: 든 유물, 수레, 느낌표 그림

**Files:**
- Create: `Sources/VillageApp/Scene/RelicCargo.swift`, `Tests/VillageAppTests/RelicCargoTests.swift`
- Modify: `Sources/VillageApp/Art/ArtProvider.swift`, `PlaceholderArt.swift`, `AtlasArt.swift`, `ResearchArtStudy.swift`

**Interfaces:**
- Produces:
  - `ArtProvider.relicCart: CGImage { get }` — 13×5, 오른쪽을 본다. `drawBundle`의 바퀴와 짐칸을 함께 쓰는 함수로 빼고 자루만 뺀다. `AtlasArt`와 `ResearchArtStudy`는 넘겨준다.
  - `enum RelicCargo { static let heldLimit = 13; static func isPulled(_ relic: CGImage) -> Bool; static func cart(_ relic: CGImage, on cart: CGImage, facing: Int) -> CGImage; static func origin(image: CGImage, pulled: Bool, residentX: Double, facing: Int, residentWidth: Int, heldHeight: Int, sceneWidth: Int) -> (x: Int, y: Int); static let surprise: CGImage }`. `origin`의 y는 땅에서 잰 값이다.

- [ ] **Step 1: 테스트 쓰기**
  - `eighteenAreHeldAndTwelvePulled`: `AtlasArt()`의 유물 30개 중 `isPulled`가 거짓 18개, 참 12개.
  - `aCartCarriesTheWholeRelic`: 12개 모두 합친 그림의 높이가 `5 + 유물 높이`이고, 짐칸 위쪽 픽셀이 원래 유물과 같다. 왼쪽을 볼 때 수레만 뒤집히고 유물은 뒤집히지 않는다.
  - `cargoStaysOnScreen`: 30개 × 방향 2개 × `residentX` 6과 `sceneWidth - 6`에서 그림 전체가 `0...sceneWidth` 안이다.
  - `heldRelicsRestOnTheHands`: 든 유물의 y는 `heldHeight`, 수레의 y는 0.
  - `anUnknownRelicStillHasAPicture`: id `"from_the_future"`의 그림으로 `isPulled`와 `origin`이 동작한다.
  - `theSurpriseIsSmall`: `surprise`는 3×7이고 가운데 열의 가운데 5픽셀이 점 1, 빈칸 1, 획 3이다. 빈칸은 테두리 색이다.
- [ ] **Step 2: 실패 확인 → 구현 → `swift test --filter RelicCargoTests` 통과 확인.** 느낌표 색은 획 `0xffe9a8`, 테두리 `0x4c463e`.
- [ ] **Step 3: 커밋** `feat: a cart for big relics and a small exclamation mark`

### Task 4: 마을에 그리고, 놓인 유물 치우기

**Files:**
- Modify: `Sources/VillageApp/Scene/VillageScene.swift`, `ResidentMotion.swift`, `VillageFraming.swift`, `Sources/VillageApp/SiteExport.swift`, `Sources/VillageCore/Layout.swift`, `Snapshot.swift`, `SceneLook.swift`(주석)
- Create: `Tests/VillageAppTests/RelicOutingSceneTests.swift`
- Test: `Tests/VillageCoreTests/LayoutTests.swift`, `SnapshotTests.swift`, 그리고 `relics:`를 넘기는 나머지 테스트

**Interfaces:**
- Consumes: Task 1~3 전부
- Produces: `VillageLayout.compute`와 `VillageFraming.layout`에서 `relics` 매개변수가 없어진다. `SnapshotReason.relicPlaced`가 없어지고 `.relicFound`는 `nil`이 된다. `ResidentMotion.pose(for:time:reducedMotion:pullsRelic:)` (`pullsRelic` 기본값 `false`). `VillageView.relicSpritesInTown: Int`, `surpriseMarksInTown: Int` (테스트용).

- [ ] **Step 1: 배치와 스냅샷 테스트 고치기**
  - `LayoutTests`: `relics` 인자와 `Metrics.relic`을 지운다. `theBestRelicsStay`는 지운다. `treesGoFirstThenRelicsThenHouses`는 `treesGoBeforeHouses`로 바꿔, 한쪽의 집이 7채보다 적으면 나무가 없음을 본다. `commonScreensHaveRoomForHouses`의 숫자는 **바꾸지 않는다**.
  - `SnapshotTests`: `.relicFound` → `nil`. `aRefusedRefreshComesLater`는 `.skyPhaseChanged`를 쓴다.
- [ ] **Step 2: 장면 테스트 쓰기** (`RelicOutingSceneTests`, `residentSeed: 17`, 8단계, 640×400)
  - `relicsNoLongerStandInTheVillage`: `placedRelics`가 30개인 마을과 0개인 마을의 첫 `snapshot()`이 픽셀까지 같다.
  - `aHeldRelicAndACartAreDrawn`: `["monday_mug"]`와 `["new_year_bell"]` 각각에서, 유물을 든 주민이 있는 동안 `relicSpritesInTown == 1`, 없으면 0.
  - `theMarkFollowsTheSurprise`: 매 프레임 `surpriseMarksInTown`이 `isSurprised`인 주민 수와 같고, 한 번 이상 1이 된다. `reduceAmbientMotion`이 참일 때도 같다.
  - `theWallpaperLeavesTheCarrierOut`: 나들이 중 `picture(scale:1)`의 그림 수가 보이는 주민 수에서 하나 뺀 만큼이다.
  - `resizingLeavesNothingBehind`: 자랑 중 `setFrameSize`로 크기를 바꾸면 `relicSpritesInTown == 0`, `surpriseMarksInTown == 0`.
  - `rareRelicsGlintOnTheWay`: `["new_year_bell"]` 나들이 중 `sparklesInTown > 0`인 순간이 있고, `["monday_mug"]`에서는 없다.
- [ ] **Step 3: 실패 확인 후 구현**
  - `configureTown`에서 `sim?.configureRelics(village.placedRelics, village: village.id)`를 `configureEntrances` 뒤에 부른다. 배치의 `.relic` 반짝임 코드는 지운다. `refresh()`는 `content`가 같으면 일찍 돌아가므로, 새 유물이 전해지도록 `configureRelics`는 그 `guard`보다 먼저도 불려야 한다.
  - 자세: 머리 위는 `.carry*`, 수레는 `.pull*`. 자랑하는 동안은 `*Passing`에 멈춘다. 보는 쪽은 1.3초부터 1.7초까지 `.nod`이고 그 밖에는 `.idle`이다.
  - 층: 수레 0.5, 든 유물 2, 느낌표 4. 느낌표는 주민 가운데, 땅에서 `carriedFileHeight + 2` 위.
  - 유물 그림은 `HourLight.of(sky).lit`을 거쳐 id와 방향별로 캐시하고, 하늘이 바뀌면 `dropVillagerImages()`에서 함께 비운다.
  - 반짝임: 등급의 `glintInterval`로 유물 그림의 가운데에서 낸다. 첫 반짝임은 나온 지 1초 뒤.
  - `picture(scale:)`은 `relic != nil`인 주민을 뺀다.
- [ ] **Step 4: `swift test` 전체 통과 확인**
- [ ] **Step 5: 커밋** `feat: relics leave the street and come out with residents`

### Task 5: 눈으로 확인하고 문서 고치기

**Files:**
- Create: `Sources/VillageApp/RelicStudy.swift` (`#if !DV_RELEASE`)
- Modify: `Sources/VillageApp/Demo.swift`, `README.md:110`, `docs/i18n/README.ko.md:110`, `docs/images/` 중 놓인 유물이 보이는 그림

- [ ] **Step 1: `DV_DEMO_RELIC_STUDY=1`을 더한다.** `VisitStudy`처럼 실제 `VillageView`를 돌려, `DV_DEMO_SNAPSHOT` 폴더에 머리 위(`held.png`), 수레(`cart.png`), 자랑(`showing.png`)을 그 순간을 잘라 4배로 저장한다. `sprites.png`처럼 30개 모두를 든 모습도 `all.png` 한 장에 모은다.
- [ ] **Step 2: 1단계와 8단계, 낮과 밤으로 뽑아 직접 본다.** 느낌표가 읽히는지, 유물과 겹치지 않는지, 수레가 주민을 가리지 않는지 확인하고 사용자에게 그림을 보낸다.
- [ ] **Step 3: README 문장 바꾸기**
  - 한국어: "버린 파일 속에서 가끔 유물이 나와요. 주민이 이따금 찾은 유물을 들고 나와 자랑하고, 유물 도감에서 모아 볼 수 있어요."
  - 영어: "Now and then, a relic turns up among the files. Every so often a villager brings one out to show around, and each gets a page in your Relic Book."
  - 놓인 유물이 보이는 README 그림은 같은 크기, 단계, 하늘로 다시 뽑는다.
- [ ] **Step 4: 마지막 확인.** `swift test` 통과, `swift build -c release` 성공.
- [ ] **Step 5: 커밋** `docs: relics come out with the villagers`
