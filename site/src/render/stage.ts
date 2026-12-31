import { LinearSRGBColorSpace, NearestFilter, WebGLRenderer, WebGLRenderTarget } from 'three'
import type { FileKind } from '../copy'
import type { StoryPose } from '../story/pose'
import type { Art } from './art'
import { DeskView, screenPlace, screenSize, type Rect } from './desk'
import { Quality } from './quality'
import { TownView } from './town'
import { fitViewport } from './viewport'

/** Draws a pose in few pixels and lets the browser enlarge them sharply. */
export class Stage {
  /** Of the picture, in its own pixels. */
  width = 1
  /** Where the Mac's screen is when the whole desk shows. */
  screen: Rect = { x: 0, y: 0, w: 1, h: 1 }
  readonly quality = new Quality()
  private height = 1
  /** Finer pixels at the desk, or the shrunken street would lose its windows. */
  private fine = 1
  private drawn = 0
  private readonly renderer: WebGLRenderer
  private readonly town: TownView
  private readonly desk = new DeskView()
  private readonly glass = new WebGLRenderTarget(1, 1, { magFilter: NearestFilter, minFilter: NearestFilter })

  constructor(private readonly canvas: HTMLCanvasElement, art: Art) {
    this.renderer = new WebGLRenderer({ canvas, antialias: false, alpha: false })
    this.renderer.outputColorSpace = LinearSRGBColorSpace
    this.renderer.autoClear = false
    this.town = new TownView(art)
    this.desk.setScreen(this.glass.texture)
  }

  resize(cssW: number, cssH: number, dpr: number) {
    const { width, height, scale } = fitViewport(cssW, cssH, dpr)
    const low = cssH < 500 && cssW > cssH
    this.width = width
    this.height = height
    this.screen = screenPlace(width, height, low)
    const s = screenSize(width, height)
    this.glass.setSize(s.width, s.height)
    this.fine = Math.min(4, scale, Math.max(1, Math.ceil(s.width / (this.screen.w * width))))
    this.canvas.style.width = `${(width * scale) / dpr}px`
    this.canvas.style.height = `${(height * scale) / dpr}px`
    this.town.resize(width, height)
    this.desk.resize(width, height, low)
    this.drawn = 0
  }

  render(p: StoryPose, kind: FileKind, seconds: number) {
    this.town.apply(p, kind, seconds, this.quality.level > 0)
    const close = p.deskZoom >= 1
    const pixels = close || this.quality.level === 2 ? 1 : this.fine
    if (pixels !== this.drawn) {
      this.drawn = pixels
      this.renderer.setSize(this.width * pixels, this.height * pixels, false)
    }
    if (close) return this.town.render(this.renderer)
    this.renderer.setRenderTarget(this.glass)
    this.town.render(this.renderer, true)
    this.renderer.setRenderTarget(null)
    this.desk.apply(p.deskZoom, this.town.light, p.ending)
    this.desk.render(this.renderer)
  }

  dispose() {
    this.town.dispose()
    this.desk.dispose()
    this.glass.dispose()
    this.renderer.dispose()
  }
}
