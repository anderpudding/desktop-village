import {
  AmbientLight, BoxGeometry, Color, ConeGeometry, CylinderGeometry, DirectionalLight, Group, Mesh, MeshBasicMaterial,
  MeshLambertMaterial, PerspectiveCamera, PlaneGeometry, Scene, type BufferGeometry, type Texture, type WebGLRenderer,
} from 'three'

const FOV = 30
/** The proportions of the Mac's screen. */
const SCREEN = 1.6

/** In shares of the view, from its top left corner. */
export interface Rect { x: number; y: number; w: number; h: number }

/** How much of the town the Mac's screen shows: all of the view, and more at the sides or on top. */
export function screenSize(width: number, height: number): { width: number; height: number } {
  const w = Math.max(width, Math.ceil(height * SCREEN))
  // An even share on both sides, or the picture would shift by half a pixel when the screen fills the view.
  return { width: w + ((w - width) % 2), height: Math.max(height, Math.ceil(width / SCREEN)) }
}

/**
 * Where the screen is when the whole desk shows: clear of the words, which are above it or on its left.
 * `low`: a phone on its side. `last`: at the end of the story, where there are more words.
 */
export function screenPlace(width: number, height: number, low: boolean, last = false): Rect {
  const s = screenSize(width, height)
  const squat = width / height > 0.5
  const [maxW, maxH, x, y] = low || (last && width > height) ? [0.48, 0.62, 0.72, 0.55] : width > height ? [0.62, 0.48, 0.5, 0.62] : [0.88, 0.4, 0.5, last ? (squat ? 0.8 : 0.72) : squat ? 0.67 : 0.56]
  const scale = Math.min((maxW * width) / s.width, (maxH * height) / s.height)
  const [w, h] = [(s.width * scale) / width, (s.height * scale) / height]
  return { x: x - w / 2, y: y - h / 2, w, h }
}

/** A plain computer on a desk. Its screen shows the town, and coming close to it is coming into the town. */
export class DeskView {
  readonly scene = new Scene()
  private readonly camera = new PerspectiveCamera(FOV, 1, 5, 8000)
  private readonly glass = new Mesh(new PlaneGeometry(1, 1), new MeshBasicMaterial())
  private readonly sun = new DirectionalLight(0xffffff, 2)
  private readonly air = new AmbientLight(0xffffff, 1.6)
  private readonly wall = new Color(0xe7d3b4)
  private readonly furniture = new Group()
  private width = 1
  private height = 1
  private low = false

  constructor() {
    this.sun.position.set(-1, 2, 2.5)
    this.scene.background = new Color()
    this.scene.add(this.glass, this.furniture, this.sun, this.air)
  }

  setScreen(t: Texture) {
    this.glass.material.map = t
    this.glass.material.needsUpdate = true
  }

  resize(width: number, height: number, low: boolean) {
    this.width = width
    this.height = height
    this.low = low
    const s = screenSize(width, height)
    this.glass.scale.set(s.width, s.height, 1)
    this.glass.position.set(0, s.height / 2, 0)
    this.furnish(s.width, s.height)
    this.camera.aspect = width / height
    this.camera.updateProjectionMatrix()
  }

  /** `zoom` 1: the bottom of the screen is the bottom of the view, one pixel for one pixel. */
  apply(zoom: number, light: Color, last: boolean) {
    const place = screenPlace(this.width, this.height, this.low, last)
    const s = screenSize(this.width, this.height)
    const far = s.width / (place.w * this.width)
    const scale = far ** (1 - zoom)
    // What the middle of the view looks at, when far away and when close.
    const x = (0.5 - place.x - place.w / 2) * this.width * far
    const y = s.height / 2 + (place.y + place.h / 2 - 0.5) * this.height * far
    // Along with the scale rather than the zoom, so the screen grows on the spot.
    const near = far > 1 ? (far - scale) / (far - 1) : zoom
    this.camera.position.set(x * (1 - near), y + (this.height / 2 - y) * near, (this.height / 2 / Math.tan((FOV * Math.PI) / 360)) * scale)
    this.sun.color.copy(light)
    this.air.color.copy(light)
    ;(this.scene.background as Color).copy(this.wall).multiply(light)
  }

  render(renderer: WebGLRenderer) {
    renderer.clear()
    renderer.render(this.scene, this.camera)
  }

  dispose() {
    this.clear()
    this.glass.geometry.dispose()
    this.glass.material.dispose()
  }

  private clear() {
    for (const m of this.furniture.children as Mesh<BufferGeometry, MeshLambertMaterial>[]) {
      m.geometry.dispose()
      m.material.dispose()
    }
    this.furniture.clear()
  }

  /** Everything is measured by the screen, `w` by `h`, whose bottom edge is at 0. */
  private furnish(w: number, h: number) {
    this.clear()
    const add = (g: BufferGeometry, color: number, x: number, y: number, z: number) => {
      const m = new Mesh(g, new MeshLambertMaterial({ color }))
      m.position.set(x, y, z)
      this.furniture.add(m)
      return m
    }
    const box = (color: number, x: number, y: number, z: number, bw: number, bh: number, bd: number) =>
      add(new BoxGeometry(bw, bh, bd), color, x, y, z)
    const u = w / 100
    const edge = 2.2 * u
    const desk = -19 * u

    const shell = 0x4a4652
    box(shell, 0, h / 2, -3 * u, w + 2 * edge, h + 2 * edge, 5 * u)
    box(shell, 0, h + edge / 2, 0, w + 2 * edge, edge, 2 * u)
    box(shell, -(w + edge) / 2, h / 2, 0, edge, h, 2 * u)
    box(shell, (w + edge) / 2, h / 2, 0, edge, h, 2 * u)
    box(0xd9cbb6, 0, -2.6 * u, 0, w + 2 * edge, 5.2 * u, 2 * u)
    box(0xb9ab98, 0, -11 * u, -5 * u, 16 * u, 16 * u, 3 * u)
    box(0xd9cbb6, 0, desk + 0.7 * u, -1 * u, 30 * u, 1.4 * u, 16 * u)

    box(0xb07c52, 0, desk - 6 * u, 0, 400 * u, 12 * u, 90 * u)
    box(0x8f6241, 0, desk - 112 * u, 40 * u, 400 * u, 200 * u, 6 * u)

    box(0xe9dcc6, 0, desk + 0.8 * u, 24 * u, 44 * u, 1.6 * u, 12 * u)
    for (let row = 0; row < 3; row++) box(0xb9ab98, 0, desk + 1.8 * u, (20.5 + row * 3.4) * u, 40 * u, 0.6 * u, 2.4 * u)
    box(0xe9dcc6, 31 * u, desk + 1 * u, 24 * u, 5 * u, 2 * u, 8 * u)

    // A mug on one side, a pot plant on the other.
    add(new CylinderGeometry(4 * u, 3.6 * u, 8 * u, 10), 0xba714e, -62 * u, desk + 4 * u, 8 * u)
    add(new CylinderGeometry(3.3 * u, 3.3 * u, 0.4 * u, 10), 0x5b3a2a, -62 * u, desk + 8 * u, 8 * u)
    box(0xba714e, -67 * u, desk + 4 * u, 8 * u, 3 * u, 4 * u, 1.4 * u)
    add(new CylinderGeometry(6 * u, 4.4 * u, 10 * u, 8), 0xd79a67, 64 * u, desk + 5 * u, 0)
    add(new ConeGeometry(9 * u, 16 * u, 7), 0x4f7044, 64 * u, desk + 17 * u, 0)
    add(new ConeGeometry(7 * u, 14 * u, 7), 0x71894d, 64 * u, desk + 26 * u, 0)
    // A few things still to be tidied up.
    for (let i = 0; i < 3; i++) {
      box([0xf3ead8, 0xe4d6bd, 0xfff6e3][i]!, (-42 + i) * u, desk + (0.4 + i * 0.7) * u, (18 - i) * u, 13 * u, 0.6 * u, 16 * u).rotation.y = 0.2 - i * 0.16
    }
  }
}
