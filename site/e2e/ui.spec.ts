import { devices, expect, test } from '@playwright/test'
import { goTo, state } from './helpers'

const { defaultBrowserType: _, ...pixel } = devices['Pixel 7']

test.describe('on a Mac', () => {
  test.skip(({ isMobile }) => isMobile, 'a phone is not a Mac')

  test('both buttons download', async ({ page }) => {
    await page.addInitScript(() => Object.defineProperty(navigator, 'platform', { value: 'MacIntel' }))
    await page.goto('./')
    await page.waitForSelector('html.live')
    for (const a of await page.locator('[data-download]').all()) expect(await a.getAttribute('href')).toContain('/releases/')
    await expect(page.locator('[data-send]')).toBeHidden()
  })
})

test.describe('on a phone', () => {
  test.use({ ...pixel, locale: 'en-US' })
  test.skip(({ browserName }) => browserName !== 'chromium')

  test('the big button sends the link to a Mac', async ({ page }) => {
    await page.addInitScript(() => {
      Object.defineProperty(navigator, 'platform', { value: 'Linux armv81' })
      Object.defineProperty(navigator, 'share', { value: undefined })
      Object.defineProperty(navigator, 'clipboard', { value: { writeText: async (t: string) => void ((window as never as { copied: string }).copied = t) } })
    })
    await page.goto('./')
    await page.waitForSelector('html.live[data-scene]')
    await page.locator('header .button').click()
    await expect.poll(async () => (await state(page)).scene).toBe('home')
    await page.getByRole('button', { name: 'Send the link to your Mac' }).click()
    await expect(page.getByRole('status')).toHaveText('Link copied')
    expect(await page.evaluate(() => (window as never as { copied: string }).copied)).toBe(page.url().split('#')[0])
    // Still there, but small.
    await expect(page.locator('#download [data-download]')).toBeVisible()
    await expect(page.locator('#download [data-download]')).not.toHaveClass(/button/)
  })

  test('without a way to copy, the address can be selected', async ({ page }) => {
    await page.addInitScript(() => {
      Object.defineProperty(navigator, 'platform', { value: 'Linux armv81' })
      Object.defineProperty(navigator, 'share', { value: undefined })
      Object.defineProperty(navigator, 'clipboard', { value: undefined })
    })
    await page.goto('./')
    await goTo(page, 'home')
    await page.locator('[data-send]').click()
    await expect(page.getByRole('status')).toHaveText(page.url())
  })
})

test.describe('with a Korean browser', () => {
  test.use({ locale: 'ko-KR' })

  test('the first visit goes to Korean, and a choice is remembered', async ({ page }) => {
    await page.goto('./')
    await page.waitForURL('**/ko/')
    await page.locator('header [data-lang]').click()
    await page.waitForURL((u) => !u.pathname.endsWith('/ko/'))
    await expect(page.locator('html')).toHaveAttribute('lang', 'en')
    await page.goto('./')
    await page.waitForSelector('html.live')
    await expect(page.locator('html')).toHaveAttribute('lang', 'en')
  })

  test('blocked storage does no harm', async ({ page }) => {
    const errors: string[] = []
    page.on('pageerror', (e) => errors.push(e.message))
    await page.addInitScript(() =>
      Object.defineProperty(window, 'localStorage', { get: () => { throw new DOMException('no', 'SecurityError') } }),
    )
    await page.goto('./')
    await page.waitForURL('**/ko/')
    await page.locator('header [data-lang]').click()
    expect(errors).toEqual([])
  })
})

test('the download is in sight in every scene', async ({ page }) => {
  await page.goto('./')
  for (const id of ['desk', 'fall', 'meet', 'study', 'grow', 'promise', 'home']) {
    await goTo(page, id)
    await expect(page.locator('header .button')).toBeInViewport({ ratio: 1 })
  }
})

test('the menu leads to every scene and marks the one shown', async ({ page }) => {
  await page.goto('./')
  await page.waitForSelector('html.live[data-scene]')
  for (const id of ['grow', 'home', 'fall', 'desk', 'promise', 'meet', 'study']) {
    await page.locator(`nav a[href="#${id}"]`).click()
    await expect(page.locator('nav [aria-current]')).toHaveAttribute('href', `#${id}`)
    expect((await state(page)).scene).toBe(id)
  }
})

test('changing the language keeps the scene', async ({ page }) => {
  await page.goto('./')
  await goTo(page, 'grow')
  await page.locator('header [data-lang]').click()
  await page.waitForURL('**/ko/#grow')
  await expect.poll(async () => (await state(page)).scene).toBe('grow')
})

test('Back after the menu leaves the page', async ({ page }) => {
  await page.goto('./ko/')
  await page.goto('./')
  await page.waitForSelector('html.live[data-scene]')
  for (const id of ['meet', 'promise']) {
    await page.locator(`nav a[href="#${id}"]`).click()
    await expect.poll(async () => (await state(page)).scene).toBe(id)
  }
  await page.goBack()
  await expect(page.locator('html')).toHaveAttribute('lang', 'ko')
})

for (const hash of ['utm_source=x', '/a', '%EC%B1%85', '%']) {
  test(`a strange #${hash} does no harm`, async ({ page }) => {
    await page.goto(`./#${hash}`)
    await page.waitForSelector('html.live[data-scene="desk"]')
  })
}

for (const path of ['./', './ko/']) {
  test(`the header fits a small phone with wide letters: ${path}`, async ({ page }) => {
    await page.setViewportSize({ width: 320, height: 568 })
    await page.goto(path)
    await page.waitForSelector('html.live[data-scene]')
    // Other systems' letters are wider than the Mac's.
    await page.addStyleTag({ content: 'header a { letter-spacing: .12em }' })
    const b = (await page.locator('header .button').boundingBox())!
    expect(b.x + b.width).toBeLessThanOrEqual(320)
    expect(b.height).toBeLessThanOrEqual(64)
  })
}
