import { execFile } from 'node:child_process'
import { promisify } from 'node:util'
import { expect, test } from 'vitest'
import { dmgUrl } from '../scripts/latest-release.mjs'

const page = 'https://github.com/anderpudding/desktop-village/releases/latest'
const dmg = 'https://github.com/anderpudding/desktop-village/releases/download/v0.1.4/Tucktown-0.1.4.dmg'

test('finds the DMG, or falls back to the release page', () => {
  expect(dmgUrl({ assets: [{ browser_download_url: 'https://x/appcast.xml' }, { browser_download_url: dmg }] })).toBe(dmg)
  for (const bad of [null, {}, { assets: [] }, { assets: [null, {}] }, { assets: [{ browser_download_url: 'https://evil.example/a.dmg' }] }]) {
    expect(dmgUrl(bad)).toBe(page)
  }
})

test('without a connection it still prints an address and succeeds', async () => {
  const { stdout } = await promisify(execFile)(process.execPath, ['scripts/latest-release.mjs'], {
    env: { ...process.env, GITHUB_API_URL: 'http://127.0.0.1:1' },
  })
  expect(stdout.trim()).toBe(page)
})
