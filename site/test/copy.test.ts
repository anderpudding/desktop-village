import { readFileSync } from 'node:fs'
import { expect, test } from 'vitest'
import { copy } from '../src/copy'

const paths = (o: object, p = ''): string[] =>
  Object.entries(o).flatMap(([k, v]) => (typeof v === 'object' ? paths(v, `${p}${k}.`) : [`${p}${k}`]))

test('both languages have the same entries, none empty', () => {
  expect(paths(copy.ko)).toEqual(paths(copy.en))
  expect(JSON.stringify(copy)).not.toContain('""')
})

test('the Korean copy keeps the facts and the tone', () => {
  const text = JSON.stringify(copy.ko)
  expect(text).not.toMatch(/비우면|예술/)
  expect(copy.ko.scenes.grow.body).toContain('몇 달')
  expect(copy.ko.scenes.study.body).toMatch(/10분.*2시간/)
  expect(copy.ko.promise.looks.join()).toContain('이름')
  for (const s of [...copy.ko.promise.looks, ...copy.ko.promise.never, copy.ko.promise.access]) {
    expect(s).toMatch(/니다\.$/)
  }
  expect(copy.ko.ui.requirements).toMatch(/무료.*macOS 14.*공증/)
})

test('the pixel font has every letter of the headings', () => {
  const charset = new Set(readFileSync(new URL('../src/font-charset.txt', import.meta.url), 'utf8'))
  for (const c of Object.values(copy)) {
    const headings = [...Object.values(c.scenes).map((s) => s.title), ...Object.values(c.files).map((f) => f.name)]
    for (const letter of headings.join('')) expect(charset, letter).toContain(letter)
  }
})
