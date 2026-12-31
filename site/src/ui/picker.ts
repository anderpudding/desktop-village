import type { FileKind, SceneId } from '../copy'
import type { Choice } from '../story/kinds'
import { between, part } from '../story/pose'

export interface Picker {
  /** Where the visitor is; a file can be thrown away at the desk only. */
  scene(): SceneId
  /** Called with the file gone. */
  dropped(): void
  /** Follows the scroll: the chosen file goes into the trash and the others fade. */
  update(scene: SceneId, t: number): void
  /** For the page of stills, where the files stay as they are and the story is a jump away. */
  rest(): void
}

/** The files on the Mac's screen. They are pressed, or dragged with a mouse; a finger is left to scroll. */
export function mountPicker(root: HTMLElement, choice: Choice): Picker {
  const files = [...root.querySelectorAll<HTMLButtonElement>('[data-file]')]
  const trash = root.querySelector<HTMLElement>('#trash')!
  let dragged = false
  /** Where a file was let go over the trash, from its own place. */
  let landed: { file: HTMLElement; x: number; y: number } | undefined

  const drop = (b: HTMLButtonElement) => {
    const kind = b.dataset.file as FileKind
    if (!choice.choose(kind, picker.scene())) return
    document.documentElement.dataset.kind = kind
    picker.dropped()
  }

  for (const b of files) {
    // The click that ends a drag is not a press.
    b.addEventListener('click', () => {
      if (!dragged) drop(b)
      dragged = false
    })
    b.addEventListener('pointerdown', (e) => {
      dragged = false
      if (e.pointerType === 'touch' || e.button !== 0) return
      b.setPointerCapture(e.pointerId)
      const move = (m: PointerEvent) => {
        const [x, y] = [m.clientX - e.clientX, m.clientY - e.clientY]
        if (!dragged && Math.hypot(x, y) < 5) return
        dragged = true
        b.classList.add('dragged')
        b.style.translate = `${x}px ${y}px`
        trash.classList.toggle('open', over(m))
      }
      const end = (m: PointerEvent) => {
        b.removeEventListener('pointermove', move)
        b.classList.remove('dragged')
        trash.classList.remove('open')
        if (dragged && m.type === 'pointerup' && over(m)) {
          landed = { file: b, x: m.clientX - e.clientX, y: m.clientY - e.clientY }
          drop(b)
        }
        else b.style.translate = ''
      }
      b.addEventListener('pointermove', move)
      b.addEventListener('pointerup', end, { once: true })
      b.addEventListener('pointercancel', end, { once: true })
    })
  }

  const over = (e: PointerEvent) => {
    const r = trash.getBoundingClientRect()
    return e.clientX >= r.left && e.clientX <= r.right && e.clientY >= r.top && e.clientY <= r.bottom
  }

  // Someone's own file is never taken, and must not replace the page either.
  for (const type of ['dragover', 'drop'] as const) {
    addEventListener(type, (e) => {
      if (!e.dataTransfer?.types.includes('Files')) return
      e.preventDefault()
      e.dataTransfer.dropEffect = 'none'
    })
  }

  let last = -1
  const jump = () => document.getElementById('fall')!.scrollIntoView({ behavior: 'instant' })
  const picker: Picker = {
    scene: () => 'desk',
    dropped: jump,
    rest() {
      last = -1
      landed = undefined
      root.inert = false
      for (const e of [root, trash, ...files]) e.removeAttribute('style')
      for (const b of files) b.style.setProperty('--file', b.dataset.color!)
      picker.scene = () => 'desk'
      picker.dropped = jump
    },
    update(scene, t) {
      const gone = scene === 'desk' ? part(t, 0, 0.15) : 1
      if (gone === last) return
      last = gone
      if (gone === 0) landed = undefined
      root.inert = gone >= 1
      root.style.visibility = gone >= 1 ? 'hidden' : ''
      trash.style.opacity = String(1 - part(gone, 0.7, 1))
      for (const b of files) {
        const chosen = b.dataset.file === choice.kind
        b.style.opacity = String(chosen ? 1 - part(gone, 0.7, 1) : 1 - gone)
        if (gone === 0) b.style.translate = b.style.scale = ''
        else if (chosen) {
          const from = landed?.file === b ? landed : { x: 0, y: 0 }
          const x = between(from.x, trash.offsetLeft - b.offsetLeft, gone)
          const y = between(from.y, trash.offsetTop - b.offsetTop, gone)
          b.style.translate = `${x}px ${y}px`
          b.style.scale = String(1 - 0.6 * gone)
        }
      }
    },
  }
  return picker
}
