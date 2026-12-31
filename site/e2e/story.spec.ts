import { expect, test, type Page } from '@playwright/test'

const state = (page: Page) =>
  page.evaluate(() => ({ scene: document.documentElement.dataset.scene, t: Number(document.documentElement.dataset.t) }))

/** Scrolls to the middle of a scene and waits until it is drawn. */
async function goTo(page: Page, id: string) {
  await page.waitForSelector('html.live')
  await page.evaluate((i) => {
    const s = document.getElementById(i)!
    window.scrollTo({ top: s.offsetTop + s.offsetHeight / 2, behavior: 'instant' })
  }, id)
  await expect.poll(async () => (await state(page)).scene).toBe(id)
}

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
