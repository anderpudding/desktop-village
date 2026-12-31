import { expect, test } from 'vitest'
import { renderPage } from '../src/template'

const siteUrl = 'https://example.com/desktop-village/'

test('a page is complete without scripts and works under a sub-path', () => {
  const html = renderPage('ko', { siteUrl, downloadUrl: 'https://example.com/a.dmg' })
  const ids = [...html.matchAll(/<section id="(\w+)"/g)].map((m) => m[1])
  expect(ids).toEqual(['desk', 'fall', 'meet', 'study', 'grow', 'promise', 'home'])
  expect(html).toContain('<html lang="ko"')
  expect(html).toContain('href="https://example.com/a.dmg"')
  expect(html).toContain('hreflang="en" href="https://example.com/desktop-village/"')
  expect(html).toContain('rel="canonical" href="https://example.com/desktop-village/ko/"')
  expect(html).toContain('content="https://example.com/desktop-village/og/ko.png"')
})

test('copy cannot break out of the markup', () => {
  const html = renderPage('en', { siteUrl, downloadUrl: 'https://example.com/a.dmg?x="><script>' })
  expect(html).not.toContain('"><script>')
})
