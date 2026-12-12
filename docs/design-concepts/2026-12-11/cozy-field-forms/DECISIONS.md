# Field architecture within the warm cottage village

Deliverable revised native 1–8 research sprites for six fields, integrated into the current app.
Anchor the accepted cottage material palette, horizontal ground, sky-centered C village and calm life effects.

FRAME: individual research canvases at <=48×64 logical pixels, actual widths 14–38; sheets at integer 4×/6×, native village captures at 1280×800. All thresholds share groundY. Civic and house sprites stay byte-identical.
INPUT: the user accepts warmth but finds the common gable cottage too similar. Architectural masses must communicate the field before a sign is read. Existing references supply materials, not a shared building template.
PLANES: the existing native sky, distant terrain, groves, rear/front buildings, residents and effects remain authoritative. Only research-building masks and their authored entrance/chimney coordinates change.
SHAPES/FORMS: art—two offset studio roof planes with tall north-light glazing, broad painter's window; history—a slender archive tower and low reading wing; music—a round rotunda with broad dome, circular rose window and small cupola; tech—an asymmetric clockmaker workshop with large wooden cog/wheel beside a lean-to and small chimney; trade—a low, broad covered market with scalloped canopy, posts, display counters and goods; mystic—a narrow herb-drying turret adjoining a large round glass conservatory and planted beds. Every level starts with this field-specific structure; growth enlarges its characteristic pieces.
MATERIALS: the same three clay roof tones, cream plaster and warm timber as the accepted edition; curved or sloping tiles follow their surface. Brass belongs to the clockwork. Pale glass and small planted clusters belong to the conservatory. No field-color wall or roof coding.
LIGHT: existing native daylight transforms, clay moon rim, warm lamp windows and occupancy transitions. Every research building retains usable warm windows and an authored 5×7 arch entrance. Technical chimneys retain 7 states with exact outlet anchors. No new flash or emissive category colors.
MOTION: keep existing calm environment, visits, routines, smoke and independently timed windows. The architectural wheel/cupola is static, with no new motion operator.
PALETTE: <=32 colors per sprite, exact common clay #8f4e3d/#ba714e/#d79a67, plaster #ead0a4, lamp #ffd76a. Binary-alpha sRGB PNGs.
FORMAT/QA: 48 revised research PNGs; homes/civic aliases regenerated identically; manifest and catalog. Review all 8 levels, sign-free color sheets and solid silhouette sheets. Compare pairwise body-mask overlap against the previous set as supporting evidence, not a substitute for visual review. Validate growth, dimensions, ground contact, doors, chimneys, actual app loading/placement, visits and lighting. Retain a frozen copy of the prior building sprites for honest comparison. Native integration and static artifact checks are authoritative; no browser/GPU test claim.

The pixel-art-sprites silhouette-first pattern and pixelcore shape/form/material decomposition are used together. This existing native project and the user's brief take precedence over a separate WebGL workflow.
