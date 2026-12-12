# Quiet building visits

Deliverable native resident visits to visible home/research doorways.
Anchor the approved C-style 7×11 residents, flat ground and sky-centered town.

PLAN: keep existing building PNGs and lighting. Authored entrance anchors follow the skyline generator's front doors: homes/art 5×7; other enclosed research doors 5×6 after ground trimming. Validate the authored handle position. Outdoor research stages, the music shell and greenhouse entrances covered by plants are not usable. Resolve house shifts and foreground occlusion using VillageComposition before giving entrances to the simulation.
MOTION: stroll to the real threshold, pause/turn, recede in two held whole-pixel body poses, then disappear progressively behind the jamb. Open only the existing 3×5/6 interior, with the original header masking the resident. Stay indoors 6–10 seconds; reverse the reveal and take a few steps away. No alpha fades or raised paths; feet remain on the original baseline.
CADENCE: start after 8 seconds; leave 14–24 seconds between starts, 35–60 seconds per resident. At most two visitors, always leaving at least two residents outside, and one reservation per doorway.

DESTINATIONS: alternate home/research preferences when nearby candidates are available, so later towns retain both kinds of everyday visits.
PRIORITY: a visitor still approaching can accept delivery immediately. Residents crossing the threshold or inside cannot collect invisible cargo; outside workers remain available. Visits and social encounters are exclusive. Invalidated entrances/ranges/counts clear visits safely.
RENDER: cache new compact turn/back/jamb poses and the tiny open-door image. Closed doors remain the original PNG. Hide only fully indoor residents; include open doors and visible visitors in the wallpaper snapshot. Reduced motion uses held doorway poses and preserves the visit flow.
REVIEW: actual doorway alignment for all eligible skyline assets and overlapping layouts, deterministic complete visits and occupancy, delivery priority, lifecycle cleanup, integer/palette/ground checks, wallpaper equality and native day/night recordings.

Method: pixel-art-sprites compact silhouette/held-frame patterns and pixelcore tiny figures / contact / occlusion / purposeful bystander actions, adapted to the existing native implementation. No WebGL runtime port or engine QA claim.
