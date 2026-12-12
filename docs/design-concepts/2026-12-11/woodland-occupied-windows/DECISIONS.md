# Occupied nighttime windows

Deliverable slow, warm window responses to real resident visits.
Anchor the approved C-style village, warm lamps, existing independent 22–38s window cycles and cached local lighting.

CAUSE: the visitor's entrance ID is the building composition owner ID. Entering/inside residents request warmth; approaching residents and couriers do not. Exiting starts the return to baseline. Multiple occupants combine as one cause rather than summing brightness.
TIMING: 4s rise, 5s fall through a smoothstep envelope. Select 17 cached levels at the existing ambient cadence (at most 4Hz). Each window retains independent breathing and has a small seeded gain difference. Freeze the response with reduced ambient motion; reset on new geometry/sky so old IDs cannot light unrelated buildings.
COLOR: blend toward restrained warm cream #ffdf84 at at most 70% on existing warm glass. A tiny amber area-light contribution (≤3.5%, further scaled by material response) lands only on that building's nearby opaque surface, within 2px. No new light over the sky, ground, other buildings or colored research emitters.
CACHE: retain 9 existing breathing frames and 17 small transparent warmth frames per window; no per-tick bitmap painting or full-scene rebake. Static windows may respond to occupancy, while retaining their steady baseline otherwise.
REVIEW: phase-to-target ownership, smooth endpoints and mid-transition reversals, shared occupancy, reduced motion, existing cycle compatibility, owner occlusion including rear houses, daylight/color/ground invariance, cache reuse, actual visit-driven native day/night exports and wallpaper equality. Pixelcore light §17 emitter switches and material/occlusion principles are adapted to the native pipeline; no engine port or GPU QA claim.
