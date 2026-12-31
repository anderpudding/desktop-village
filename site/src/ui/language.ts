import type { Lang } from '../copy.ts'

export const LANGUAGE = 'language'

/** Runs in the page's head as well, so it uses nothing from outside. */
export function redirectFor(path: Lang, saved: string | null, languages: readonly string[]): Lang | null {
  if (path !== 'en') return null
  const wanted = saved || (languages[0] || '').toLowerCase().split('-')[0]
  return wanted === 'ko' ? 'ko' : null
}

export function mountLanguage(link: HTMLAnchorElement, scene: () => string) {
  link.addEventListener('click', () => {
    link.hash = scene() === 'desk' ? '' : scene()
    try {
      localStorage.setItem(LANGUAGE, link.dataset.lang!)
    } catch {} // Then it is asked for by its own address only.
  })
}
