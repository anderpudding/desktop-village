import type { SceneId } from '../copy'

/** In the order of the page; `length` is in screens. */
export const SCENES: readonly { id: SceneId; length: number }[] = [
  { id: 'desk', length: 1.5 },
  { id: 'fall', length: 1.35 },
  { id: 'meet', length: 1.35 },
  { id: 'study', length: 2 },
  { id: 'grow', length: 3 },
  { id: 'promise', length: 2.5 },
  { id: 'home', length: 1.5 },
]

const clamp = (v: number) => Math.min(1, Math.max(0, v))

/** `tops`: where each scene's section starts; `end`: the furthest the page can scroll. */
export function locate(scrollY: number, tops: number[], end: number): { scene: SceneId; t: number } {
  let i = SCENES.length - 1
  while (i > 0 && scrollY < tops[i]!) i--
  const top = tops[i]!
  const span = (tops[i + 1] ?? end) - top
  return { scene: SCENES[i]!.id, t: span > 0 ? clamp((scrollY - top) / span) : 1 }
}

export function scrollFor(scene: SceneId, t: number, tops: number[], end: number): number {
  const i = SCENES.findIndex((s) => s.id === scene)
  const top = tops[i]!
  return top + ((tops[i + 1] ?? end) - top) * t
}
