# Tucktown 소개 웹사이트 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 방문자가 고른 파일 하나를 따라가며 마을이 자라는 것을 보고, 앱을 내려받게 되는 한국어·영어 스크롤 웹사이트를 만든다.

**Architecture:** 글은 빌드할 때 HTML에 넣어 스크립트 없이도 읽힌다. 스크롤 위치는 순수 함수를 거쳐 화면 상태(`StoryPose`)가 되고, `Stage` 하나가 그 상태를 Three.js로 작은 해상도에 그려 정수 배로 확대한다. 그림과 마을 배치는 앱의 개발용 내보내기로 뽑아 `site/public/art/`에 커밋한다.

**Tech Stack:** Swift(내보내기), Vite 8, TypeScript 7, Three.js 0.188, Vitest 5, Playwright 1.66, GitHub Actions, GitHub Pages

**Spec:** `docs/superpowers/specs/2026-12-30-promo-website-design.md` (승인됨). 실행자는 이 계획과 함께 읽는다.

## Global Constraints

- 사이트는 모두 `site/`에 둔다. 실행용 의존성은 `three` 하나뿐이고 화면 프레임워크를 쓰지 않는다.
- 문구는 "휴지통에 버리면"이라고 쓴다. "비우면"이라고 쓰지 않는다. 한국어는 해요체, 약속 장면만 합니다체.
- 분야 이름: 미술, 역사, 음악, 기술, 교역, 신비. 색: art `#e0679a`, history `#6d86b8`, music `#d9473f`, tech `#36b59e`, trade `#d6a93a`, mystic `#9a6be0`.
- 유물의 이름과 찾는 방법을 말하지 않는다. 회관 모습이 분야마다 달라진다고 말하지 않는다.
- 내려받기 옆에 무료, macOS 14 이상, Apple 공증을 적는다.
- 추적 도구, 쿠키, 다른 도메인으로의 요청이 없다. 브라우저에서 GitHub API를 부르지 않는다. 언어 선택만 `localStorage`에 둔다.
- 브라우저의 기본 스크롤을 쓴다. 속도 변경, 멈춤, 휠 이벤트 가로채기가 없다.
- 첫 장면까지 압축 1.5MB 이하, 전체 4MB 이하.
- 앱의 개발용 코드는 `#if !DV_RELEASE` 안에만 둔다. 코드 주석은 영어로, 이유만 짧게 쓴다.
- `.vscode/`는 커밋하지 않는다. Pages를 켜고, 도메인을 연결하고, 공개하는 일은 사용자의 확인을 받은 뒤에만 한다.

## Review Focus

1. **장면 중간에서 새로고침하거나 뒤로 가기로 돌아옴**: 그 위치의 장면이 바로 보인다. 처음부터 재생되거나 빈 화면이 되지 않는다. → Task 4
2. **방문자가 진짜 파일을 페이지에 끌어다 놓음**: 아무 일도 없다. 브라우저가 파일을 열어 사이트를 떠나지 않는다. → Task 6
3. **휴대폰 주소창이 접히거나 화면을 돌림**: 장면이 튀지 않고 같은 이야기 위치에 머문다. → Task 4
4. **WebGL 연결이 중간에 끊김** (메모리가 부족한 휴대폰): 검은 화면 대신 정지 그림이 나온다. → Task 9
5. **iPad가 자신을 Mac이라고 알림**: 내려받기가 아니라 "Mac으로 링크 보내기"가 나온다. → Task 8

---

## 파일 구조

| 파일 | 할 일 |
|---|---|
| `Sources/VillageApp/SiteExport.swift` (새로) | 그림 묶음, 하늘, 마을 배치를 파일로 뽑기 |
| `site/src/copy.ts` | 두 언어의 모든 문구 |
| `site/src/template.ts`, `site/vite.config.ts` | 문구를 넣은 `/`와 `/ko/` HTML 만들기 |
| `site/src/story/kinds.ts` | 여섯 파일 종류, 색, 고르기와 고정 |
| `site/src/story/timeline.ts` | 스크롤 위치 → 장면과 진행도 |
| `site/src/story/sky.ts` | 시각 → 하늘 시간대 |
| `site/src/story/pose.ts` | `StoryPose` 타입과 `poseAt` |
| `site/src/story/scenes/*.ts` | 장면마다 진행도 → `StoryPose` 하나씩 |
| `site/src/render/art.ts` | 그림 묶음과 배치 읽기 |
| `site/src/render/viewport.ts` | 정수 배 확대 계산 |
| `site/src/render/town.ts`, `desk.ts` | 마을과 하늘, Mac 모형 |
| `site/src/render/stage.ts` | `StoryPose`를 화면에 적용 |
| `site/src/ui/{picker,nav,download,language}.ts` | 파일 고르기, 이동 메뉴, 내려받기, 언어 |
| `site/src/fallback.ts` | 정지 그림으로 바꾸기 |
| `site/src/main.ts` | 위의 것을 잇기 |
| `site/scripts/*` | 그림 뽑기, 글꼴, 정지 그림, 최신 버전, 용량 검사 |

시작하기 전에: `main`에서 브랜치 `feat/website`를 만들고, 스펙과 이 계획을 `docs: design and plan for the website`로 커밋한다.

---

### Task 1: 앱에서 그림과 배치 뽑기

**Files:**
- Create: `Sources/VillageApp/SiteExport.swift`, `Tests/VillageAppTests/SiteExportTests.swift`, `site/scripts/export-art.sh`
- Create (출력): `site/public/art/{atlas.png,atlas.json,town.json}`, `site/public/art/sky/*.png`
- Modify: `Sources/VillageApp/main.swift` (`drawPictures`), `Sources/VillageApp/Demo.swift` (스위치 설명), `LICENSE-ART.md`

**Interfaces — Produces:**

```swift
#if !DV_RELEASE
@MainActor enum SiteExport {
    static let size = (width: 640, height: 360, groundY: 11)
    struct Frame: Codable, Equatable { var x, y, w, h: Int }          // y from the top of the atlas
    struct Item: Codable, Equatable { var key, frame: String; var x: Int; var rear: Bool }
    struct Grove: Codable, Equatable { var frame: String; var x: Int; var far: Bool }
    struct Town: Codable { var width, height, groundY: Int
                           var villages: [String: [[Item]]]            // category -> 8 levels
                           var groves: [Grove] }
    static func atlas() -> (image: CGImage, frames: [String: Frame])
    static func town() -> Town
    static func write(to folder: URL) throws
}
#endif
```

그림 이름: `building:art:1`, `hall:1`, `house:0:low`, `house:0:tall`, `resident:<0-11>:<pose>`(`idle`, `walkA`, `passing`, `walkB`, `carryA`, `carryPassing`, `carryB`), `file:art`, `relic:unknown`, `grove:<n>`, `ground`. 건물에는 밤에 켤 유리만 남긴 같은 크기의 `<이름>#windows`가 따로 있다.

배치의 `key`는 단계가 올라가도 같은 건물을 가리킨다: `hall`, `building:art`, `house:left:0`(회관에서 가까운 순서).

하늘 파일: `sky/<dawn|day|sunset|night>-<base|cloud0|cloud1|cloud2|horizon>.png`.

- [ ] **Step 1: 실패하는 테스트 쓰기**

```swift
@MainActor @Suite struct SiteExportTests {
    @Test func everyPlacedPictureIsInTheAtlas() {
        let (image, frames) = SiteExport.atlas(), town = SiteExport.town()
        #expect(image.width <= 1024 && image.height <= 1024)
        #expect(Set(town.villages.keys) == Set(Category.allCases.map(\.rawValue)))
        for levels in town.villages.values {
            #expect(levels.count == 8)
            for item in levels.joined() { #expect(frames[item.frame] != nil) }
        }
        #expect(town.groves.allSatisfy { frames[$0.frame] != nil })
        #expect(frames["building:art:8"]?.w == 38 && frames["building:art:8"]?.h == 34)
        #expect(frames["hall:8"]?.w == 88 && frames["hall:8"]?.h == 61)
        #expect(frames["building:art:8#windows"]?.w == 38)
        #expect(frames["relic:unknown"] != nil)
        // The site must not give relics away.
        #expect(frames.keys.filter { $0.hasPrefix("relic:") } == ["relic:unknown"])
    }

    @Test func theChosenFieldLeadsAndNothingDisappears() {
        for (name, levels) in SiteExport.town().villages {
            #expect(levels[0].contains { $0.frame == "building:\(name):1" })
            #expect(levels[7].contains { $0.frame == "building:\(name):8" })
            for i in 1..<8 {
                #expect(Set(levels[i - 1].map(\.key)).isSubset(of: Set(levels[i].map(\.key))))
                #expect(Set(levels[i].map(\.key)).count == levels[i].count)
            }
        }
    }
}
```

- [ ] **Step 2: 실패 확인** — `swift test --filter SiteExportTests` → `SiteExport`가 없어 컴파일 실패
- [ ] **Step 3: `SiteExport` 구현**
  - 배치: `Village.demo(level:leader:)`를 `VillageScene.refresh()`와 같은 순서(`Landmark.appearance` → `VillageFraming.compute` → `layout` → `VillageComposition.compute`)로 계산한다. 유물은 빈 목록으로 넘기고 `.tree`는 뺀다. `rear`는 `Placement.isRear`.
  - 창문: `NightWindowLights.groups(in:)`의 픽셀만 원래 색으로 옮긴다.
  - 숲: `WoodlandGroves.plan(framing:)`의 나무를 하나씩 `drawTree`로 그리고 `cropped()` 한 뒤, 잘린 만큼 `x`를 맞춘다.
  - 바닥: `items`가 빈 낮의 `Backdrop.foreground`에서 아래 11줄.
  - 하늘: `AtlasArt().skyLayers(_:size:)`를 640×349로 부른다. 지형은 높이 52.
  - 묶음: 높은 그림부터 줄지어 놓고 그림 사이를 1px 띄운다. 이름순으로 정렬해 다시 뽑아도 결과가 같게 한다.
- [ ] **Step 4: 통과 확인** — `swift test --filter SiteExportTests` → PASS
- [ ] **Step 5: 스위치와 스크립트** — `drawPictures`에서 `DV_DEMO_SITE_EXPORT=<폴더>`가 있으면 `SiteExport.write`를 부르고 `true`를 돌려준다. `DV_RELEASE`가 아닐 때만 동작한다. `export-art.sh`는 저장소 루트에서 `DV_DEMO_SITE_EXPORT="$PWD/site/public/art" swift run VillageApp`을 실행한다.
- [ ] **Step 6: 뽑고 눈으로 확인** — `bash site/scripts/export-art.sh`를 두 번 실행해 두 번째에 `git status`가 달라지지 않는지 보고, `atlas.png`를 열어 잘린 그림이 없는지 본다.
- [ ] **Step 7: 앱이 그대로인지 확인** — `swift test` 전체 PASS, `swift build -c release -Xswiftc -DDV_RELEASE` 성공, 만들어진 실행 파일에 `strings … | grep SITE_EXPORT` 결과가 없음
- [ ] **Step 8: 그림 라이선스** — `LICENSE-ART.md` 두 언어의 목록에 `site/public/art/`, `site/public/stills/`, `site/public/og/`를 더한다.
- [ ] **Step 9: 커밋** — `feat: export the village's art for the website`

---

### Task 2: 글만으로 읽히는 두 언어 페이지

**Files:**
- Create: `site/package.json`, `site/tsconfig.json`, `site/vite.config.ts`, `site/index.html`, `site/ko/index.html`, `site/src/copy.ts`, `site/src/template.ts`, `site/src/style.css`, `site/scripts/subset-font.py`, `site/public/fonts/{tucktown-pixel.woff2,LICENSE.txt}`
- Modify: `.gitignore` (`site/node_modules/`, `site/dist/`, `site/test-results/`)
- Test: `site/test/copy.test.ts`, `site/test/template.test.ts`

**Interfaces — Produces:**

```ts
export type Lang = 'en' | 'ko'
export type SceneId = 'desk' | 'fall' | 'meet' | 'study' | 'grow' | 'promise' | 'home'
export type FileKind = 'art' | 'history' | 'music' | 'tech' | 'trade' | 'mystic'
export interface Copy {
  meta: { title: string; description: string }
  scenes: Record<SceneId, { title: string; body: string }>
  files: Record<FileKind, { name: string; study: string }>
  promise: { looks: string[]; never: string[]; access: string }
  ui: { download: string; requirements: string; sendToMac: string; copied: string; again: string
        tested: string; skipToDownload: string; language: string; trash: string; source: string }
}
export const copy: Record<Lang, Copy>
export function renderPage(lang: Lang, opts: { siteUrl: string; downloadUrl: string }): string
```

`renderPage`는 `<main>`에 `<section id="<SceneId>">` 일곱 개를 순서대로 넣는다. `SITE_URL`(기본 `http://localhost:5173/`)의 경로가 Vite의 `base`가 되고, `DOWNLOAD_URL`의 기본값은 `https://github.com/anderpudding/desktop-village/releases/latest`다.

- [ ] **Step 1: 의존성** — `three@0.188.0`, 개발용 `vite@8.4.6 typescript@7.1.2 vitest@5.1.2 @types/three@0.188.0 @playwright/test@1.66.1`. 스크립트 이름: `dev`, `build`(`tsc --noEmit && vite build`), `test`(`vitest run`), `e2e`(`playwright test`).
- [ ] **Step 2: 실패하는 테스트 쓰기**

```ts
const paths = (o: object, p = ''): string[] => Object.entries(o).flatMap(([k, v]) =>
  typeof v === 'object' ? paths(v, `${p}${k}.`) : [`${p}${k}`])

test('both languages have the same entries, none empty', () => {
  expect(paths(copy.ko)).toEqual(paths(copy.en))
  expect(JSON.stringify(copy)).not.toContain('""')
})
test('the Korean copy keeps the facts and the tone', () => {
  const text = JSON.stringify(copy.ko)
  expect(text).not.toMatch(/비우면|예술/)
  expect(copy.ko.scenes.grow.body).toContain('몇 달')
  expect(copy.ko.scenes.study.body).toMatch(/10분.*2시간/)
  expect(copy.ko.promise.looks.join()).toContain('이름')
  for (const s of [...copy.ko.promise.looks, ...copy.ko.promise.never, copy.ko.promise.access])
    expect(s).toMatch(/니다\.$/)
  expect(copy.ko.ui.requirements).toMatch(/무료.*macOS 14.*공증/)
})
test('a page is complete without scripts and works under a sub-path', () => {
  const html = renderPage('ko', { siteUrl: 'https://example.com/desktop-village/', downloadUrl: 'https://example.com/a.dmg' })
  const ids = [...html.matchAll(/<section id="(\w+)"/g)].map(m => m[1])
  expect(ids).toEqual(['desk', 'fall', 'meet', 'study', 'grow', 'promise', 'home'])
  expect(html).toContain('<html lang="ko">')
  expect(html).toContain('href="https://example.com/a.dmg"')
  expect(html).toContain('hreflang="en" href="https://example.com/desktop-village/"')
  expect(html).toContain('rel="canonical" href="https://example.com/desktop-village/ko/"')
  expect(html).toContain('content="https://example.com/desktop-village/og/ko.png"')
})
```

- [ ] **Step 3: 실패 확인** — `cd site && npm test` → 모듈이 없어 FAIL
- [ ] **Step 4: 문구 쓰기** — 한국어는 스펙 4장의 표, 4.2, 4.3을 옮긴다. 영어의 뼈대는 아래와 같고 나머지도 같은 장면이 되게 쓴다.

| 장면 | 영어 |
|---|---|
| desk | "You don't need this one anymore, do you?" |
| fall | "Where do files go when you throw them away?" |
| meet | "Someone was waiting for it." |
| study | "Now and then, one turns out to be a relic." |
| grow | "A little more, every time you tidy up." / "In the app, this takes months." |
| home | "Your village starts here, too." |

- [ ] **Step 5: `renderPage`와 Vite 플러그인** — `index.html`과 `ko/index.html`은 스크립트와 스타일만 가진 껍데기다. `transformIndexHtml`이 `<!--page-->`를 채운다. 본문은 시스템 글꼴, 제목은 `Tucktown Pixel`.
- [ ] **Step 6: 글꼴** — `subset-font.py`가 `Resources/Fonts/NeoDunggeunmo/neodgm.ttf`에서 `copy.ts`에 나오는 글자와 ASCII만 담는다. OFL의 예약된 이름을 쓰지 않도록 글꼴 안의 이름을 `Tucktown Pixel`로 바꾸고 원래 `LICENSE.txt`를 옆에 복사한다. 담은 글자를 `site/src/font-charset.txt`에 적고, `copy.test.ts`에 모든 제목의 글자가 그 안에 있는지 보는 테스트를 더한다.
- [ ] **Step 7: 통과 확인** — `npm test && npm run build` → PASS, `dist/index.html`과 `dist/ko/index.html`에 문구가 들어 있음
- [ ] **Step 8: 커밋** — `feat: the website's pages in English and Korean`

---

### Task 3: 스크롤에서 이야기 상태까지 (화면 없는 계산)

**Files:**
- Create: `site/src/story/{timeline,kinds,sky,pose}.ts`, `site/src/story/scenes/{desk,fall,meet,study,grow,promise,home}.ts`
- Test: `site/test/{timeline,kinds,sky,pose}.test.ts`

**Interfaces:**
- Consumes: Task 2의 `SceneId`, `FileKind`; Task 1의 `town.json`
- Produces:

```ts
export const SCENES: readonly { id: SceneId; length: number }[]   // length in viewport heights
export function locate(scrollY: number, tops: number[], end: number): { scene: SceneId; t: number }
export function scrollFor(scene: SceneId, t: number, tops: number[], end: number): number

export const KINDS: readonly { id: FileKind; color: string }[]
export class Choice { kind: FileKind; choose(k: FileKind, scene: SceneId): boolean }  // default 'art'

export type SkyPhase = 'dawn' | 'day' | 'sunset' | 'night'
export function phaseAt(hour: number): SkyPhase

export interface StoryPose {
  deskZoom: number                                  // 0: the whole desk, 1: the screen fills the view
  camera: { x: number; y: number; z: number }       // town units; z is the distance offset from 1:1
  sky: { from: SkyPhase; to: SkyPhase; mix: number }
  level: number                                     // 1...8, fractional while growing
  file: { x: number; y: number; turn: number; visible: boolean }
  resident: { x: number; steps: number; carrying: boolean; visible: boolean }
  relic: number; windows: number; smoke: number     // 0...1
}
export interface StoryContext { kind: FileKind; hour: number; viewWidth: number; town: Town }
export type Scene = (t: number, c: StoryContext) => StoryPose
export function poseAt(scene: SceneId, t: number, c: StoryContext): StoryPose
```

마을 좌표는 앱의 논리 픽셀이다. `x`는 0~640, `y`는 땅이 0이고 위가 +. 장면 길이는 `desk 1.5, fall 0.9, meet 0.9, study 2, grow 3, promise 2.5, home 1.5`다. 낙하와 마중은 2에서 시작했다가, 중간 확인에서 사용자가 두 번 더 빠르게 바꿨다(1.35, 0.9).

- [ ] **Step 1: 실패하는 테스트 쓰기**

```ts
const tops = [0, 1500, 3500, 5500, 7500, 10500, 13000], end = 13500
test('locates scenes, and clamps rubber-band scrolling', () => {
  expect(locate(-80, tops, end)).toEqual({ scene: 'desk', t: 0 })
  expect(locate(2500, tops, end)).toEqual({ scene: 'fall', t: 0.5 })
  expect(locate(1500, tops, end)).toEqual({ scene: 'fall', t: 0 })
  expect(locate(99999, tops, end)).toEqual({ scene: 'home', t: 1 })
})
test('scrollFor undoes locate', () => {
  for (const y of [0, 700, 4100, 9000, 13400]) {
    const p = locate(y, tops, end)
    expect(scrollFor(p.scene, p.t, tops, end)).toBeCloseTo(y)
  }
})
test('a file is chosen at the desk only', () => {
  const c = new Choice()
  expect(c.kind).toBe('art')
  expect(c.choose('music', 'desk')).toBe(true)
  expect(c.choose('tech', 'grow')).toBe(false)
  expect(c.kind).toBe('music')
})
test('the sky keeps the app\'s hours', () => {
  expect([4, 5, 6, 7, 16, 17, 18, 19].map(phaseAt)).toEqual(
    ['night', 'dawn', 'dawn', 'day', 'day', 'sunset', 'sunset', 'night'])
})
```

`pose.test.ts`는 여섯 종류, `viewWidth` 168과 640에서 다음을 확인한다.

```ts
test('scenes meet without a jump', () => { /* for each neighbour a → b, pose(a,1) vs pose(b,0): */
  // camera x, y, z within 1; deskZoom, windows, relic within 0.01; same visible sky phase;
  // same visibility of file and resident, and x within 1 when visible.
  // level may differ only while camera.y >= 400, where no roof can be seen.
})
test('the story tells what it should', () => {
  // desk t=0: deskZoom 0, sky dawn          | fall t=0: deskZoom 1, camera.y >= 400
  // meet: resident.x never decreases with t  | study t=1: resident within 2 of the door of building:<kind>
  // grow: level 1 → 8, never decreasing      | promise: sky night by t=0.3, windows 0 → 1
  // home t=1: deskZoom 0, level 1, sky = phaseAt(hour)
})
test('the camera never shows past the ends of the street', () => {
  // while camera.y < 400 and deskZoom === 1: viewWidth/2 <= camera.x <= 640 - viewWidth/2
})
```

- [ ] **Step 2: 실패 확인** — `npm test` → FAIL
- [ ] **Step 3: 구현** — 주석의 각 줄을 실제 `expect`로 쓴다. 장면 함수는 서로 부르지 않고 `t`와 `c`만 쓴다. 이음매가 되는 값(하늘 높이 600, 주민이 파일을 받는 `x`, 연구동 문 앞의 `x`)은 `pose.ts`의 `anchors(c)` 한곳에서 계산한다. 연구동은 `town.villages[kind][0]`에서 찾는다. 앱의 배치에서 고른 분야의 연구동은 늘 회관 바로 오른쪽이므로, 파일은 문보다 90 왼쪽에 떨어지고 주민은 오른쪽으로 걷는다.
- [ ] **Step 4: 통과 확인** — `npm test` → PASS
- [ ] **Step 5: 커밋** — `feat: the story as a function of the scroll position`

---

### Task 4: 또렷한 픽셀로 그리는 무대, 낙하와 마중

**Files:**
- Create: `site/src/render/{art,viewport,town,stage}.ts`, `site/src/main.ts`
- Test: `site/test/{viewport,art}.test.ts`, `site/playwright.config.ts`, `site/e2e/story.spec.ts`

**Interfaces:**
- Consumes: Task 3의 `locate`, `scrollFor`, `poseAt`, `Choice`; Task 1의 파일
- Produces:

```ts
export function fitViewport(cssW: number, cssH: number, dpr: number): { width: number; height: number; scale: number }
export interface Art { atlas: Texture; frames: Record<string, Frame>; town: Town; sky(p: SkyPhase): Promise<SkyTextures> }
export async function loadArt(base: string): Promise<Art>
export class TownView { readonly scene: Scene; apply(p: StoryPose, kind: FileKind, seconds: number): void }
export class Stage {
  constructor(canvas: HTMLCanvasElement, art: Art)
  resize(cssW: number, cssH: number, dpr: number): void
  render(p: StoryPose, kind: FileKind, seconds: number): void
  dispose(): void
}
```

- [ ] **Step 1: 실패하는 테스트 쓰기**

```ts
test('about 360 rows of pixels, scaled by a whole number', () => {
  expect(fitViewport(1280, 720, 2)).toEqual({ width: 640, height: 360, scale: 4 })
  expect(fitViewport(390, 844, 3)).toEqual({ width: 168, height: 362, scale: 7 })
  expect(fitViewport(300, 150, 1).scale).toBe(1)
})
```

`art.test.ts`는 커밋된 `atlas.json`과 `town.json`을 읽어 배치의 모든 `frame`이 묶음에 있는지 본다.

- [ ] **Step 2: 실패 확인** — `npm test` → FAIL
- [ ] **Step 3: `fitViewport`** — `scale = max(1, round(cssH × dpr / 360))`, 폭과 높이는 `ceil(css × dpr / scale)`. 캔버스의 CSS 크기는 `크기 × scale / dpr`이고 `image-rendering: pixelated`.
- [ ] **Step 4: `TownView`와 `Stage`**
  - 원근 카메라 `fov 30`. `camera.z = 0`이면 깊이 0의 1 단위가 정확히 1 픽셀이 되는 거리에 둔다. 카메라의 `x`, `y`는 정수로 맞춘다.
  - 깊이: 주민과 파일 +6, 앞 건물 0, 뒤 건물 −4, 숲 −10, 구름 −60·−120·−180, 지형 −200. 하늘 바탕은 카메라에 붙인다. 낙하 구간의 구름은 구름층을 위로 세 번 쌓는다.
  - 텍스처는 `NearestFilter`, 밉맵 없음, `alphaTest 0.5`. 구름만 반투명.
  - 시간대 색은 스프라이트에 곱한다. 시작값: 새벽 `#f6dcd6`, 낮 `#ffffff`, 노을 `#f2c4a2`, 밤 `#5b6aa0`. `docs/images/village.png`, `night.png`와 나란히 놓고 다듬는다. 창문 그림에는 곱하지 않는다.
  - 걸음은 `carryA, carryPassing, carryB, carryPassing` 순서로 `resident.steps`에서 고른다. 시간이 아니라 스크롤이 걸음을 만든다.
  - 구름만 `seconds`로 흐른다: 초당 0.12, 0.32, 0.20.
- [ ] **Step 5: `main.ts`** — 캔버스는 화면에 고정하고 섹션이 그 위로 지나간다. 섹션 높이는 `SCENES`의 `length × 100lvh`로 정해 주소창이 접혀도 변하지 않게 한다. 스크롤 이벤트는 위치만 기록하고 `requestAnimationFrame`에서 그린다. `resize` 때는 직전의 `{scene, t}`를 기억했다가 폭이 바뀐 경우에만 `scrollFor`로 같은 위치에 되돌린다. `document.hidden`이면 멈춘다. 검사를 위해 `document.documentElement.dataset.scene`에 현재 장면을 적는다.
- [ ] **Step 6: 브라우저 검사 쓰기** — `story.spec.ts`
  - `reload mid-story keeps the scene`: `#meet` 중간으로 스크롤 → 새로고침 → `data-scene="meet"`, 캔버스가 한 가지 색이 아님
  - `rotating keeps the scene`: 390×844에서 `#meet` 중간 → 844×390 → 여전히 `meet`, `t` 차이 0.05 이하
  - `scrolling back rewinds`: `#meet` → 맨 위 → `data-scene="desk"`
  - `nothing is fetched from other hosts`: 모든 요청의 호스트가 로컬 서버
- [ ] **Step 7: 통과 확인** — `npm test && npm run build && npm run e2e` → PASS
- [ ] **Step 8: 커밋** — `feat: the fall and the walk, in 3D pixels`

---

### Task 5: 중간 확인 (사용자)

**Files:** 없음

- [ ] **Step 1: 보여주기** — `npm run dev -- --host`로 띄워 같은 Wi-Fi의 휴대폰에서도 열 수 있게 하고, 사용자에게 주소를 준다. 2번과 3번 장면만 완성된 상태라고 알린다.
- [ ] **Step 2: 측정** — Chrome 성능 기록으로 데스크톱과 4배 느린 CPU에서 스크롤하며 프레임 시간을 재고 숫자를 함께 알린다. 목표는 최신 기기 초당 60장, 오래된 기기 30장.
- [ ] **Step 3: 멈추고 답을 기다리기** — 낙하의 느낌, 걷는 속도, 픽셀의 또렷함을 묻는다. **사용자가 계속하자고 하기 전에는 Task 6을 시작하지 않는다.** 바꿀 점은 스펙과 이 계획에 먼저 적는다.

---

### Task 6: 책상과 파일 고르기, 내 책상

**Files:**
- Create: `site/src/render/desk.ts`, `site/src/ui/picker.ts`
- Modify: `site/src/render/stage.ts`, `site/src/main.ts`, `site/src/template.ts`
- Test: `site/e2e/picker.spec.ts`

**Interfaces — Produces:**

```ts
export class DeskView { readonly scene: Scene; setScreen(t: Texture): void; apply(zoom: number, aspect: number): void }
export function mountPicker(root: HTMLElement, o: { choice: Choice; scene(): SceneId; onDrop(k: FileKind): void }): void
```

- [ ] **Step 1: 실패하는 브라우저 검사 쓰기**
  - `each file leads to its own building`: 여섯 버튼을 하나씩 누르면 `data-kind`가 바뀌고 `fall`로 스크롤되며, `#study`에 그 파일의 문구가 보임
  - `dragging a file to the trash works`: 마우스로 끌어 휴지통에 놓으면 누른 것과 같음. 휴지통 밖에 놓으면 제자리로 돌아가고 `desk`에 머묾
  - `keyboard only`: Tab으로 음악 파일까지 가서 Enter → `data-kind="music"`
  - `scrolling without choosing uses the picture`: `data-kind="art"`
  - `a real file dropped on the page does nothing`: `DataTransfer`에 `File`을 담은 `dragover`, `drop`이 `defaultPrevented`이고 주소가 그대로임
  - `again`: `home`의 "다른 파일도 버려 볼까요?" → `desk`, 다른 파일을 고를 수 있음
- [ ] **Step 2: 실패 확인** — `npm run e2e -- picker` → FAIL
- [ ] **Step 3: `DeskView`** — 상자 몇 개로 만든 화면, 받침, 책상. 로고가 없고 특정 제품을 닮지 않는다. 마을은 작은 해상도의 렌더 타깃에 그려 화면 면에 붙인다. `zoom = 1`에서 화면 면이 시야를 정확히 채우고, 그때부터 `Stage`는 마을만 직접 그린다.
- [ ] **Step 4: `mountPicker`** — 파일은 진짜 `<button>`이고 이름표가 있다. 끌기는 Pointer Events로 하고 `pointerType === 'touch'`에서는 하지 않아 스크롤을 막지 않는다. 놓거나 누르면 `choose` 후 `fall`의 시작으로 부드럽게 스크롤한다. 버튼은 `desk`의 `t`가 0.15가 될 때까지 사라지고, 보이지 않을 때는 `inert`다.
- [ ] **Step 5: 통과 확인** — `npm test && npm run e2e` → PASS. 확대가 끝나는 순간을 앞뒤로 천천히 스크롤해 이음매가 보이지 않는지 본다.
- [ ] **Step 6: 커밋** — `feat: pick a file and throw it away`

---

### Task 7: 연구, 성장, 약속

**Files:**
- Create: `site/src/render/growth.ts`
- Modify: `site/src/render/town.ts`, `site/src/style.css`
- Test: `site/test/growth.test.ts`, `site/e2e/story.spec.ts`

**Interfaces — Produces:**

```ts
export interface Standing { key: string; frame: string; x: number; rear: boolean; rise: number }  // rise 0...1
export function standingAt(levels: Item[][], level: number): Standing[]
```

- [ ] **Step 1: 실패하는 테스트 쓰기**

```ts
test('whole levels match the app exactly', () => {
  for (let l = 1; l <= 8; l++)
    expect(standingAt(levels, l).map(({ rise, ...i }) => i)).toEqual(levels[l - 1])
})
test('between levels, old buildings slide and new ones rise', () => {
  const s = standingAt(levels, 1.5), old = new Set(levels[0].map(i => i.key))
  for (const i of s) expect(i.rise).toBe(old.has(i.key) ? 1 : 0.5)
  const a = levels[0].find(i => i.key === 'hall')!, b = levels[1].find(i => i.key === 'hall')!
  expect(s.find(i => i.key === 'hall')!.x).toBeCloseTo((a.x + b.x) / 2)
})
```

- [ ] **Step 2: 실패 확인** — `npm test` → FAIL
- [ ] **Step 3: `standingAt`** — 그림은 단계 사이의 절반(0.5)에서 다음 것으로 바뀐다. `TownView`는 `x`를 정수로 맞추고 `rise`만큼 땅 위로 올라오게 잘라 그린다.
- [ ] **Step 4: 세 장면의 연출** — 연구: 문 안으로 들어가고 연기가 오른 뒤, 어두운 색을 입힌 `relic:unknown`이 물음표와 함께 떠오른다. 성장: 한 단계씩 자라며 카메라가 물러난다. 좁은 화면에서는 고른 연구동에서 회관으로 훑는다. 약속: `windows`가 커지는 만큼 건물의 창문이 회관부터 바깥 순서로 켜지고, 글 뒤에 어두운 판을 깔아 대비를 4.5:1 이상으로 한다.
- [ ] **Step 5: 브라우저 검사** — `the whole story in both languages`: `/`와 `/ko/`에서 일곱 장면을 지나며 제목이 보이고 콘솔 오류가 없음
- [ ] **Step 6: 통과 확인** — `npm test && npm run e2e` → PASS. 8단계의 낮과 밤을 `docs/images/level-8.png`, `night.png`와 비교한다.
- [ ] **Step 7: 커밋** — `feat: study, growth and the promises at night`

---

### Task 8: 내려받기, 이동 메뉴, 언어

**Files:**
- Create: `site/src/ui/{download,nav,language}.ts`, `site/scripts/latest-release.mjs`
- Modify: `site/src/template.ts`, `site/src/main.ts`
- Test: `site/test/{download,language,latest-release}.test.ts`, `site/e2e/ui.spec.ts`

**Interfaces — Produces:**

```ts
export function isMac(n: { platform: string; maxTouchPoints: number }): boolean
export async function sendToMac(url: string, n: Navigator): Promise<'shared' | 'copied' | 'dismissed' | 'failed'>
export function redirectFor(path: 'en' | 'ko', saved: string | null, languages: readonly string[]): Lang | null
export function dmgUrl(release: unknown): string   // latest-release.mjs
```

- [ ] **Step 1: 실패하는 테스트 쓰기**

```ts
test('an iPad says it is a Mac', () => {
  expect(isMac({ platform: 'MacIntel', maxTouchPoints: 0 })).toBe(true)
  expect(isMac({ platform: 'MacIntel', maxTouchPoints: 5 })).toBe(false)
  expect(isMac({ platform: 'iPhone', maxTouchPoints: 5 })).toBe(false)
  expect(isMac({ platform: 'Win32', maxTouchPoints: 0 })).toBe(false)
})
test('the chosen language wins over the browser\'s', () => {
  expect(redirectFor('en', null, ['ko-KR', 'en'])).toBe('ko')
  expect(redirectFor('en', 'en', ['ko-KR'])).toBeNull()
  expect(redirectFor('en', null, ['fr', 'ko'])).toBeNull()
  expect(redirectFor('ko', null, ['en-US'])).toBeNull()
})
test('finds the DMG, or falls back to the release page', () => {
  const page = 'https://github.com/anderpudding/desktop-village/releases/latest'
  const dmg = 'https://github.com/anderpudding/desktop-village/releases/download/v0.1.4/Tucktown-0.1.4.dmg'
  expect(dmgUrl({ assets: [{ browser_download_url: 'https://x/appcast.xml' }, { browser_download_url: dmg }] })).toBe(dmg)
  for (const bad of [null, {}, { assets: [] }, { assets: [{ browser_download_url: 'https://evil.example/a.dmg' }] }])
    expect(dmgUrl(bad)).toBe(page)
})
```

`sendToMac`은 공유 성공, 사용자가 닫음(`AbortError` → `dismissed`, 복사하지 않음), 공유 기능 없음(→ `copied`), 복사도 실패(→ `failed`)를 가짜 `Navigator`로 확인한다.

- [ ] **Step 2: 실패 확인** — `npm test` → FAIL
- [ ] **Step 3: 구현**
  - HTML의 기본은 내려받기 링크다. Mac이 아니면 스크립트가 큰 버튼을 "Mac으로 링크 보내기"로 바꾸고 내려받기는 작게 남긴다. `failed`면 주소를 선택할 수 있는 글자로 보여준다.
  - 언어 이동은 `<head>`의 짧은 인라인 스크립트에서 화면이 그려지기 전에 한다. `localStorage`가 막혀 있어도 오류가 나지 않는다.
  - 이동 메뉴는 `<nav>` 안의 `<a href="#fall">` 같은 진짜 링크다. 현재 장면에 `aria-current`를 붙인다.
  - `latest-release.mjs`는 GitHub의 최신 버전 정보를 받아 `dmgUrl`의 결과를 출력한다. 연결에 실패해도 최신 버전 페이지를 출력하고 0으로 끝난다.
- [ ] **Step 4: 브라우저 검사** — `ui.spec.ts`: 휴대폰 크기에서 큰 버튼이 "Mac으로 링크 보내기", 한국어 브라우저로 `/` → `/ko/`, 언어를 영어로 바꾸고 `/`에 다시 와도 영어, 어느 장면에서나 내려받기가 보임
- [ ] **Step 5: 통과 확인** — `npm test && npm run e2e` → PASS
- [ ] **Step 6: 커밋** — `feat: download, send to a Mac, and switch languages`

---

### Task 9: 3D 없이도 보이는 이야기

**Files:**
- Create: `site/src/fallback.ts`, `site/scripts/capture-stills.mjs`, `site/public/stills/*.png`, `site/public/og/{en,ko}.png`
- Modify: `site/src/{main,template}.ts`, `site/src/style.css`
- Test: `site/e2e/fallback.spec.ts`

**Interfaces — Produces:** `export function showStills(reason: 'reduced-motion' | 'no-webgl' | 'context-lost' | 'load-failed'): void`

- [ ] **Step 1: 실패하는 브라우저 검사 쓰기** — 각각 일곱 장면의 제목, 정지 그림, 내려받기가 보이는지 확인한다.
  - `without scripts` (`javaScriptEnabled: false`)
  - `with reduced motion`: 캔버스가 없고, 파일을 고르면 `study`의 그림과 문구가 바뀌며, 스크롤이 부드럽게 움직이지 않고 바로 이동함
  - `without WebGL`: `getContext`가 `null`
  - `when the context is lost`: `WEBGL_lose_context.loseContext()` 뒤 정지 그림
  - `when the art fails to load`: `atlas.json`이 404
- [ ] **Step 2: 실패 확인** — `npm run e2e -- fallback` → FAIL
- [ ] **Step 3: 정지 그림 뽑기** — `capture-stills.mjs`가 만든 사이트를 960×540으로 열어 `desk, fall, meet, study-<여섯 종류>, grow, promise, home`을 저장한다. 시각은 낮 12시로 고정한다. `og/`는 1200×630으로 노을의 8단계 마을 위에 제목을 얹는다.
- [ ] **Step 4: 구현** — 정지 그림은 `<section>` 안의 `<img loading="lazy">`로 늘 HTML에 있고, 3D가 준비되면 `<html class="live">`가 가린다. `showStills`는 `live`를 떼고 `Stage`를 정리한다. 움직임 줄이기는 방문 중에 바뀌어도 따른다.
- [ ] **Step 5: 통과 확인** — `npm run e2e` → PASS
- [ ] **Step 6: 커밋** — `feat: the story without 3D`

---

### Task 10: 성능과 여러 브라우저

**Files:**
- Create: `site/src/render/quality.ts`, `site/scripts/check-size.mjs`
- Modify: `site/src/render/stage.ts`, `site/playwright.config.ts`, `site/package.json`
- Test: `site/test/quality.test.ts`

**Interfaces — Produces:** `export class Quality { level: 0 | 1 | 2; sample(frameMs: number): void }` — 0은 전부, 1은 구름 한 층, 2는 거기에 해상도 절반.

- [ ] **Step 1: 실패하는 테스트 쓰기** — 60개 표본의 중앙값이 34ms를 넘으면 한 단계 내려가고, 16ms가 이어지면 그대로이며, 2 아래로는 내려가지 않고, 다시 올라가지 않는다(화질이 오락가락하지 않게). 1초가 넘는 표본은 탭 전환으로 보고 버린다.
- [ ] **Step 2: 실패 확인** — `npm test` → FAIL
- [ ] **Step 3: 구현과 불러오는 순서** — 첫 화면에는 HTML, CSS, 글꼴, 스크립트, 그림 묶음, 새벽 하늘만 받는다. 다른 하늘은 바로 앞 장면에서 미리 받는다. `three`는 필요한 것만 가져온다.
- [ ] **Step 4: 용량 검사** — `check-size.mjs`는 `dist/`를 gzip으로 재서 첫 화면 묶음이 1.5MB, 전체(정지 그림과 `og` 제외)가 4MB를 넘으면 1로 끝난다. `npm run build` 뒤에 실행하도록 `npm run check`로 묶는다.
- [ ] **Step 5: 브라우저 넓히기** — Playwright에 Chromium, WebKit, Firefox와 390×844 WebKit을 넣는다.
- [ ] **Step 6: 통과 확인** — `npm run check && npm test && npm run e2e` → 네 환경 모두 PASS. 실제 용량을 기록한다.
- [ ] **Step 7: 커밋** — `perf: keep the website light on older phones`

---

### Task 11: 자동 배포 준비 (공개하지 않음)

**Files:**
- Create: `.github/workflows/site.yml`, `.github/workflows/site-on-release.yml`, `site/README.md`
- Modify: `docs/release.md`

**Interfaces — Consumes:** 저장소 변수 `SITE_URL`(공개 주소, `/`로 끝남), `SITE_PUBLIC`(`true`일 때만 배포)

- [ ] **Step 1: `site.yml`** — `main`의 `site/**` 변경, `site/**`를 바꾼 PR, `workflow_dispatch`에서 실행한다.
  - `build`: Node 22, `npm ci`, `DOWNLOAD_URL="$(node scripts/latest-release.mjs)"`, `SITE_URL`로 빌드, `npm run check`, `npm test`, `npm run e2e`, Pages 묶음 올리기. 권한은 `contents: read`.
  - `deploy`: `github.ref == 'refs/heads/main' && vars.SITE_PUBLIC == 'true'`이고 PR이 아닐 때만. 권한은 `pages: write`, `id-token: write`.
  - 외부 액션은 커밋 해시로 고정한다.
- [ ] **Step 2: `site-on-release.yml`** — `release: published`에서 `gh workflow run site.yml --ref main`만 한다(권한 `actions: write`). Pages 환경은 기본으로 `main`에서만 배포를 허용하므로 태그에서 바로 배포하지 않는다.
- [ ] **Step 3: 하위 경로 확인** — `SITE_URL=https://example.com/desktop-village/ npm run build` 뒤 `dist/`를 `/desktop-village/` 아래에서 띄워 그림, 글꼴, 언어 이동이 되는지 `BASE=/desktop-village/ npm run e2e`로 확인한다. 최상위 경로에서도 한 번 더 한다.
- [ ] **Step 4: 문서** — `site/README.md`에 실행, 검사, 그림 다시 뽑기, 정지 그림 다시 뽑기를 적는다. `docs/release.md`에는 새 버전을 공개하면 사이트의 내려받기 주소가 저절로 바뀐다는 점과, 확인하는 방법을 한 줄씩 더한다.
- [ ] **Step 5: 커밋** — `ci: build the website, ready to publish`

---

### Task 12: 사람의 확인과 공개

**Files:**
- Modify (공개 뒤): `README.md`, `docs/i18n/README.ko.md`

- [ ] **Step 1: 전체 검사** — `swift test`, `npm run check`, `npm test`, `npm run e2e` 모두 PASS
- [ ] **Step 2: 사용자에게 보이기** — 완성된 두 언어의 문구를 표로 주고, 실제 휴대폰에서 처음부터 끝까지 스크롤해 보도록 부탁한다. 앱을 모르는 한두 명에게 보여 주고 "무슨 앱인 것 같아요?"라고 묻는 것도 권한다. 고칠 점을 반영한다.
- [ ] **Step 3: 도메인** — 사용자가 이름을 정해 직접 산다. DNS에 넣을 값은 그때 GitHub 문서에서 확인해 알려준다. 다른 사람이 주소를 가로채지 못하도록 GitHub 계정에서 도메인 확인도 하도록 안내한다.
- [ ] **Step 4: 공개해도 되는지 묻기** — 켤 것(Pages의 출처를 GitHub Actions로, 도메인, HTTPS 강제, 변수 `SITE_URL`과 `SITE_PUBLIC=true`)을 나열하고 **답을 기다린다.**
- [ ] **Step 5: 공개와 확인** — 배포한 뒤 도메인에서 두 언어, 내려받기, 공유 미리보기 그림, HTTPS, `github.io` 주소의 자동 이동을 확인한다.
- [ ] **Step 6: 주소 알리기** — README 두 언어판의 맨 위 링크와 저장소의 홈페이지 칸에 넣는다. 커밋 `docs: link to the website`
