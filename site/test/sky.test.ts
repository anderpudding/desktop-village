import { expect, test } from 'vitest'
import { phaseAt } from '../src/story/sky'

test("the sky keeps the app's hours", () => {
  expect([4, 5, 6, 7, 16, 17, 18, 19].map(phaseAt)).toEqual([
    'night', 'dawn', 'dawn', 'day', 'day', 'sunset', 'sunset', 'night',
  ])
})
