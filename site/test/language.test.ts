import { expect, test } from 'vitest'
import { redirectFor } from '../src/ui/language'

test("the chosen language wins over the browser's", () => {
  expect(redirectFor('en', null, ['ko-KR', 'en'])).toBe('ko')
  expect(redirectFor('en', 'en', ['ko-KR'])).toBeNull()
  expect(redirectFor('en', 'ko', ['en-US'])).toBe('ko')
  expect(redirectFor('en', null, ['fr', 'ko'])).toBeNull()
  expect(redirectFor('en', null, [])).toBeNull()
  // Its own address was asked for.
  expect(redirectFor('ko', null, ['en-US'])).toBeNull()
  expect(redirectFor('ko', 'en', ['en-US'])).toBeNull()
})
