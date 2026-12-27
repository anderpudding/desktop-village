# 유물 30종 — 승인 후 앱 연결 및 검증

사용자가 1단계 유물 아트를 승인한 뒤 `feat/relic-art`에서 2단계를 수행했다. 승인한 PNG 30개는 카탈로그 SHA-256과 그대로 일치한다.

## 변경

- `Sources/VillageApp/Art/AtlasArt.swift`: 알려진 유물 ID는 `relics/relic_<id>.png` → 해당 `relic_<grade>.png` → 기존 `PlaceholderArt` 순서로 찾는다. 최대 크기는 13×24다. 읽을 수 없거나 크기가 넘는 PNG는 다음 대체 경로로 넘어간다. 모르는 ID는 임시 그림을 사용한다. `.tree`는 이전과 같이 임시 그림을 사용한다.
- `Tests/VillageAppTests/AtlasArtTests.swift`: 30종의 PNG 픽셀·크기·고유성과 레이아웃 폭, 네 등급의 ID/등급 우선순위, 누락·손상·폭/높이 초과, 모르는 ID 및 나무 동작을 검증하는 테스트 3개를 추가했다. 우선순위 테스트는 네 등급을 각각 실행한다. 기존 테스트의 기대값은 바꾸지 않았다.
- `docs/art-format.md`: 유물의 등급별 규격·폴더·팔레트·발광색·생성/검증 명령과 대체 규칙을 반영했다.
- 이 검토 폴더: 실제 앱이 출력한 낮·밤 마을과 30종 도감, 결과 JSON과 검토 페이지를 추가했다.

유물 ID·이름·설명·등급·확률·조건과 건물·집·회관·주민·하늘 원본은 변경하지 않았다. `README.md`, `docs/release.md`, `RelicBookView.swift`, `PixelCanvas.swift`도 그대로다. 기존 보호 파일과 승인 PNG의 해시를 대조했다. 원격 push·PR·병합은 하지 않았다.

## 자동 검증 결과

| 확인 | 결과 |
|---|---|
| `python3 -B scripts/art/validate_relics.py` | 30종 통과. 규격·CRC·sRGB/RGBA8·이진 알파·밀착 경계·고유 그림/실루엣·발광색 검증 |
| 일반 `swift test` | Core 331개 / 34 suite + App 88개 / 19 suite = **419개 통과** |
| `swift test -Xswiftc -DDV_RELEASE --scratch-path <tmp>/release-build` | Core 328개 / 33 suite + App 83개 / 19 suite = **411개 통과** |
| `swift build --product VillageApp` | 성공 |
| 디버그·DV_RELEASE 앱/테스트 리소스 | 승인 PNG 30개가 소스와 SHA-256 일치 |

릴리스 검증은 요청한 `DV_RELEASE` 컴파일 조건으로 별도 임시 빌드 폴더에서 실행했다. 이 조건에서 빠지는 개발 전용 테스트 때문에 개수가 다르다. 실제 배포용 앱을 실행하거나 설치한 것은 아니다. [테스트 요약](app/test-results.txt), [구조화한 결과](app-validation.json).

## 실제 마을과 도감

모든 앱 실행에 같은 임시 `DV_DATA_DIR`와 가짜 `DV_TRASH_DIR`를 지정했다. 먼저 요청한 1728×1117 / 8단계의 전체 스냅샷 명령을 실행하고, 동일한 8단계 마을을 낮과 밤으로 따로 출력했다. 실제 실행 파일은 `swift build`로 만든 `.build/debug/VillageApp`이다.

```sh
DV_DATA_DIR=<tmp>/data DV_TRASH_DIR=<tmp>/trash \
DV_DEMO_LEVEL=8 DV_DEMO_SIZE=1728x1117 \
DV_DEMO_SNAPSHOT=<tmp>/shots/ .build/debug/VillageApp

# 같은 8단계의 낮/밤 비교는 각각 다음처럼 단일 파일로 출력한다.
DV_DATA_DIR=<tmp>/data DV_TRASH_DIR=<tmp>/trash \
DV_DEMO_LEVEL=8 DV_DEMO_SIZE=1728x1117 DV_DEMO_SKY=night \
DV_DEMO_SNAPSHOT=<tmp>/shots/level8-night.png .build/debug/VillageApp

DV_DATA_DIR=<tmp>/data DV_TRASH_DIR=<tmp>/trash \
DV_UI_SNAPSHOT=<tmp>/ui/ui- .build/debug/VillageApp
```

- 8단계 낮·밤 마을: 각각 1728×1117. 보이는 유물의 바닥 접지, 전체 윤곽, 명암과 픽셀 선명도를 직접 확인했다. 일반 마을은 기존 배치 규칙에 따라 선택된 유물만 표시한다.
- `relics-all`: 한국어·영어 × 밝은·어두운 테마의 네 화면을 모두 직접 확인했다. 각 화면은 860×1928이고, 30개 발견 상태에서 30종이 모두 표시된다. 가장 아래 전설 유물의 발·문틀·종각까지 잘리지 않으며 이름·설명과 겹치지 않는다.
- 도감은 기존 `interpolation(.none)`의 3배 표현을 그대로 사용한다. 최대 24px인 전설 유물은 72px 그림 영역 안에 들어간다. 실제 캡처에서 새 그림이 흐리게 보이거나 가장자리가 잘리는 현상을 관찰하지 않았다.
- 앱이 사용하는 `AtlasArt`로 출력한 전체 스프라이트 시트도 보존했다. [네이티브 시트](app/loaded-sprites.png).

화면 검토는 단순 배경색을 바꾼 시안이 아닌 실제 네이티브 렌더와 SwiftUI 도감 출력물이다. 낮/밤의 주민과 배달 파일 위치는 실행마다 다르므로 동일 프레임 픽셀 차이 비교로 주장하지 않는다.

## 실행 범위와 한계

기존 실행 중인 앱을 종료하거나 기존 앱 번들을 덮어쓰지 않았다. 사용자 실데이터, `build/user-test`, 실제 휴지통 및 바탕화면을 대상으로 실행하지 않았다. 스냅샷 명령은 `main.swift`에서 저장소 초기화·중복 실행 종료 로직보다 먼저 처리되어 오프스크린 출력 후 종료한다. UI 스냅샷은 기존 임시 저장소/가짜 설정 검사를 사용한다.

실제 사용자 저장 파일에서의 발견 조건·획득 흐름은 건드리지 않았으며, 이번 검증은 테스트와 임시 도감·마을을 대상으로 했다. 릴리스 조건의 테스트는 통과했지만 설치·서명·배포 및 릴리스 앱의 실제 실행은 수행하지 않았다. 검토 HTML은 정적 링크·이미지 비율을 검사했고 브라우저 레이아웃이나 WebGL/GPU 렌더 검증으로 주장하지 않는다.
