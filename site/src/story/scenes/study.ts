import { anchors, between, ease, part, stepsAt, still, type Scene } from '../pose'

export const study: Scene = (t, c) => {
  const a = anchors(c)
  const x = between(a.corner, a.door, part(t, 0, 0.3))
  const outside = t < 0.32
  return {
    ...still(c),
    camera: { x: between(a.corner, a.door, ease(part(t, 0, 0.4))), y: a.ground, zoom: 3 },
    file: { x, y: 11, turn: 0, visible: outside },
    resident: { x, steps: stepsAt(x, a.landing), carrying: true, visible: outside },
    smoke: part(t, 0.35, 0.5),
    relic: ease(part(t, 0.6, 0.85)),
  }
}
