import type { SceneId } from './copy'

/** The scene that shows in the page of stills. */
export function seen(): SceneId {
  const sections = [...document.querySelectorAll('section')]
  const passed = sections.filter((s) => s.getBoundingClientRect().top <= innerHeight / 3)
  return (passed.at(-1) ?? sections[0]!).id as SceneId
}

/** Leaves the page as it is without 3D, a picture to each scene, with the visitor where they were. */
export function showStills(reason: 'reduced-motion' | 'no-webgl' | 'context-lost' | 'load-failed', at: SceneId): void {
  document.documentElement.classList.remove('live')
  document.documentElement.dataset.still = reason
  if (at !== seen()) document.getElementById(at)!.scrollIntoView({ behavior: 'instant' })
}
