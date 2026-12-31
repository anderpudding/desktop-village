import { expect, test } from 'vitest'
import { screenPlace, screenSize } from '../src/render/desk'

const views = [[640, 360], [360, 640], [168, 364], [160, 284], [640, 300], [512, 384], [640, 180]] as const

test('the Mac shows at least all of the view, centred', () => {
  for (const [w, h] of views) {
    const s = screenSize(w, h)
    expect(s.width).toBeGreaterThanOrEqual(w)
    expect(s.height).toBeGreaterThanOrEqual(h)
    expect((s.width - w) % 2).toBe(0)
  }
})

test('the Mac is inside the view at both ends of the story', () => {
  for (const [w, h] of views) {
    for (const last of [false, true]) {
      const r = screenPlace(w, h, false, last)
      for (const v of [r.x, r.y, 1 - r.x - r.w, 1 - r.y - r.h]) expect(v).toBeGreaterThan(0)
    }
  }
})

test('at the end it stands beside the words on a wide view, and below them on a tall one', () => {
  for (const [w, h] of views) {
    const [first, last] = [screenPlace(w, h, false), screenPlace(w, h, false, true)]
    if (w > h) expect(last.x).toBeGreaterThanOrEqual(0.47)
    else expect(last.y).toBeGreaterThan(first.y)
  }
})
