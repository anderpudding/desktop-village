import { NearestFilter, NoColorSpace, RepeatWrapping, Texture, TextureLoader } from 'three'
import type { Town } from '../story/pose'
import type { SkyPhase } from '../story/sky'

export interface Frame { x: number; y: number; w: number; h: number }
export interface SkyTextures { base: Texture; clouds: [Texture, Texture, Texture]; horizon: Texture }

const names = ['base', 'cloud0', 'cloud1', 'cloud2', 'horizon'] as const
export const skyFiles = (phase: SkyPhase) => names.map((n) => `sky/${phase}-${n}.png`)

export class Art {
  /** Skies that have arrived. */
  readonly skies = new Map<SkyPhase, SkyTextures>()
  private readonly asked = new Map<SkyPhase, Promise<void>>()

  constructor(
    private readonly base: string,
    readonly atlas: Texture,
    readonly frames: Record<string, Frame>,
    readonly town: Town,
  ) {}

  /** Asks once; a failed download may be asked for again. */
  sky(phase: SkyPhase): Promise<void> {
    let wait = this.asked.get(phase)
    if (!wait) {
      wait = Promise.all(skyFiles(phase).map((f) => texture(this.base + f))).then(
        (all) => {
          const [base, a, b, c, horizon] = all as [Texture, Texture, Texture, Texture, Texture]
          this.skies.set(phase, { base, clouds: [a, b, c], horizon })
        },
        (e) => {
          this.asked.delete(phase)
          throw e
        },
      )
      this.asked.set(phase, wait)
    }
    return wait
  }
}

/** Colours go through untouched, so they blend the way the app's do. */
async function texture(url: string): Promise<Texture> {
  const t = await new TextureLoader().loadAsync(url)
  t.colorSpace = NoColorSpace
  t.magFilter = t.minFilter = NearestFilter
  t.generateMipmaps = false
  t.wrapS = RepeatWrapping
  return t
}

async function json<T>(url: string): Promise<T> {
  const r = await fetch(url)
  if (!r.ok) throw new Error(`${url}: ${r.status}`)
  return r.json() as Promise<T>
}

/** `base` ends with a slash. */
export async function loadArt(base: string): Promise<Art> {
  const [atlas, frames, town] = await Promise.all([
    texture(`${base}atlas.png`),
    json<Record<string, Frame>>(`${base}atlas.json`),
    json<Town>(`${base}town.json`),
  ])
  return new Art(base, atlas, frames, town)
}
