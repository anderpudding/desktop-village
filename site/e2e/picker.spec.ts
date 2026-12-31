import { expect, test, type Page } from '@playwright/test'
import { goTo, state } from './helpers'

const open = async (page: Page) => {
  await page.goto('./')
  await page.waitForSelector('html.live[data-scene="desk"]')
}
const middle = async (page: Page, selector: string) => {
  const b = (await page.locator(selector).boundingBox())!
  return [b.x + b.width / 2, b.y + b.height / 2] as const
}

for (const kind of ['art', 'history', 'music', 'tech', 'trade', 'mystic']) {
  test(`throwing away ${kind} leads to its own building`, async ({ page }) => {
    await open(page)
    await page.locator(`[data-file="${kind}"]`).click()
    await expect.poll(async () => (await state(page)).scene).toBe('fall')
    expect((await state(page)).kind).toBe(kind)
    await goTo(page, 'study')
    await expect(page.locator('.study-line:visible')).toHaveCount(1)
    await expect(page.locator(`.study-line[data-kind="${kind}"]`)).toBeVisible()
  })
}

test('dragging a file to the trash works, dropping it elsewhere does not', async ({ page }) => {
  await open(page)
  const [x, y] = await middle(page, '[data-file="tech"]')
  await page.mouse.move(x, y)
  await page.mouse.down()
  await page.mouse.move(x + 20, y - 60, { steps: 4 })
  await page.mouse.up()
  await page.waitForTimeout(500)
  expect(await state(page)).toMatchObject({ scene: 'desk', kind: 'art' })
  const [x2, y2] = await middle(page, '[data-file="tech"]')
  expect(Math.hypot(x2 - x, y2 - y)).toBeLessThan(1)

  await page.mouse.move(x, y)
  await page.mouse.down()
  await page.mouse.move(...(await middle(page, '#trash')), { steps: 6 })
  await page.mouse.up()
  await expect.poll(async () => (await state(page)).scene).toBe('fall')
  expect((await state(page)).kind).toBe('tech')
})

test('a keyboard is enough', async ({ page, browserName }) => {
  await open(page)
  // Safari's Tab passes over buttons unless its user asks otherwise.
  if (browserName === 'webkit') await page.locator('[data-file="music"]').focus()
  else
  for (let i = 0; i < 24; i++) {
    await page.keyboard.press('Tab')
    if (await page.locator('[data-file="music"]').evaluate((b) => b === document.activeElement)) break
  }
  await page.keyboard.press('Enter')
  await expect.poll(async () => (await state(page)).scene).toBe('fall')
  expect((await state(page)).kind).toBe('music')
})

test('scrolling without choosing follows the picture', async ({ page }) => {
  await open(page)
  await goTo(page, 'meet')
  expect((await state(page)).kind).toBe('art')
  // Out of sight means out of reach.
  await expect(page.locator('#desktop')).toHaveAttribute('inert', '')
})

test('a real file dropped on the page does nothing', async ({ page }) => {
  await open(page)
  const prevented = await page.evaluate(() =>
    ['dragover', 'drop'].map((type) => {
      const dataTransfer = new DataTransfer()
      dataTransfer.items.add(new File(['x'], 'secret.txt'))
      const e = new DragEvent(type, { bubbles: true, cancelable: true, dataTransfer })
      document.body.dispatchEvent(e)
      return e.defaultPrevented
    }),
  )
  expect(prevented).toEqual([true, true])
  expect(await state(page)).toMatchObject({ scene: 'desk', kind: 'art' })
})

test('again: back to the desk for another file', async ({ page }) => {
  await open(page)
  await goTo(page, 'home')
  await page.evaluate(() => scrollTo({ top: document.documentElement.scrollHeight, behavior: 'instant' }))
  await page.locator('[data-again]').click()
  await expect.poll(async () => (await state(page)).scene).toBe('desk')
  await expect(page.locator('[data-file="art"]')).toBeFocused()
  await page.locator('[data-file="trade"]').click()
  await expect.poll(async () => (await state(page)).kind).toBe('trade')
})

test('a wheel stops the automatic scroll', async ({ page, isMobile, browserName }) => {
  test.skip(isMobile && browserName === 'webkit', 'no wheel there')
  await open(page)
  await page.locator('[data-file="art"]').click()
  await page.waitForTimeout(300)
  await page.mouse.wheel(0, -10)
  await page.waitForTimeout(200)
  const at = await page.evaluate(() => scrollY)
  await page.waitForTimeout(600)
  expect(Math.abs((await page.evaluate(() => scrollY)) - at)).toBeLessThan(5)
})

test('a reload keeps the chosen file', async ({ page }) => {
  await open(page)
  await page.locator('[data-file="mystic"]').click()
  await expect.poll(async () => (await state(page)).scene).toBe('fall')
  await page.reload()
  await page.waitForSelector('html.live[data-scene]')
  expect((await state(page)).kind).toBe('mystic')
})

for (const [width, height] of [[1280, 720], [1512, 860], [390, 844], [844, 390], [320, 568]] as const) {
  test(`every file can be reached at ${width}x${height}`, async ({ page }) => {
    await page.setViewportSize({ width, height })
    await open(page)
    const button = (await page.locator('header .button').boundingBox())!
    expect(button.x + button.width, 'the header fits').toBeLessThanOrEqual(width)
    const words = (await page.locator('#desk .words').boundingBox())!
    for (const f of [...(await page.locator('[data-file]').all()), page.locator('#trash')]) {
      const b = (await f.boundingBox())!
      expect(b.width).toBeGreaterThanOrEqual(44)
      expect(b.height).toBeGreaterThanOrEqual(44)
      expect(b.x).toBeGreaterThanOrEqual(0)
      expect(b.x + b.width).toBeLessThanOrEqual(width)
      expect(b.y + b.height).toBeLessThanOrEqual(height)
      const apart = b.y >= words.y + words.height || b.x >= words.x + words.width
      expect(apart, 'not under the words').toBe(true)
    }
  })
}

test('a file dropped in the trash stays there', async ({ page }) => {
  await open(page)
  const [tx, ty] = await middle(page, '#trash')
  const file = page.locator('[data-file="history"]')
  await page.mouse.move(...(await middle(page, '[data-file="history"]')))
  await page.mouse.down()
  await page.mouse.move(tx, ty, { steps: 6 })
  await page.mouse.up()
  // Until it has faded, wherever the page scrolls by itself.
  const furthest = await file.evaluate(async (b, [x, y]) => {
    let far = 0
    while (getComputedStyle(b).visibility !== 'hidden') {
      const r = b.getBoundingClientRect()
      far = Math.max(far, Math.hypot(r.x + r.width / 2 - x!, r.y + r.height / 2 - y!))
      await new Promise(requestAnimationFrame)
    }
    return far
  }, [tx, ty])
  expect(furthest).toBeLessThan(40)
})
