import { anchors, between, ease, part, still, type Scene } from '../pose'

export const fall: Scene = (t, c) => {
  const a = anchors(c)
  // The view stops at the ground; the file goes on to land in front of it.
  const drop = ease(part(t, 0, 0.88))
  const y = between(a.sky, a.ground, drop)
  const sway = Math.sin(t * Math.PI * 5) * Math.sin(t * Math.PI)
  return {
    ...still(c),
    camera: { x: a.landing, y, zoom: 4 },
    sky: { from: 'dawn', to: 'day', mix: part(t, 0.15, 0.7) },
    file: { x: a.landing + sway * 7, y: y + between(a.held, -a.ground, part(t, 0.7, 1) ** 2), turn: sway * 0.5, visible: true },
  }
}
