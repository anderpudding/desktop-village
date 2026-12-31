import { expect, test, type Page } from '@playwright/test'
import { goTo, state } from './helpers'

/** How many colours the picture has: an empty canvas has one. */
async function colours(page: Page) {
  const png = await page.locator('canvas').screenshot()
  return page.evaluate(async (b64) => {
    const image = await createImageBitmap(await (await fetch(`data:image/png;base64,${b64}`)).blob())
    const c = new OffscreenCanvas(image.width, image.height).getContext('2d')!
    c.drawImage(image, 0, 0)
    return new Set(new Uint32Array(c.getImageData(0, 0, image.width, image.height).data.buffer)).size
  }, png.toString('base64'))
}

test('reload mid-story keeps the scene', async ({ page }) => {
  await page.goto('./')
  await goTo(page, 'meet')
  const before = await state(page)
  await page.reload()
  await page.waitForSelector('html.live')
  await expect.poll(async () => (await state(page)).scene).toBe('meet')
  expect(Math.abs((await state(page)).t - before.t)).toBeLessThan(0.05)
  expect(await colours(page)).toBeGreaterThan(50)
})

test('rotating keeps the scene', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 844 })
  await page.goto('./')
  await goTo(page, 'meet')
  const before = await state(page)
  await page.setViewportSize({ width: 844, height: 390 })
  await page.waitForTimeout(300)
  const after = await state(page)
  expect(after.scene).toBe('meet')
  expect(Math.abs(after.t - before.t)).toBeLessThan(0.05)
})

test('scrolling back rewinds', async ({ page }) => {
  await page.goto('./')
  await goTo(page, 'meet')
  await page.evaluate(() => window.scrollTo({ top: 0, behavior: 'instant' }))
  await expect.poll(async () => (await state(page)).scene).toBe('desk')
})

test('nothing is fetched from other hosts, and nothing fails', async ({ page, baseURL }) => {
  const elsewhere: string[] = []
  const errors: string[] = []
  page.on('request', (r) => { if (!/^(data|blob):/.test(r.url()) && new URL(r.url()).host !== new URL(baseURL!).host) elsewhere.push(r.url()) })
  page.on('response', (r) => { if (r.status() >= 400) errors.push(r.url()) })
  page.on('pageerror', (e) => errors.push(e.message))
  await page.goto('./')
  for (const id of ['fall', 'meet', 'study', 'grow', 'promise', 'home']) await goTo(page, id)
  expect(elsewhere).toEqual([])
  expect(errors).toEqual([])
})

test('one scene speaks at a time', async ({ page }) => {
  await page.goto('./')
  for (const id of ['fall', 'meet', 'promise']) {
    await goTo(page, id)
    await expect(page.locator(`#${id} .words`)).toHaveCSS('opacity', '1')
    await expect(page.locator(`section:not(#${id}) .words`).first()).toHaveCSS('opacity', '0')
  }
})

test('the words stay put until their short scene is over', async ({ page }) => {
  await page.goto('./')
  for (const [id, next] of [['fall', 'meet'], ['meet', 'study']] as const) {
    await goTo(page, id)
    // Just before the next scene, which begins 0.3 screens ahead of its section.
    await page.evaluate((n) => scrollTo({ top: document.getElementById(n)!.offsetTop - innerHeight * 0.32, behavior: 'instant' }), next)
    await expect.poll(async () => (await state(page)).scene).toBe(id)
    expect((await page.locator(`#${id} .words`).boundingBox())!.y).toBeCloseTo(88, 0)
  }
})

test('going back returns to the same scene', async ({ page }) => {
  await page.goto('./')
  await goTo(page, 'meet')
  await page.goto('./ko/')
  await page.waitForSelector('html.live')
  expect((await state(page)).scene).not.toBe('meet')
  await page.goBack()
  await expect.poll(async () => (await state(page)).scene).toBe('meet')
})

for (const path of ['./', './ko/']) {
  test(`the whole story at ${path}`, async ({ page }) => {
    const errors: string[] = []
    page.on('console', (m) => m.type() === 'error' && errors.push(m.text()))
    page.on('pageerror', (e) => errors.push(e.message))
    await page.goto(path)
    for (const id of ['desk', 'fall', 'meet', 'study', 'grow', 'promise', 'home']) {
      await goTo(page, id)
      await expect(page.locator(`#${id} h1, #${id} h2`)).toBeVisible()
      await expect(page.locator(`#${id} .words`)).toHaveCSS('opacity', '1')
    }
    expect(errors).toEqual([])
  })

  for (const [width, height] of [[320, 568], [390, 844], [844, 390], [1280, 720]] as const) {
    test(`all words can be read at ${path} ${width}x${height}`, async ({ page }) => {
      await page.setViewportSize({ width, height })
      await page.goto(path)
      await page.waitForSelector('html.live[data-scene]')
      const unread = await page.evaluate(async () => {
        const missing = new Set([...document.querySelectorAll('.words h1, .words h2, .words h3, .words p, .words li, .words a, .words button')].filter((e) => getComputedStyle(e).display !== 'none' && e.getClientRects().length))
        const header = document.querySelector('header')!.getBoundingClientRect().bottom
        const end = document.documentElement.scrollHeight - innerHeight
        for (let y = 0; ; y = Math.min(end, y + innerHeight / 6)) {
          scrollTo({ top: y, behavior: 'instant' })
          await new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)))
          for (const e of missing) {
            const r = e.getBoundingClientRect()
            if (e.closest('section')!.classList.contains('now') && r.top >= header - 8 && r.bottom <= innerHeight) missing.delete(e)
          }
          if (y >= end) break
        }
        return [...missing].map((e) => e.textContent!.trim().slice(0, 40))
      })
      expect(unread).toEqual([])
    })
  }
}

test('long words rest at their end, not cut off', async ({ page }) => {
  await page.setViewportSize({ width: 320, height: 568 })
  await page.goto('./')
  await goTo(page, 'promise')
  const box = (await page.locator('#promise .words').boundingBox())!
  expect(box.height).toBeGreaterThan(568)
  expect(box.y + box.height).toBeLessThanOrEqual(568)
})

test('the story ends whole after an address bar has folded', async ({ page }) => {
  await page.setViewportSize({ width: 390, height: 734 })
  // On a phone 100lvh is the window without its bar; here it would follow the window.
  await page.addInitScript(() => addEventListener('DOMContentLoaded', () => {
    const s = document.createElement('style')
    s.textContent = '.live #stage { height: 844px !important } .live section { height: calc(var(--screens) * 844px) !important }'
    document.head.append(s)
  }))
  await page.goto('./')
  await goTo(page, 'grow')
  const before = (await state(page)).t
  await page.setViewportSize({ width: 390, height: 844 })
  await page.waitForTimeout(200)
  expect((await state(page)).scene).toBe('grow')
  expect(Math.abs((await state(page)).t - before)).toBeLessThan(0.15)
  await page.evaluate(() => scrollTo({ top: document.documentElement.scrollHeight, behavior: 'instant' }))
  await expect.poll(async () => (await state(page)).t).toBeGreaterThan(0.99)
  expect((await state(page)).scene).toBe('home')
})
