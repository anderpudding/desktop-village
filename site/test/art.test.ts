import { existsSync } from 'node:fs'
import { expect, test } from 'vitest'
import frames from '../public/art/atlas.json'
import town from '../public/art/town.json'
import { skyFiles } from '../src/render/art'

test('every placed picture is in the committed atlas', () => {
  const placed = [...Object.values(town.villages).flat(2), ...town.groves].map((i) => i.frame)
  expect(placed.filter((f) => !(f in frames))).toEqual([])
})

test('every sky the site asks for is committed', () => {
  for (const phase of ['dawn', 'day', 'sunset', 'night'] as const) {
    for (const f of skyFiles(phase)) expect(existsSync(new URL(`../public/art/${f}`, import.meta.url)), f).toBe(true)
  }
})
