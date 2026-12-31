// Takes public/stills and public/og from the built site. Run `npm run build` first, then `npm run stills`,
// and again whenever the scenes look different.
import { mkdir } from 'node:fs/promises'
import { chromium } from '@playwright/test'
import { preview } from 'vite'

const out = new URL('../public/', import.meta.url).pathname
await mkdir(`${out}stills`, { recursive: true })
await mkdir(`${out}og`, { recursive: true })

const server = await preview({ preview: { port: 4174, strictPort: true } })
const browser = await chromium.launch()

async function open(path, width, height) {
  const page = await browser.newPage({ viewport: { width, height }, locale: 'en-US' })
  await page.clock.setFixedTime(new Date(2027, 5, 1, 12))
  await page.goto(`http://localhost:4174/${path}`)
  await page.waitForSelector('html.live[data-scene]')
  await page.addStyleTag({ content: 'header, nav, .words, #desktop span { visibility: hidden !important }' })
  await page.evaluate(() => document.fonts.ready)
  await page.waitForLoadState('networkidle')
  return page
}

/** Scenes begin 0.3 screens before their section, as in live.ts. */
async function show(page, id, t) {
  await page.evaluate(([id, t]) => {
    const all = [...document.querySelectorAll('section')]
    const i = all.findIndex((s) => s.id === id)
    const top = (k) => (k === 0 ? 0 : all[k] ? all[k].offsetTop - innerHeight * 0.3 : document.documentElement.scrollHeight - innerHeight)
    scrollTo({ top: top(i) + (top(i + 1) - top(i)) * t, behavior: 'instant' })
  }, [id, t])
  await page.waitForTimeout(300)
}

const page = await open('', 960, 540)
for (const [id, t] of [['desk', 0], ['fall', 0.55], ['meet', 0.55], ['grow', 0.95], ['promise', 0.7]]) {
  await show(page, id, t)
  await page.screenshot({ path: `${out}stills/${id}.png` })
}
for (const kind of ['art', 'history', 'music', 'tech', 'trade', 'mystic']) {
  await show(page, 'desk', 0)
  await page.locator(`[data-file="${kind}"]`).evaluate((b) => {
    b.click()
    // Stops the page from scrolling on by itself.
    dispatchEvent(new WheelEvent('wheel'))
  })
  await show(page, 'study', 0.88)
  await page.screenshot({ path: `${out}stills/study-${kind}.png` })
}
// A tall window has the last Mac in the middle.
const tall = await open('', 960, 1000)
await show(tall, 'home', 1)
await tall.screenshot({ path: `${out}stills/home.png`, clip: { x: 0, y: 460, width: 960, height: 540 } })

for (const lang of ['en', 'ko']) {
  const og = await open(lang === 'ko' ? 'ko/' : '', 1200, 630)
  await show(og, 'grow', 0.98)
  await og.evaluate(() => {
    const card = document.createElement('div')
    card.style.cssText = `position:fixed;left:50%;top:90px;translate:-50% 0;z-index:9;padding:34px 56px;text-align:center;white-space:nowrap;
      background:var(--paper);box-shadow:0 0 0 6px #d9b98c,0 0 0 12px var(--roof);font:400 72px/1.2 var(--pixel);color:var(--ink)`
    card.textContent = 'Tucktown'
    const line = document.createElement('div')
    line.style.fontSize = '38px'
    line.textContent = document.querySelector('#fall h2').textContent
    card.append(line)
    document.body.append(card)
  })
  await og.screenshot({ path: `${out}og/${lang}.png` })
}
await browser.close()
await server.close()
