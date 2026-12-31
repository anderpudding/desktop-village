import type { Item } from '../story/pose'

/** `rise` 0: still under the ground, 1: all of it stands. */
export interface Standing { key: string; frame: string; x: number; rear: boolean; rise: number }

/** What stands on the street at a level from 1 to `levels.length`, or in between while it grows. */
export function standingAt(levels: Item[][], level: number): Standing[] {
  const below = Math.floor(level)
  const t = level - below
  const now = levels[below - 1]!
  if (t === 0) return now.map((i) => ({ ...i, rise: 1 }))
  const before = new Map(now.map((i) => [i.key, i]))
  return levels[below]!.map((next) => {
    const old = before.get(next.key)
    if (!old) return { ...next, rise: t }
    return { ...(t < 0.5 ? old : next), x: old.x + (next.x - old.x) * t, rise: 1 }
  })
}

/** Whose windows are lit when `windows` of them are: the hall's first, then its neighbours'. */
export function litWindows(standing: Standing[], windows: number): Set<string> {
  const hall = standing.find((i) => i.key === 'hall')!.x
  const order = [...standing].sort((a, b) => Math.abs(a.x - hall) - Math.abs(b.x - hall))
  return new Set(order.filter((_, n) => windows > n / order.length).map((i) => i.key))
}
