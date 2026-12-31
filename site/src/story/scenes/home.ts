import { phaseAt } from '../sky'
import { anchors, between, ease, part, still, type Scene } from '../pose'

/** Down again to a village at its beginning, and out of the screen, at the visitor's own hour. */
export const home: Scene = (t, c) => {
  const a = anchors(c)
  const now = phaseAt(c.hour)
  return {
    ...still(c),
    ending: true,
    deskZoom: 1 - ease(part(t, 0.4, 1)),
    camera: { x: a.middle, y: between(a.sky, a.ground, ease(part(t, 0, 0.5))), zoom: 1 },
    sky: { from: 'night', to: now, mix: part(t, 0, 0.3) },
    windows: now === 'night' ? 1 : 1 - part(t, 0, 0.3),
    smoke: 1,
  }
}
