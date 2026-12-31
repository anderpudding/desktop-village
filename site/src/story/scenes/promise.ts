import { anchors, between, ease, part, still, type Scene } from '../pose'

export const promise: Scene = (t, c) => {
  const a = anchors(c)
  return {
    ...still(c),
    camera: { x: a.middle, y: between(a.ground, a.sky, ease(part(t, 0.85, 1))), zoom: 1 },
    sky: { from: 'sunset', to: 'night', mix: part(t, 0, 0.3) },
    level: 8,
    windows: part(t, 0.15, 0.6),
    smoke: 1,
  }
}
