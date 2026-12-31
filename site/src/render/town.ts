import {
  BufferGeometry, Color, ColorManagement, Float32BufferAttribute, Group, Mesh, MeshBasicMaterial, OrthographicCamera,
  PerspectiveCamera, PlaneGeometry, Scene, type Texture, type WebGLRenderer,
} from 'three'
import type { FileKind } from '../copy'
import { ease, part, type StoryPose } from '../story/pose'
import type { SkyPhase } from '../story/sky'
import type { Art, Frame } from './art'
import { screenSize } from './desk'
import { litWindows, standingAt, type Standing } from './growth'
import { SMOKE, smokeFrame, smokeTexture } from './smoke'

// Before any colour is made: they are the app's own numbers, used as they are.
ColorManagement.enabled = false

const FOV = 30
/** The light of the hour on everything that stands on the ground. */
const LIGHT: Record<SkyPhase, Color> = {
  dawn: new Color(0xf6dcd6), day: new Color(0xffffff), sunset: new Color(0xf2c4a2), night: new Color(0x5b6aa0),
}
/** Bands as in SkyClouds.swift (far banks, clusters, cirrus): how far back, and the app's drift in pixels a second. */
const CLOUDS = [{ z: -180, drift: 0.12 }, { z: -60, drift: 0.32 }, { z: -120, drift: 0.2 }] as const
const SKY_ROWS = 349
/** Copies of the clouds on top of each other, for the fall. */
const STOREYS = 4

interface Layer { mesh: Mesh<PlaneGeometry, MeshBasicMaterial>; drift: number; shift: number }

/** The sky, the clouds and the street, seen through one camera. */
export class TownView {
  private readonly scene = new Scene()
  private readonly backdrop = new Scene()
  private readonly camera = new PerspectiveCamera(FOV, 1, 5, 6000)
  private readonly flat = new OrthographicCamera(0, 1, 1, 0, -1, 1)
  private readonly lit: MeshBasicMaterial
  private readonly glowing: MeshBasicMaterial
  private readonly geometries = new Map<string, BufferGeometry>()
  /** By the building's key, so it is the same one at every level. */
  private readonly houses = new Map<string, { group: Group; walls: Mesh; windows: Mesh; smoke: Mesh[] }>()
  private readonly fumes = new MeshBasicMaterial({ map: smokeTexture(), transparent: true, depthWrite: false })
  private readonly puffs: BufferGeometry[]
  private readonly skies = new Map<SkyPhase, { base: Layer; far: Layer[]; near: Layer[] }>()
  private readonly resident: Mesh
  private readonly file: Mesh
  private width = 1
  private height = 1
  private readonly relic = new Group()
  private readonly shade: MeshBasicMaterial

  constructor(private readonly art: Art) {
    this.lit = new MeshBasicMaterial({ map: art.atlas, alphaTest: 0.5 })
    this.glowing = new MeshBasicMaterial({ map: art.atlas, alphaTest: 0.5 })
    const ground = this.sprite('ground', this.lit)
    ground.position.set(0, -art.town.groundY, -0.2)
    this.scene.add(ground)
    for (const g of art.town.groves) {
      const tree = this.sprite(g.frame, this.lit)
      tree.position.set(g.x, 0, g.far ? -0.8 : -0.6)
      this.scene.add(tree)
    }
    this.resident = this.sprite('resident:0:idle', this.lit)
    this.file = this.sprite('file:art', this.lit)
    this.scene.add(this.resident, this.file, this.relic)
    this.puffs = Array.from({ length: SMOKE.frames }, (_, n) => {
      const g = new PlaneGeometry(SMOKE.width, SMOKE.height).translate(SMOKE.width / 2 - SMOKE.originX, SMOKE.height / 2, 0)
      showPart(g, n / SMOKE.frames, 0, (n + 1) / SMOKE.frames, 1)
      return g
    })
    // Only its outline: what a relic looks like is for the player to find out.
    this.shade = new MeshBasicMaterial({ map: art.atlas, alphaTest: 0.5, color: 0x3a3550 })
    const outline = this.sprite('relic:unknown', this.shade)
    outline.position.set(-3.5, 0, 0)
    this.relic.add(outline, new Mesh(question(), new MeshBasicMaterial({ color: 0xffeba8 })))
  }

  resize(width: number, height: number) {
    this.width = width
    this.height = height
    this.camera.aspect = width / height
    for (const s of this.skies.values()) for (const l of [s.base, ...s.far, ...s.near]) l.mesh.removeFromParent()
    this.skies.clear()
  }

  apply(p: StoryPose, kind: FileKind, seconds: number, plain = false) {
    this.lit.color.copy(LIGHT[p.sky.from]).lerp(LIGHT[p.sky.to], p.sky.mix)

    // Whole pixels at any whole zoom, so nothing shimmers while the view moves.
    const { zoom } = p.camera
    const left = Math.round(p.camera.x * zoom - this.width / 2) / zoom
    const bottom = Math.round(p.camera.y * zoom) / zoom
    this.camera.position.set(left + this.width / 2 / zoom, bottom + this.height / 2 / zoom, this.distance / zoom)
    this.camera.updateProjectionMatrix()

    const standing = standingAt(this.art.town.villages[kind], p.level)
    this.build(standing, litWindows(standing, p.windows), p.smoke, seconds)

    const lab = standing.find((i) => i.key === `building:${kind}`)!
    const { w, h } = this.art.frames[lab.frame]!
    this.relic.visible = p.relic > 0
    // Out of the roof, and up until it is clear of it.
    const lift = Math.round((h - 6 + 12 * p.relic) * zoom) / zoom
    this.relic.position.set(Math.round((lab.x + w / 2) * zoom) / zoom, lift, -0.1)

    const { resident, file } = p
    this.resident.visible = resident.visible
    const gait = ['A', 'Passing', 'B', 'Passing'][((Math.floor(resident.steps + 0.5) % 4) + 4) % 4]!
    const walking = gait === 'Passing' ? 'passing' : `walk${gait}`
    this.resident.geometry = this.geometry(`resident:0:${resident.carrying ? `carry${gait}` : walking}`)
    this.resident.position.set(Math.round(resident.x * zoom) / zoom - 3.5, 0, 0.3)

    this.file.visible = file.visible
    this.file.geometry = this.geometry(`file:${kind}`, true)
    this.file.position.set(Math.round(file.x * zoom) / zoom, Math.round(file.y * zoom) / zoom + 3.5, 0.4)
    this.file.rotation.z = file.turn

    this.applySky(p, seconds, plain)
  }

  /** `whole`: as much as the Mac's screen shows, rather than what fits the view. */
  render(renderer: WebGLRenderer, whole = false) {
    const s = screenSize(this.width, this.height)
    const side = whole ? (s.width - this.width) / 2 : 0
    const above = whole ? s.height - this.height : 0
    if (whole) this.camera.setViewOffset(this.width, this.height, -side, -above, s.width, s.height)
    else this.camera.clearViewOffset()
    this.flat.left = -side
    this.flat.right = this.width + side
    this.flat.top = this.height + above
    this.flat.updateProjectionMatrix()
    renderer.clear()
    renderer.render(this.backdrop, this.flat)
    renderer.clearDepth()
    renderer.render(this.scene, this.camera)
  }

  /** The light everything stands in. */
  get light() {
    return this.lit.color
  }

  dispose() {
    for (const g of this.geometries.values()) g.dispose()
    for (const s of this.skies.values()) {
      for (const l of [s.base, ...s.far, ...s.near]) {
        l.mesh.geometry.dispose()
        l.mesh.material.dispose()
      }
    }
    for (const g of this.puffs) g.dispose()
    this.fumes.map!.dispose()
    this.fumes.dispose()
    this.shade.dispose()
    this.lit.dispose()
    this.glowing.dispose()
  }

  /** Where the camera stands to see one town pixel as one pixel. */
  private get distance() {
    return this.height / 2 / Math.tan((FOV * Math.PI) / 360)
  }

  // Sprites

  /** Standing on 0, from its left edge; or around its middle. `rows`: only so many from the top. */
  private geometry(name: string, centred = false, rows?: number): BufferGeometry {
    const key = `${name}${centred ? '@' : ''}${rows ?? ''}`
    let g = this.geometries.get(key)
    if (!g) {
      const f: Frame | undefined = this.art.frames[name]
      if (!f) throw new Error(`no picture ${name}`)
      const image = this.art.atlas.image as { width: number; height: number }
      const h = rows ?? f.h
      const [x, y] = centred ? [-f.w / 2, -f.h / 2] : [0, 0]
      const [u0, u1] = [f.x / image.width, (f.x + f.w) / image.width]
      const [v0, v1] = [1 - (f.y + h) / image.height, 1 - f.y / image.height]
      g = new BufferGeometry()
      g.setAttribute('position', new Float32BufferAttribute([x, y, 0, x + f.w, y, 0, x + f.w, y + h, 0, x, y + h, 0], 3))
      g.setAttribute('uv', new Float32BufferAttribute([u0, v0, u1, v0, u1, v1, u0, v1], 2))
      g.setIndex([0, 1, 2, 0, 2, 3])
      this.geometries.set(key, g)
    }
    return g
  }

  private sprite(name: string, material: MeshBasicMaterial) {
    return new Mesh(this.geometry(name), material)
  }

  private build(standing: Standing[], lit: Set<string>, smoke: number, seconds: number) {
    this.fumes.color.copy(this.lit.color)
    this.fumes.opacity = smoke
    for (const h of this.houses.values()) h.group.visible = false
    for (const i of standing) {
      const { h } = this.art.frames[i.frame]!
      const rows = Math.round(h * i.rise)
      if (rows === 0) continue
      let house = this.houses.get(i.key)
      if (!house) {
        house = { group: new Group(), walls: this.sprite(i.frame, this.lit), windows: this.sprite(i.frame, this.glowing), smoke: [] }
        house.windows.position.z = 0.05
        house.group.add(house.walls, house.windows)
        this.scene.add(house.group)
        this.houses.set(i.key, house)
      }
      house.group.visible = true
      house.group.position.set(Math.round(i.x), 0, i.rear ? -0.4 : 0)
      house.walls.geometry = this.geometry(i.frame, false, rows)
      house.windows.visible = lit.has(i.key)
      house.windows.geometry = this.geometry(`${i.frame}#windows`, false, rows)

      const outlets = i.rise === 1 && smoke > 0 ? (this.art.town.chimneys[i.frame] ?? []) : []
      outlets.forEach((o, n) => {
        let puff = house.smoke[n]
        if (!puff) {
          puff = new Mesh(this.puffs[0]!, this.fumes)
          puff.renderOrder = 5
          house.smoke.push(puff)
          house.group.add(puff)
        }
        puff.geometry = this.puffs[smokeFrame(seconds, i.key.length * 17 + o.x * 7)]!
        // Behind every house, as in the app.
        puff.position.set(o.x, o.y, i.rear ? -0.1 : -0.5)
      })
      house.smoke.forEach((puff, n) => (puff.visible = n < outlets.length))
    }
  }

  // Sky

  /** `plain`: with one band of clouds only, for slow devices. */
  private applySky(p: StoryPose, seconds: number, plain: boolean) {
    const { from, to, mix } = p.sky
    for (const phase of [from, to]) {
      if (!this.skies.has(phase) && this.art.skies.has(phase)) this.skies.set(phase, this.buildSky(phase))
    }
    // Until a sky arrives, the one that is there stands in for it.
    if (!this.skies.size) {
      const [any] = this.art.skies.keys()
      if (any) this.skies.set(any, this.buildSky(any))
    }
    const only = [from, to, ...this.skies.keys()].find((s) => this.skies.has(s))
    if (!only) return
    const one = from === to || mix === 0 || !this.skies.has(from) || !this.skies.has(to)
    for (const [phase, sky] of this.skies) {
      const old = one ? phase === only : phase === from && mix < 1
      const next = !one && phase === to
      // The next sky covers the last one before that goes, so the clouds never thin out in between.
      const opacity = old ? (one ? 1 : Math.min(1, 2 - 2 * mix)) : next ? Math.min(1, 2 * mix) : 0
      // Quickly, so the two suns are hardly seen together.
      this.show(sky.base, old ? 1 : next ? ease(part(mix, 0.35, 0.65)) : 0, 0)
      sky.base.mesh.renderOrder = next ? 1 : 0
      sky.far.forEach((l, n) => this.show(l, plain && n > STOREYS ? 0 : opacity, seconds))
      for (const l of sky.near) this.show(l, plain ? 0 : opacity * 0.92 * part(p.camera.zoom, 3, 3.8), seconds)
    }
  }

  private show(l: Layer, opacity: number, seconds: number) {
    l.mesh.visible = opacity > 0
    l.mesh.material.opacity = opacity
    if (l.drift) l.mesh.position.x = l.shift + ((seconds * l.drift) % 640)
  }

  private buildSky(phase: SkyPhase) {
    const art = this.art.skies.get(phase)!
    const { groundY, width: town } = this.art.town
    const layer = (map: Texture, w: number, h: number, drift = 0): Layer => {
      const material = new MeshBasicMaterial({ map, transparent: true, depthWrite: false })
      return { mesh: new Mesh(new PlaneGeometry(w, h), material), drift, shift: 0 }
    }

    const s = screenSize(this.width, this.height)
    const base = layer(art.base, s.width, s.height)
    base.mesh.position.set(this.width / 2, s.height / 2, 0)
    const u = (town - s.width) / 2 / town
    const v = -groundY / SKY_ROWS
    showPart(base.mesh.geometry, u, v, 1 - u, v + s.height / SKY_ROWS)
    this.backdrop.add(base.mesh)

    /** Pushed back and enlarged as much, so at zoom 1 above the ground it is exactly the app's picture. */
    const back = (l: Layer, z: number, h: number, y: number) => {
      const s = 1 - z / this.distance
      const middle = this.height / 2 - groundY
      l.mesh.scale.set(s, s, 1)
      l.shift = town / 2
      l.mesh.position.set(town / 2, middle + (y + h / 2 - middle) * s, z)
      this.scene.add(l.mesh)
    }
    const far: Layer[] = []
    const horizon = layer(art.horizon, town * 3, 52)
    showPart(horizon.mesh.geometry, -1, 0, 2, 1)
    back(horizon, -200, 52, 0)
    horizon.mesh.renderOrder = 4
    far.push(horizon)
    CLOUDS.forEach(({ z, drift }, band) => {
      for (let storey = 0; storey < STOREYS; storey++) {
        const cloud = layer(art.clouds[band]!, town * 5, SKY_ROWS, drift)
        const turn = storey * 0.37
        showPart(cloud.mesh.geometry, turn - 2, 0, turn + 3, 1)
        back(cloud, z, SKY_ROWS, storey * SKY_ROWS)
        cloud.mesh.renderOrder = [1, 3, 2][band]!
        far.push(cloud)
      }
    })
    // In front of the falling file; close-ups only, or they would hang before the street.
    const near = [{ z: 45, y: 150, turn: 0.1 }, { z: 70, y: 290, turn: 0.62 }, { z: 45, y: 430, turn: 0.32 }].map(({ z, y, turn }) => {
      const cloud = layer(art.clouds[1], town * 3, SKY_ROWS, 0.4)
      showPart(cloud.mesh.geometry, turn - 1, 0, turn + 2, 1)
      cloud.mesh.scale.set(0.5, 0.5, 1)
      cloud.shift = town / 2
      cloud.mesh.position.set(town / 2, y + SKY_ROWS / 4, z)
      cloud.mesh.renderOrder = 10
      this.scene.add(cloud.mesh)
      return cloud
    })
    return { base, far, near }
  }
}

/** Shows this part of the texture on the whole plane. */
function showPart(g: PlaneGeometry, u0: number, v0: number, u1: number, v1: number) {
  g.setAttribute('uv', new Float32BufferAttribute([u0, v1, u1, v1, u0, v0, u1, v0], 2))
}

/** A pixel question mark over the relic. */
function question(): BufferGeometry {
  const rows = ['.XXX.', 'X...X', '....X', '..XX.', '..X..', '.....', '..X..']
  const corners: number[] = []
  rows.forEach((row, n) =>
    [...row].forEach((c, i) => {
      if (c !== 'X') return
      const [x, y] = [i - 2.5, 9 + rows.length - 1 - n]
      corners.push(x, y, 0, x + 1, y, 0, x + 1, y + 1, 0, x, y, 0, x + 1, y + 1, 0, x, y + 1, 0)
    }),
  )
  return new BufferGeometry().setAttribute('position', new Float32BufferAttribute(corners, 3))
}
