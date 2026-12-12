# Woodland residents

Deliverable native resident art and everyday animation in the existing Swift village.
Anchor existing C-style woodland town; the user's own app is authoritative.

FRAME: fixed 7×11 logical-pixel resident canvas, integer display scale; bottom row on the existing horizontal ground. Sky, town placement and building art stay as approved.
PLANES: residents remain in the existing foreground actor plane. Files and carts retain their established ordering.
SHAPE / FORM: tiny head, hair, torso, sleeves, legs and feet assembled from whole-pixel clusters, no heavy outline. Twelve wardrobe profiles vary hat, hair, hem, apron, scarf and satchel shapes as well as color.
MATERIAL / LIGHT: muted moss, plum, ochre, cream and blue cloth; four skin tones, varied hair; no emission. Existing HourLight shades the same cached poses for day and night.
MOTION: four held gait beats driven by distance traveled (two strides and a passing pose), no whole-body bob. Idle residents pause, look around, read a small book or inspect a leafy sprig. Activities have quiet holds and a return to neutral. Per-id timing avoids synchronized blinking and gestures. Carrying and cart pulling use separate arm positions. Delivery claims preempt all pastimes immediately.
CONSTRAINTS: existing delivery speeds and layout unchanged; every pose has a ground contact at y=0. Overhead file height follows the selected resident art provider. Reduced-motion preference suppresses decorative gestures, without stopping the delivery simulation.

Method: pixel-art-sprites patterns (compact readable silhouettes, held walk frames, limited palette) and pixelcore characters §0.5 (6–14px tiny figures from body parts), §5 (distance and stance), §6.4 (small bystander actions), §12 (staggered timing). The native adapter uses these principles and pixelcore refkit measurements; it does not port the app to WebGL or claim the engine/browser test suite passed. Long static holds deliberately preserve the user's calm brief.

Review: native wardrobe/action sheet at integer scales; native day/night village GIFs; binary transparency and palette/bounds/ground-contact checks; deterministic simulation, activity preemption, travel-driven gait and provider forwarding tests. Compare before/after from the actual VillageView renderer.
