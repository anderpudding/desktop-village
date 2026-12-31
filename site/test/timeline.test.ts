import { expect, test } from 'vitest'
import { locate, SCENES, scrollFor } from '../src/story/timeline'

const tops = [0, 1500, 3500, 5500, 7500, 10500, 13000]
const end = 13500

test('locates scenes, and clamps rubber-band scrolling', () => {
  expect(locate(-80, tops, end)).toEqual({ scene: 'desk', t: 0 })
  expect(locate(2500, tops, end)).toEqual({ scene: 'fall', t: 0.5 })
  expect(locate(1500, tops, end)).toEqual({ scene: 'fall', t: 0 })
  expect(locate(99999, tops, end)).toEqual({ scene: 'home', t: 1 })
})

test('scrollFor undoes locate', () => {
  for (const y of [0, 700, 4100, 9000, 13400]) {
    const p = locate(y, tops, end)
    expect(scrollFor(p.scene, p.t, tops, end)).toBeCloseTo(y)
  }
})

test('a page too short to scroll is at its start, not nowhere', () => {
  expect(locate(0, [0, 0, 0, 0, 0, 0, 0], 0).t).toBe(1)
})

test('seven scenes in the order of the page', () => {
  expect(SCENES.map((s) => s.id)).toEqual(['desk', 'fall', 'meet', 'study', 'grow', 'promise', 'home'])
})
