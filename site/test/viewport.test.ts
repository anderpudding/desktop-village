import { expect, test } from 'vitest'
import { fitViewport } from '../src/render/viewport'

test('about 360 rows of pixels, scaled by a whole number', () => {
  expect(fitViewport(1280, 720, 2)).toEqual({ width: 640, height: 360, scale: 4 })
  expect(fitViewport(390, 844, 3)).toEqual({ width: 168, height: 362, scale: 7 })
  expect(fitViewport(300, 150, 1).scale).toBe(1)
})

test('an ultrawide window never sees past the ends of the street', () => {
  for (const [w, h, dpr] of [[2560, 1080, 1], [3440, 1440, 1], [844, 390, 3], [5120, 1440, 2]] as const) {
    expect(fitViewport(w, h, dpr).width).toBeLessThanOrEqual(640)
  }
})
