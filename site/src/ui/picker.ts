import type { FileKind, SceneId } from '../copy'
import type { Choice } from '../story/kinds'
import { part } from '../story/pose'

export interface Picker {
  /** Follows the scroll: the chosen file goes into the trash and the others fade. */
  update(scene: SceneId, t: number): void
}

/** The files on the Mac's screen. They are pressed, or dragged with a mouse; a finger is left to scroll. */
export function mountPicker(
  root: HTMLElement,
  o: { choice: Choice; scene(): SceneId; onDrop(k: FileKind): void },
): Picker {
  const files = [...root.querySelectorAll<HTMLButtonElement>('[data-file]')]
  const trash = root.querySelector<HTMLElement>('#trash')!
  let dragged = false

  const drop = (b: HTMLButtonElement) => {
    const kind = b.dataset.file as FileKind
    if (o.choice.choose(kind, o.scene())) o.onDrop(kind)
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
        if (dragged && m.type === 'pointerup' && over(m)) drop(b)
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
  return {
    update(scene, t) {
      const gone = scene === 'desk' ? part(t, 0, 0.15) : 1
      if (gone === last) return
      last = gone
      root.inert = gone >= 1
      root.style.visibility = gone >= 1 ? 'hidden' : ''
      trash.style.opacity = String(1 - part(gone, 0.7, 1))
      for (const b of files) {
        const chosen = b.dataset.file === o.choice.kind
        b.style.opacity = String(chosen ? 1 - part(gone, 0.7, 1) : 1 - gone)
        if (gone === 0) b.style.translate = b.style.scale = ''
        else if (chosen) {
          b.style.translate = `${(trash.offsetLeft - b.offsetLeft) * gone}px ${(trash.offsetTop - b.offsetTop) * gone}px`
          b.style.scale = String(1 - 0.6 * gone)
        }
      }
    },
  }
}
