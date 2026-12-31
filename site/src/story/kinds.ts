import type { FileKind, SceneId } from '../copy.ts'

/** Colours as in PixelCanvas.swift. */
export const KINDS: readonly { id: FileKind; color: string }[] = [
  { id: 'art', color: '#e0679a' },
  { id: 'history', color: '#6d86b8' },
  { id: 'music', color: '#d9473f' },
  { id: 'tech', color: '#36b59e' },
  { id: 'trade', color: '#d6a93a' },
  { id: 'mystic', color: '#9a6be0' },
]

/** The file being followed. Once it has left the desk it stays the same one. */
export class Choice {
  kind: FileKind = 'art'

  choose(kind: FileKind, scene: SceneId): boolean {
    if (scene !== 'desk') return false
    this.kind = kind
    return true
  }
}
