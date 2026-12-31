import type { FileKind, SceneId } from '../copy'
import type { SkyPhase } from './sky'
import { desk } from './scenes/desk'
import { fall } from './scenes/fall'
import { grow } from './scenes/grow'
import { home } from './scenes/home'
import { meet } from './scenes/meet'
import { promise } from './scenes/promise'
import { study } from './scenes/study'

export interface Item { key: string; frame: string; x: number; rear: boolean }
export interface Town {
  width: number
  height: number
  groundY: number
  villages: Record<FileKind, Item[][]>
  groves: { frame: string; x: number; far: boolean }[]
  /** By picture: just above each chimney's mouth, from the picture's lower left corner. */
  chimneys: Record<string, { x: number; y: number }[] | undefined>
}

/** Everything the picture depends on. Town units are the app's logical pixels, with the ground at 0. */
export interface StoryPose {
  /** 0: the whole desk, 1: the Mac's screen fills the view. */
  deskZoom: number
  /** The desk is the one at the end of the story. */
  ending: boolean
  /** `x`: the middle of the view; `y`: its bottom edge; `zoom` 1 is as in the app. */
  camera: { x: number; y: number; zoom: number }
  sky: { from: SkyPhase; to: SkyPhase; mix: number }
  /** 1...8, in between while growing. */
  level: number
  file: { x: number; y: number; turn: number; visible: boolean }
  resident: { x: number; steps: number; carrying: boolean; visible: boolean }
  relic: number
  windows: number
  smoke: number
}

export interface StoryContext { kind: FileKind; hour: number; viewWidth: number; town: Town }
export type Scene = (t: number, c: StoryContext) => StoryPose

/** Places where one scene hands over to the next. */
export function anchors(c: StoryContext) {
  const door = c.town.villages[c.kind][0]!.find((i) => i.key === `building:${c.kind}`)!.x + 9
  return {
    ground: -c.town.groundY,
    middle: c.town.width / 2,
    /** The bottom of the view when it is high above the roofs. */
    sky: 600,
    /** Above the bottom of the view, where a falling file is kept. */
    held: 32,
    door,
    landing: door - 90,
    /** Where the walk ends and the study begins. */
    corner: door - 24,
  }
}

export const clamp = (v: number) => Math.min(1, Math.max(0, v))
/** How far `t` is through the part of a scene from `a` to `b`. */
export const part = (t: number, a: number, b: number) => clamp((t - a) / (b - a))
export const ease = (t: number) => t * t * (3 - 2 * t)
export const between = (a: number, b: number, t: number) => a + (b - a) * t

/** Steps are walked by scrolling. The second of the four is a standing one, and falls where the file is picked up. */
export const stepsAt = (x: number, landing: number) => (x - landing) / 3 + 1

/** Nothing moving, at the start of the village. Scenes change what they are about. */
export function still(c: StoryContext): StoryPose {
  const a = anchors(c)
  return {
    deskZoom: 1,
    ending: false,
    camera: { x: a.middle, y: a.ground, zoom: 1 },
    sky: { from: 'day', to: 'day', mix: 0 },
    level: 1,
    file: { x: a.landing, y: 0, turn: 0, visible: false },
    resident: { x: a.landing, steps: 0, carrying: false, visible: false },
    relic: 0,
    windows: 0,
    smoke: 0,
  }
}

const scenes: Record<SceneId, Scene> = { desk, fall, meet, study, grow, promise, home }

export const poseAt = (scene: SceneId, t: number, c: StoryContext): StoryPose => scenes[scene](clamp(t), c)
