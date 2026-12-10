# 아트 형식

마을의 모든 그림은 `ArtProvider`(`Sources/VillageApp/Art/ArtProvider.swift`)를 거친다. 지금은 코드로 그리는 `PlaceholderArt`가 이를 구현하고, 최종 아트가 오면 아래 파일들을 읽는 `AtlasArt: ArtProvider`로 바꾼다. 장면 코드는 고치지 않는다.

## 단위

- **논리 픽셀:** 그림의 1px = 논리 1px. 앱이 화면에서 3배(높이 1200pt 이하) 또는 4배로 nearest 확대한다. 폭이 좁은 화면에서는 집이 들어갈 자리가 있도록 2배까지 (아주 좁으면 1배) 줄인다. 파일은 **1배 크기**로 낸다.
- 장면 폭은 화면에 따라 약 430–1300 논리 px. 자리가 모자라면 나무, 유물(등급이 낮은 것부터), 집 순서로 빠진다. 대표 건물과 연구 건물은 빠지지 않는다. 그림이 넓을수록 좁은 화면에 보이는 집이 줄어든다.
- sRGB, 투명 배경 PNG. 스프라이트의 픽셀은 완전 불투명 또는 완전 투명 둘 중 하나 (반투명 픽셀은 시간대 조명을 받지 않는다).

## 원점과 크기

- 원점은 **하단 중앙**. 맨 아래 픽셀 줄이 땅에 닿는다. 아래쪽에 빈 줄을 두지 않는다.
- 좌우 빈 여백도 두지 않는다. 그림의 폭이 곧 배치 폭(`width(of:landmark:)`)이다.

| 종류 | 최대 크기 (폭×높이) | 비고 |
|---|---|---|
| 연구 건물 | 48×64 | 주민은 건물 폭의 한가운데로 배달한다 |
| 대표 건물 | 110×112 | 같은 단계, 그리고 한 단계 위의 어떤 연구 건물보다도 커야 한다 (마을 단계보다 건물 단계가 하나 앞설 수 있다) |
| 집 | 14×24 | 변형 3종 × 낮은 집/높은 집 |
| 나무 | 10×14 | 변형 3종 |
| 유물 기념물 | 13×24 | 등급이 높을수록 크고 화려하게 |
| 주민 | 5×9 | 오른쪽을 보는 걷기 2프레임. 첫 프레임이 서 있는 자세. 왼쪽은 앱이 뒤집는다 |
| 파일 / 묶음(수레) | 5×7 / 13×11 | 분야 색 표시 |

## 파일 이름

| 파일 | 값 |
|---|---|
| `building_<category>_<level>.png` | category: `art history music tech trade mystic`, level: 1–8 |
| `landmark_base_<category\|neutral>_<stage>.png` | stage: 1–8. 1단계는 항상 `neutral` (나무 회관) |
| `landmark_accent_<category>_<stage>.png` | stage: 2–8. 골격 위에 얹는 장식. 골격과 **같은 크기의 캔버스**, 같은 원점 |
| `house_<variant>_<low\|tall>.png` | variant: 0–2 |
| `tree_<variant>.png` | variant: 0–2 |
| `relic_<id>.png`, 없으면 `relic_<grade>.png` | grade: `common rare epic legendary`. 모르는 id는 `common` |
| `villager_<n>_<frame>.png` | n: 0–5, frame: 0–1 |
| `file_<category>.png`, `bundle_<category>.png` | |

하늘(`sky(_:size:)`)과 땅은 화면 크기에 맞춰 코드로 그린다.

## 폴더 구조

```
Resources/Art/<region>/        # 지금은 meadow 하나
  buildings/  landmarks/  houses/  trees/  relics/  actors/
```

## 시간대 조명과 빛나는 색

그림은 **낮 기준**으로 한 벌만 그린다. 새벽·노을·밤에는 앱이 땅·건물·주민에 색을 입힌다. 아래 색과 **정확히 같은** 픽셀은 어두워지지 않고 밤에 주변으로 빛이 번진다. 불빛에만 쓰고, 다른 곳에는 쓰지 않는다.

| 색 | 쓰임 |
|---|---|
| `#ffd76a` | 등불·창문 (낮에는 꺼진 유리색으로 바뀐다) |
| `#f29b38` | 불 |
| `#5ef2d6` | 기술의 불빛 |
| `#ff78f0` | 마법의 불빛 |
| `#fff1c8` | 시계 판 |
| `#ff6b6b` `#ffd166` `#3fc79a` `#4cb4e8` `#b06fe0` | 스테인드글라스 |

목록의 원본은 `Pal.lights`(`Sources/VillageApp/Art/PixelCanvas.swift`)다.

## 지킬 것

- 글씨와 깃발을 넣지 않는다.
- 독창적인 그림이어야 한다. 기존 게임의 캐릭터나 화풍을 따라 하지 않는다.
- 대표 건물이 연구 건물과 똑같아 보이면 안 된다.

## 확인하는 법

`DV_DEMO_SNAPSHOT=<폴더>/`를 주고 앱 실행 파일을 돌리면 창을 열지 않고 모든 단계·하늘·건물 그림을 PNG로 저장하고, 대표 건물 크기 규칙을 검사한다. 다른 스위치는 `Sources/VillageApp/Demo.swift` 위쪽에 있다.
