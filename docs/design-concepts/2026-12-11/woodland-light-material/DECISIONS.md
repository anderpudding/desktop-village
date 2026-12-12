# C 스타일 마을: 조명과 재질 다듬기

Deliverable: native-app refinement. pixelcore is auxiliary design guidance; native renderer and PNG authoring remain authoritative.
Anchor: current approved woodland village, before-day.png and before-night.png.

FRAME: 1280×800 preview at 2× integer display scale; verify 427/640/1200 logical widths and 1/4/8 village stages. Same sky and camera.
INPUT: User requests a further pass on lighting and building detail, retaining C style, sky-led composition, one flat ground row and calm atmosphere.
PLANES: Existing sky, stars, three cloud bands, low horizon, woodland, rear/front architecture and residents. No new depth bands or ground levels.
SHAPES: Preserve every building PNG size, alpha mask, warm/coloured emitter pixel and chimney mouth. Preserve all placement widths and pairing.
FORMS: Existing roof slopes, beams, shallow window recesses and stone faces. Make surface courses follow their roof profile; give frames and eaves a shallow contact shade.
MATERIALS: Moss/slate/plum roof courses in 2–3px clusters; timber grain in coherent 2–4px runs; staggered stone joints; sparse plaster repairs. Existing palette, <=32 opaque colours per sprite, binary alpha.
LIGHT: Existing hour tint. At night a weak cool roof-edge reflection and warm soft window spill on that building's own plaster/wood/stone. Warm windows are area emitters, not one equal-strength light per glowing pixel. Limit wall bounce, thin low grass spill and tiny air halo; keep emitter cores intact. Dawn/sunset weaker, day unchanged by local lighting.
MOTION: Existing clocks, phases, amplitudes and 4Hz ambient updates. Keep warm window modulation, stars, fireflies, trees, clouds and smoke unchanged.
PALETTE: Current sage/plum/wood/plaster/stone ramps, warm interiors against cool night ambient. Computed runtime reflections may blend colours; source PNGs stay in their authored palette.
FORMAT: Before/after native PNGs for day and night, native 12-second GIF, 4× material sheet, comparison HTML, validation records.
QA: sky pixels/placement and silhouette invariance; emissive masks and chimney anchors; native 1× readability and 4× texture; receiver-aware warm light with no front-building leaks; ground contact; existing animation/reduced-motion and wallpaper checks.

## Surface / light decomposition

| Plane | Shape / form | Material | Light / motion |
|---|---|---|---|
| Wide sky | Existing clouds, moon, stars | Existing palette | Existing sky and motion |
| Village roofs | Existing sloping silhouettes | Layered moss, plum tile, slate | Small cool exposed edge at night; static |
| Frontages | Existing beams and recessed windows | Timber, plaster, masonry, glass | Window area spill on local receivers; existing window cycle |
| Rear houses | Existing paired position | Same materials with rear colour treatment | Own windows remain behind the nearer building |
| Flat verge | Existing thin strip | Grass and soil | Very short warm spill from low windows; fixed baseline |

## pixelcore references used

`references/surfaces.md` (shape/form/material and surface coordinates), `references/light.md` §3/7/20/21 (light story, soft area sources, contact and emissive clusters), and `references/translate.md` §2 (the user's existing game wins over defaults). Applied to the native pipeline; WebGL page capture and engine-specific round metrics are not native app validation.
