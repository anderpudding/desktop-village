import type { SceneId } from '../copy'

/** Marks the scene that shows in the menu. */
export function mountNav(nav: HTMLElement): (scene: SceneId) => void {
  const links = [...nav.querySelectorAll('a')]
  return (scene) => {
    for (const a of links) {
      if (a.hash === `#${scene}`) a.setAttribute('aria-current', 'true')
      else a.removeAttribute('aria-current')
    }
  }
}
