import { anchors, between, ease, part, still, type Scene } from '../pose'

/** The screen comes closer until it is all there is, and the file drops into view. */
export const desk: Scene = (t, c) => {
  const a = anchors(c)
  const near = ease(part(t, 0.4, 1))
  return {
    ...still(c),
    deskZoom: near,
    camera: { x: a.landing, y: a.sky, zoom: between(1, 4, near) },
    sky: { from: 'dawn', to: 'day', mix: 0 },
    file: { x: a.landing, y: a.sky + between(130, a.held, ease(part(t, 0.7, 1))), turn: 0, visible: t > 0.7 },
  }
}
