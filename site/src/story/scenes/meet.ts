import { anchors, between, ease, part, stepsAt, still, type Scene } from '../pose'

export const meet: Scene = (t, c) => {
  const a = anchors(c)
  const arrived = part(t, 0.05, 0.3)
  const lifted = ease(part(t, 0.34, 0.42))
  const walked = part(t, 0.45, 1)
  const x = between(a.landing - 30, a.landing, arrived) + (a.corner - a.landing) * walked
  return {
    ...still(c),
    camera: { x: between(a.landing, a.corner, walked), y: a.ground, zoom: between(4, 3, ease(part(t, 0, 0.45))) },
    file: { x: t < 0.45 ? a.landing : x, y: 11 * lifted, turn: 0, visible: true },
    resident: { x, steps: stepsAt(x, a.landing), carrying: lifted > 0, visible: t > 0 },
  }
}
