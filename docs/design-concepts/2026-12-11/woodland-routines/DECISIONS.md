# Gentle daily routines

Deliverable time-of-day resident habits in the existing native C-style village.
Anchor the approved skyline, door transitions, 7×11 residents and quiet outdoor life.

SCOPE: change destination selection, indoor holds and safe visitor budgets. Art, walking/delivery speeds, greeting gestures, sky, ground and lighting remain as approved. pixelcore's purposeful background activity and held timing guide the cadence; native Swift remains authoritative.

| phase | preferred destination cycle | home hold | research hold | starts | visitor cap |
|---|---|---|---|---|---|
| dawn | home / research | 10–16s | 8–12s | 16–24s | 2 |
| day | research / research / home / research | 6–10s | 8–14s | 14–20s | 2 |
| sunset | home / research / home | 14–22s | 6–10s | 16–22s | 3 |
| night | home / home / research / home / home | 24–38s | 6–10s | 12–18s | 4 |

Population guard: the phase cap is also limited to population minus max(2, ceil(75% of population)). Approaching, threshold and leaving residents count against the same budget, so the visible/outdoor floor is conservative. Busy/missing/occluded preferred doors fall back to other nearby usable doors. Every resident retains an individual cooldown.

Transitions: the resolved scene sky (automatic local time or the user's fixed phase) configures the routine. Existing visits keep their captured indoor duration and finish normally. Existing timers and paths are preserved; only new visits use the new pattern. A smaller daytime cap waits for older visits to finish rather than ejecting residents.

Validation: multi-seed observations of destination counts and residence time, all-phase population bounds, preservation across time changes, delivery under night occupancy, and actual scene phase forwarding. Native fixed-seed day/night recordings and measured outdoor/indoor populations accompany the preview. No browser/WebGL engine QA claim.
