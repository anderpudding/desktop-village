import { expect, test } from 'vitest'
import { Quality } from '../src/render/quality'

const feed = (q: Quality, ms: number, n: number) => {
  for (let i = 0; i < n; i++) q.sample(ms)
}

test('slow frames lower it step by step, and never below 2', () => {
  const q = new Quality()
  feed(q, 40, 59)
  expect(q.level).toBe(0)
  feed(q, 40, 1)
  expect(q.level).toBe(1)
  feed(q, 40, 60)
  expect(q.level).toBe(2)
  feed(q, 40, 600)
  expect(q.level).toBe(2)
})

test('30 frames a second are enough, and a few slow frames do not count', () => {
  const q = new Quality()
  feed(q, 33.4, 300)
  expect(q.level).toBe(0)
  for (let i = 0; i < 300; i++) q.sample(i % 3 ? 16 : 90)
  expect(q.level).toBe(0)
})

test('it does not come back up', () => {
  const q = new Quality()
  feed(q, 50, 60)
  feed(q, 16, 1000)
  expect(q.level).toBe(1)
})

test('coming back to the tab is not a slow frame', () => {
  const q = new Quality()
  feed(q, 5000, 200)
  expect(q.level).toBe(0)
})
