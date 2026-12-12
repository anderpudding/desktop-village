# Daily routine validation

- **373 Swift tests passed**: VillageCore **306 / 33 suites**, VillageApp **67 / 14 suites**. Five new tests cover destination and residence-time differences across three seeds, all four phases at populations 4/8/18, safe outdoor population, uninterrupted phase changes, idempotent refreshes, delivery under night occupancy and actual scene-to-simulation phase forwarding.
- Multi-seed observations run 600 simulated seconds per day/night seed (7, 17, 51). Each day favors research visits/time; each night favors homes and spends more than twice as many resident-seconds at home as its paired day. Home errands by day and late research visits still occur. Population checks cover dawn/day/sunset/night at three town sizes.
- Existing visit, encounter, cargo, layout, palette, reduced-motion and live wallpaper tests pass. The nighttime full visit/wallpaper test now observes long enough for the extended home rest. Walking, fetching and carrying speeds are unchanged.
- `VillageView` forwards its resolved sky to `configureRoutine`; normal automatic sky already refreshes from local time through the existing two-second desktop sync. Fixed sky uses the same path. Changing sky updates future choices only: resident position, current visit phase/elapsed time and captured indoor duration remain intact.
- Actual native observation: seed 17, level 8, **18 residents**, 120 simulated seconds per phase, no deletion drops or relic glints. Results come from `VillageView.residentsInTown`, not a standalone policy calculation:

| observation | day | night |
|---|---:|---:|
| research visit starts | 5 | 2 |
| home visit starts | 2 | 6 |
| mean residents indoors at home | 0.081 | 1.302 |
| mean visible residents | 17.481 | 16.588 |
| minimum visible residents | 17 | 15 |
| minimum residents outside any visit | 16 | 15 |

- The policy guarantees at least ceil(75%) outdoors, at least two where population allows, and phase caps of 2/2/3/4. Ongoing visits may temporarily exceed a newly lowered phase cap, but keep the same 75% outdoor bound and finish normally. Missing/busy preferred doorways fall back to usable nearby ones. Individual timing avoids a synchronized mass return.
- Final bundle recordings are native 1280×800, **96 frames at 250ms / 24 seconds**, taken from simulated t=60–84. `street.gif` is a 1280×200 integer crop of the same frames; the product composition is unchanged. Per-sky `study.json` contains measured behavior, and `media-validation.json` contains decoded media checks and unchanged native soil strip. These are finite observations, not seamless loops.
- Visually reviewed native day/night town strips. Pixelcore refkit measured their value/color distribution: [day](pixelcore-day-stats.txt), [night](pixelcore-night-stats.txt). This is a supporting observation, not automatic aesthetic approval or an engine test.
- Final arm64 development bundle built; strict deep codesign verification passed. **290/290 source and bundled PNG SHA-256 hashes match**. Night preview PID **3615**, finished launching, one on-screen window, empty stderr; disposable data and dummy Trash used.
- Local HTML media/links and diff whitespace checked. Browser rendering, wall-clock overnight observation and pixelcore WebGL/GPU selftest were not run. The pre-existing ResearchArtStudy timer Sendable warning remains; no new routine warnings were introduced.

[Routine decisions](DECISIONS.md) · [Native comparison](preview.html)
