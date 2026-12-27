# 따뜻한 숲 마을의 유물 30종 — 1단계 검토

Deliverable 30 original native PNGs, reproducible scripts, labeled light/dark 8× sheets and a solid silhouette sheet. Stop for user approval before app integration.
Anchor the user's attached brief, the accepted cottage material family and existing Relics.swift identities.

FRAME: side-on objects, common <=11×12, rare <=12×16, epic <=13×20, legendary <=13×24 native pixels; transparent binary-alpha sRGB RGBA8 PNG. Whole-pixel 8× sheets. Tight crop on all four edges; the lowest occupied row meets the ground. No generic shared pedestal.
INPUT: the attachment explicitly requires a two-stage approval process. Stage 1 is art and independent validation only. Use branch feat/relic-art; no push, PR, merge or app launch. Existing catalog metadata, application code, final village artwork and protected documentation stay unchanged.
PLANES: individual artifact on transparency. In the review sheets, only a neutral paper or dark blue-gray backdrop and labels are added; neither is part of the sprites.
SHAPES: each object has its own authored pixel rows. Box silhouettes are open flaps / knotted soft bundle / rectangular wood crate plus bedroll / rounded metal-banded lid. Paper silhouettes are a tall hanging scroll / irregular paper tower and ribbon / spread two-page album / triangular folded boat. All 30 are also reviewed as solid masks at the same scale.
FORMS: upper-left highlights, warm base tones and cool/warm shadow steps following each material. Mirror and metal carry small fixed reflected highlights. Cloth, fur, leaves and wood use clustered marks, not random noise or smoothed gradients.
MATERIALS: shared clay #8f4e3d/#ba714e/#d79a67, wood #7a4b2a and warm grain ramps, ordinary gold #f2c14e with amber shadows, paper/marble #ece5d6, muted leaf/glass/cloth ramps. Aim for approximately 12 colors per object, with a 14-color review ceiling.
LIGHT: albedo highlights imply a key from upper left. Only the lantern flame uses exact #ffd76a emission. Gold, the mounted star, shell glint, pale ghost and dew highlights are reflective material colors, never reserved Pal.lights values. Existing native lighting will be assessed only after approval.
MOTION: none; all 30 are still sprites, including fully opaque held steam above the mug. No app behavior changes.
FORMAT/QA: deterministic PNG encoder with no timestamps; independent CRC/filter/RGBA/alpha/bounds/grade/catalog/hash/mask checks. Export both light and dark contact sheets with Korean names grouped by grade, plus solid silhouettes. Read the exported sheets and revise unclear shapes before asking for approval. No browser/GPU or app verification is claimed in stage 1.

## 스킬 적용

- pixel-art-sprites: silhouette first, material ramps, limited palette, native integer grid, binary edges and nearest-neighbor enlargement.
- pixelcore: decompose each artifact into shape / form / material / emitted or reflected light. Its reference-to-form method is auxiliary to the user's explicitly requested native PNG/script workflow; no separate engine port.

## 방향 조정

- 단독 금화와 별은 문양·재질 반사로 표현한다. 작은 유물이 밤 마을 전체를 밝히지 않도록 발광색을 넣지 않는다.
- 두루마리의 걸대와 가면·별의 막대, 양말 걸이·종각·문틀은 제안된 물건의 일부로만 넣고 공통 기념비 받침은 쓰지 않는다.
- 김은 두 개의 짧은 불투명 곡선으로 두어 작은 크기에서 머그컵 손잡이와 분리해서 읽히도록 한다.

승인 후에만 PNG 로딩 우선순위, AtlasArt 테스트, 유물 규격 문서와 실제 마을·도감·릴리스 검증을 진행한다.
