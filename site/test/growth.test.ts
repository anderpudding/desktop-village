import { expect, test } from 'vitest'
import town from '../public/art/town.json'
import { litWindows, standingAt } from '../src/render/growth'

const levels = town.villages.art

test('whole levels match the app exactly', () => {
  for (let l = 1; l <= 8; l++) expect(standingAt(levels, l).map(({ rise, ...i }) => i)).toEqual(levels[l - 1])
})

test('between levels, old buildings slide and new ones rise', () => {
  const s = standingAt(levels, 1.5)
  const old = new Set(levels[0]!.map((i) => i.key))
  for (const i of s) expect(i.rise).toBe(old.has(i.key) ? 1 : 0.5)
  const [a, b] = [levels[0]!, levels[1]!].map((l) => l.find((i) => i.key === 'hall')!)
  expect(s.find((i) => i.key === 'hall')!.x).toBeCloseTo((a!.x + b!.x) / 2)
})

test('pictures change halfway', () => {
  const hall = (l: number) => standingAt(levels, l).find((i) => i.key === 'hall')!.frame
  expect([hall(1.49), hall(1.5), hall(2)]).toEqual(['hall:1', 'hall:2', 'hall:2'])
})

test('windows light up from the hall outwards, one building at a time', () => {
  const s = standingAt(levels, 8)
  expect(litWindows(s, 0).size).toBe(0)
  expect(litWindows(s, 1).size).toBe(s.length)
  expect([...litWindows(s, 0.01)]).toEqual(['hall'])
  let last = 0
  for (let w = 0; w <= 1; w += 0.01) {
    const now = litWindows(s, w).size
    expect(now - last).toBeLessThanOrEqual(1)
    expect(now).toBeGreaterThanOrEqual(last)
    last = now
  }
})
