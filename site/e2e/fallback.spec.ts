import { expect, test, type Page } from '@playwright/test'
import { goTo, state } from './helpers'

const SCENES = ['desk', 'fall', 'meet', 'study', 'grow', 'promise', 'home']

async function told(page: Page) {
  await expect(page.locator('canvas')).toHaveCount(0)
  await expect(page.locator('html')).not.toHaveClass(/live/)
  for (const id of SCENES) {
    const section = page.locator(`#${id}`)
    await section.scrollIntoViewIfNeeded()
    await expect(section.locator('h1, h2')).toBeVisible()
    const still = section.locator('img:visible')
    await expect(still).toHaveCount(1)
    await still.scrollIntoViewIfNeeded()
    await expect.poll(() => still.evaluate((i: HTMLImageElement) => i.naturalWidth), id).toBeGreaterThan(0)
  }
  await expect(page.locator('#download [data-download]')).toBeVisible()
  await expect(page.locator('header .button')).toBeInViewport()
}

test.describe('without scripts', () => {
  test.use({ javaScriptEnabled: false })
  test('the story is told', async ({ page }) => {
    for (const path of ['./', './ko/']) {
      await page.goto(path)
      // Nothing that would need a script is offered.
      await expect(page.locator('#desktop, [data-send], [data-again]').filter({ visible: true })).toHaveCount(0)
      for (const id of SCENES) await expect(page.locator(`#${id} img:visible`)).toHaveCount(1)
      await expect(page.locator('h1')).toBeVisible()
      await expect(page.locator('#download [data-download]')).toBeVisible()
    }
  })
})

test.describe('with reduced motion', () => {
  test.use({ contextOptions: { reducedMotion: 'reduce' } })

  test('the story is told in stills', async ({ page }) => {
    await page.goto('./')
    await expect(page.locator('html')).toHaveAttribute('data-still', 'reduced-motion')
    await told(page)
  })

  test('a file can be picked, and the page jumps', async ({ page }) => {
    await page.goto('./')
    await page.locator('[data-file="music"]').click()
    // At once, not little by little.
    const y = await page.evaluate(() => scrollY)
    expect(y).toBeGreaterThan(100)
    await page.waitForTimeout(300)
    expect(await page.evaluate(() => scrollY)).toBe(y)
    await expect(page.locator('#study img:visible')).toHaveAttribute('src', /study-music/)
    await expect(page.locator('.study-line:visible')).toHaveAttribute('data-kind', 'music')
    // Nothing is locked here: the files stay in sight of the reader who scrolls back.
    await page.locator('[data-file="tech"]').click()
    await expect(page.locator('#study img:visible')).toHaveAttribute('src', /study-tech/)
  })

  test('nothing fetches the 3D art', async ({ page }) => {
    const art: string[] = []
    page.on('request', (r) => r.url().includes('/art/') && art.push(r.url()))
    await page.goto('./')
    await page.waitForLoadState('networkidle')
    expect(art).toEqual([])
  })
})

test('asking for less motion during the visit is followed', async ({ page }) => {
  await page.goto('./')
  await goTo(page, 'grow')
  await page.emulateMedia({ reducedMotion: 'reduce' })
  await expect(page.locator('html')).toHaveAttribute('data-still', 'reduced-motion')
  // The reader stays where they were.
  await expect(page.locator('#grow h2')).toBeInViewport()
  await told(page)
})

test('without WebGL', async ({ page }) => {
  await page.addInitScript(() => {
    HTMLCanvasElement.prototype.getContext = () => null
  })
  await page.goto('./')
  await expect(page.locator('html')).toHaveAttribute('data-still', 'no-webgl')
  await told(page)
})

test('when the context is lost', async ({ page }) => {
  await page.goto('./')
  await goTo(page, 'fall')
  await page.evaluate(() => document.querySelector('canvas')!.getContext('webgl2')!.getExtension('WEBGL_lose_context')!.loseContext())
  await expect(page.locator('html')).toHaveAttribute('data-still', 'context-lost')
  await told(page)
})

test('when the art fails to load', async ({ page }) => {
  await page.route('**/atlas.json', (r) => r.fulfill({ status: 404 }))
  await page.goto('./')
  await expect(page.locator('html')).toHaveAttribute('data-still', 'load-failed')
  await told(page)
})

test('when a sky fails to load halfway', async ({ page }) => {
  await page.route('**/dawn-base.png', (r) => r.fulfill({ status: 404 }))
  await page.goto('./')
  await expect(page.locator('html')).toHaveAttribute('data-still', 'load-failed')
  await told(page)
})

test('without WebGL a file can still be picked by its name', async ({ page }) => {
  await page.addInitScript(() => {
    HTMLCanvasElement.prototype.getContext = () => null
  })
  await page.goto('./')
  await page.getByRole('button', { name: 'Archive' }).click()
  await expect(page.locator('#study img:visible')).toHaveAttribute('src', /study-trade/)
  await page.locator('[data-again]').click()
  await expect(page.locator('h1')).toBeInViewport()
})

test('asking for motion again brings the story back whole', async ({ page }) => {
  await page.goto('./')
  await page.waitForSelector('html.live[data-scene]')
  await page.emulateMedia({ reducedMotion: 'reduce' })
  await expect(page.locator('html')).toHaveAttribute('data-still', 'reduced-motion')
  await page.emulateMedia({ reducedMotion: 'no-preference' })
  await page.waitForSelector('html.live')
  await expect(page.locator('html')).not.toHaveAttribute('data-still')
  await expect(page.locator('#desk .words')).toHaveCSS('opacity', '1')
  await expect(page.locator('#trash')).toBeVisible()
})

test('motion off and on stays where the visitor is, not where a reload once was', async ({ page }) => {
  await page.goto('./')
  await goTo(page, 'meet')
  await page.reload()
  await goTo(page, 'promise')
  await page.emulateMedia({ reducedMotion: 'reduce' })
  await expect(page.locator('html')).toHaveAttribute('data-still', 'reduced-motion')
  await page.emulateMedia({ reducedMotion: 'no-preference' })
  await page.waitForSelector('html.live')
  await expect.poll(async () => (await state(page)).scene).toBe('promise')
})

test('nothing disappears while a sky is on its way', async ({ page }) => {
  let release = () => {}
  const held = new Promise<void>((r) => (release = r))
  await page.route('**/dawn-base.png', async (r) => {
    await held
    await r.continue()
  })
  const asked = page.waitForRequest('**/dawn-base.png')
  await page.goto('./', { waitUntil: 'commit' })
  await asked
  await page.waitForTimeout(500)
  await expect(page.locator('h1')).toBeVisible()
  await expect(page.locator('#desk .words')).toHaveCSS('opacity', '1')
  await expect(page.locator('#desk img')).toBeVisible()
  release()
  await page.waitForSelector('html.live[data-scene]')
})

test('a sky that never comes ends in stills', async ({ page }) => {
  await page.clock.install()
  await page.route('**/dawn-base.png', () => {})
  const asked = page.waitForRequest('**/dawn-base.png')
  await page.goto('./', { waitUntil: 'commit' })
  await asked
  await page.clock.fastForward(30_000)
  await expect(page.locator('html')).toHaveAttribute('data-still', 'load-failed')
  await told(page)
})
