# Occupied-window validation

- **378 Swift tests passed**: VillageCore **306 / 33 suites**, VillageApp **72 / 15 suites**. Five new tests cover phase-driven rise/fall, smooth bounded steps, shared occupancy without additive brightness, reversals, invalid delta time, reduced motion, owner/material masking, cache reuse, steady windows, colored emitters, daylight invariance and actual scene visits.
- Existing window breathing tests still pass: 94–100% baseline, independent 22–38s periods, some steady panes, visible glass masks and cached frame reuse. Seeds are preserved from the original window bounds. Existing reduced-motion scene freeze and snapshot/wallpaper equality tests also pass with occupied windows active.
- The new effect is a smoothstep envelope over a four-second rise / five-second fall, evaluated at the existing ambient cadence. Existing breathing remains underneath a cached warm-cream tint (at most 70% blend), with small seeded per-window gains. The adjacent amber contribution is at most 3.5%, reduced by material response and distance; it affects only opaque pixels owned by the same building. Sky, ground, occluding neighbors and colored emitters are excluded.
- `WindowWarmthStudy` follows actual `VillageView` visits in 120 simulated seconds at seed 17, level 8, no deletion drops or relic glints. The A/B comparison uses the same time, sky, resident positions and baseline breathing, removing only the additional resident warmth through the native picture renderer.

| final native comparison | night home | night research | day home | day research |
|---|---:|---:|---:|---:|
| resident / entrance | 12 / 5 | 14 / 2 | 7 / 13 | 11 / 6 |
| completed visit-and-fade clip frames | 146 | 63 | 83 | 61 |
| peak warmth | 1 | 1 | 0 | 0 |
| final warmth | 0 | 0 | 0 | 0 |
| changed pixels in native 192×128 crop | 148 | 272 | 0 | 0 |

- Night rise excerpts contain 28 frames / 7s; fall excerpts contain 27 frames / 6.75s, including surrounding context. Full view recordings are 1280×800, 96 frames / 24s at simulated t=60–84. Visit crops are enlarged at integer 6× logical scale to 576×384. Every GIF uses 250ms frame holds. `study.json` contains complete phase traces and warmth samples, while `media-validation.json` records decoded media checks and fixed native soil. These are finite recordings, not seamless loops.
- Visually reviewed the native home A/B and research occupied frame: the difference is intentionally small, with brighter cream glass and slight amber landing on its own frontage. Pixelcore refkit measured the occupied crop in [pixelcore-occupied-stats.txt](pixelcore-occupied-stats.txt). This is not an automatic aesthetic verdict or WebGL engine test.
- Final arm64 development bundle built; strict deep codesign verification passed. Original **290/290 PNGs match bundle copies by SHA-256**. Night preview **PID 12885**, finished launching, one on-screen window, empty stderr; disposable data and dummy Trash used.
- Local preview references and diff whitespace checked. Browser rendering and pixelcore GPU/WebGL selftest were not run. No new compiler warnings were introduced; the known ResearchArtStudy timer Sendable warning remains outside this change.

[Design](DECISIONS.md) · [Native comparison](preview.html)
