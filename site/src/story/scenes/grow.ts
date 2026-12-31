import { anchors, between, ease, part, still, type Scene } from '../pose'

export const grow: Scene = (t, c) => {
  const a = anchors(c)
  const back = ease(part(t, 0.05, 0.45))
  // Narrow screens never see the whole street, so the view drifts from the new building to the hall.
  const zoom = between(3, 1, back)
  const half = c.viewWidth / 2 / zoom
  const x = between(a.door, a.middle, ease(part(t, 0.05, 0.8)))
  return {
    ...still(c),
    camera: { x: Math.min(c.town.width - half, Math.max(half, x)), y: a.ground, zoom },
    sky: { from: 'day', to: 'sunset', mix: part(t, 0.3, 0.8) },
    level: 1 + 7 * part(t, 0.12, 0.92),
    smoke: 1,
    relic: 1 - part(t, 0, 0.1),
  }
}
