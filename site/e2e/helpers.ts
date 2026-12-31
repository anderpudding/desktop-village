import { expect, type Page } from '@playwright/test'

export const state = (page: Page) =>
  page.evaluate(() => {
    const { scene, t, kind } = document.documentElement.dataset
    return { scene, t: Number(t), kind }
  })

/** Scrolls to the middle of a scene and waits until it is drawn. */
export async function goTo(page: Page, id: string) {
  await page.waitForSelector('html.live[data-scene]')
  await page.evaluate((i) => {
    const s = document.getElementById(i)!
    window.scrollTo({ top: s.offsetTop + s.offsetHeight / 2, behavior: 'instant' })
  }, id)
  await expect.poll(async () => (await state(page)).scene).toBe(id)
}
