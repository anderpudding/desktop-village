# A welcoming civic heart for the cottage village

Deliverable a revised native civic landmark across all 8 growth stages, integrated into the existing app.
Anchor the accepted six research architectures and warm cottage materials, sky-centered flat village and calm life effects.

FRAME: civic sprites within 110×112 logical px, growing from 42×34 to 88×62; fixed ground threshold, native integer rendering. Review sheets at 3×/4×, actual village at 1280×800. No elevated foundation or extra paths.
INPUT: the user wants a warmer, more recognizable village center that belongs with the current research buildings. Keep their forms and house art unchanged.
PLANES: existing sky, landscape, groves, rear/front pairs, residents and effects. Only civic landmark PNGs and their manifest entries change.
SHAPE/FORM: a broad, welcoming communal hall with a centered arched porch, layered low clay roofs, paired inhabited wings and a compact clock lantern. The silhouette opens outward at ground level rather than becoming a narrow administrative tower. The clock and centered porch remain its visual anchors from stage 1; side rooms, dormers and shared upper rooms accumulate across growth.
MATERIALS: exact shared terracotta roof ramp, cream plaster, warm timber, small stone threshold and clustered flowers. Short shingle marks follow curved/hipped roof planes; pane groups and wood braces articulate rooms. No category-color roof, tiny text or flags.
LIGHT: use existing lamp windows, native clay roof material response and static moon rim. A warm clock face and broad porch windows reinforce the central axis without a large neon panel. No new emission colors or animated light behavior.
MOTION: preserve existing calm village motion and routines. No new clock-hand or building animation. A clock is a readable architectural marker, not a motion feature.
GROWTH: 1 compact village meeting house with a small clock lantern; 2 paired ground-floor rooms; 3 reading porch and left attic; 4 right communal room and matching attic; 5 framed clock lantern and larger central roof; 6 larger shared upstairs room; 7 expanded side rooflets and flower boxes; 8 a completed, balanced community hall with layered wings. Width/height and opaque area grow monotonically. Each stage remains larger than current/next-stage research buildings.
PALETTE: <=32 colors per native sprite, binary-alpha sRGB PNG. Exact shared clay #8f4e3d/#ba714e/#d79a67, plaster #ead0a4, lamp #ffd76a. Keep the existing 7 landmark filename aliases per stage.
FORMAT/QA: 8 unique civic stages, 56 aliased resource PNGs; keep all 48 research and 16 house PNGs byte-identical. Review standalone growth and solid silhouettes, early/late day/night native village composition, loading and dominance, narrow layouts and life/lighting regressions, bundle parity and actual preview. Native rendering is authoritative; static review HTML does not establish browser/GPU QA.

Use pixel-art-sprites silhouette-first and palette/integer-grid rules, with pixelcore shape/form/material decomposition as an auxiliary. The existing native project takes precedence over a separate WebGL workflow.
