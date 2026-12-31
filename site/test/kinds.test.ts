import { expect, test } from 'vitest'
import { Choice, KINDS } from '../src/story/kinds'

test('a file is chosen at the desk only', () => {
  const c = new Choice()
  expect(c.kind).toBe('art')
  expect(c.choose('music', 'desk')).toBe(true)
  expect(c.choose('tech', 'grow')).toBe(false)
  expect(c.kind).toBe('music')
})

test('the app\'s six fields and colours', () => {
  expect(Object.fromEntries(KINDS.map((k) => [k.id, k.color]))).toEqual({
    art: '#e0679a', history: '#6d86b8', music: '#d9473f', tech: '#36b59e', trade: '#d6a93a', mystic: '#9a6be0',
  })
})
