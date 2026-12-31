import { LinearSRGBColorSpace, WebGLRenderer } from 'three'
import type { FileKind } from '../copy'
import type { StoryPose } from '../story/pose'
import type { Art } from './art'
import { TownView } from './town'
import { fitViewport } from './viewport'

/** Draws a pose in few pixels and lets the browser enlarge them sharply. */
export class Stage {
  /** Of the picture, in its own pixels. */
  width = 1
  private readonly renderer: WebGLRenderer
  private readonly town: TownView

  constructor(private readonly canvas: HTMLCanvasElement, art: Art) {
    this.renderer = new WebGLRenderer({ canvas, antialias: false, alpha: false })
    this.renderer.outputColorSpace = LinearSRGBColorSpace
    this.renderer.autoClear = false
    this.town = new TownView(art)
  }

  resize(cssW: number, cssH: number, dpr: number) {
    const { width, height, scale } = fitViewport(cssW, cssH, dpr)
    this.width = width
    this.renderer.setSize(width, height, false)
    this.canvas.style.width = `${(width * scale) / dpr}px`
    this.canvas.style.height = `${(height * scale) / dpr}px`
    this.town.resize(width, height)
  }

  render(p: StoryPose, kind: FileKind, seconds: number) {
    this.town.apply(p, kind, seconds)
    this.town.render(this.renderer)
  }

  dispose() {
    this.town.dispose()
    this.renderer.dispose()
  }
}
