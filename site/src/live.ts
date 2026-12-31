import type { FileKind, SceneId } from './copy'
import { loadArt } from './render/art'
import { Stage } from './render/stage'
import { KINDS, type Choice } from './story/kinds'
import { ease, poseAt } from './story/pose'
import { locate, SCENES, scrollFor } from './story/timeline'
import type { Picker } from './ui/picker'

const root = document.documentElement
const PLACE = 'place:'

let recalled = false

/** Where the visitor was, if they are coming back to this page rather than opening it anew. Once: later they have moved on. */
function recall(): { scene: SceneId; t: number; kind: FileKind } | undefined {
  if (recalled) return
  recalled = true
  const [visit] = performance.getEntriesByType('navigation') as PerformanceNavigationTiming[]
  if (visit?.type !== 'reload' && visit?.type !== 'back_forward') return
  try {
    const p = JSON.parse(sessionStorage.getItem(PLACE + location.pathname) ?? 'null')
    if (SCENES.some((s) => s.id === p?.scene) && p.t >= 0 && p.t <= 1 && KINDS.some((k) => k.id === p.kind)) return p
  } catch {}
}

/** Where the address points, if it is one of the page's own places. */
function linked(): { scene: SceneId; t: number } | undefined {
  const id = location.hash.slice(1)
  if (id === 'download') return { scene: 'home', t: 1 }
  const scene = SCENES.find((s) => s.id === id)
  // As far as its words have come up by the top of its section.
  return scene && { scene: scene.id, t: scene.id === 'desk' ? 0 : 0.3 / scene.length }
}

export interface Live { stop(): void }

/**
 * Tells the story in 3D. `seen` is where the visitor is in the page of stills it replaces; `lost` is called if the
 * drawing stops for good.
 */
export async function startLive(o: {
  choice: Choice
  picker: Picker
  seen(): SceneId
  mark(scene: SceneId): void
  lost(): void
  /** Asked once everything has arrived: the visitor may want less motion by now. */
  wanted(): boolean
}): Promise<Live | undefined> {
  const { choice, picker } = o
  const art = await loadArt(`${import.meta.env.BASE_URL}art/`)
  const saved = recall()
  const start = () => saved ?? linked() ?? { scene: o.seen(), t: 0 }
  // The page of stills stays until there is something to draw.
  const { scene, t } = start()
  const { sky } = poseAt(scene, t, { kind: choice.kind, hour: new Date().getHours(), viewWidth: 640, town: art.town })
  await Promise.all([art.sky(sky.from), art.sky(sky.to)])
  if (!o.wanted()) return
  const over = new AbortController()
  const { signal } = over
  const holder = document.getElementById('stage')!
  const canvas = document.createElement('canvas')
  const stage = new Stage(canvas, art)
  const nav = document.querySelector('nav')!
  const sections = SCENES.map((s) => document.getElementById(s.id)!)
  SCENES.forEach((s, i) => sections[i]!.style.setProperty('--screens', String(s.length)))

  let tops: number[] = []
  let end = 0
  let place: { scene: SceneId; t: number } = { scene: 'desk', t: 0 }
  let size = ''

  /** A scene begins as its words come up, just before they reach the top. */
  const measure = () => {
    const early = holder.clientHeight * 0.3
    // Words taller than the window come up until their end shows, and stay there.
    for (const s of sections) {
      const words = s.querySelector<HTMLElement>('.words')!
      words.style.setProperty('--room', `${window.innerHeight - words.offsetHeight - 24 - nav.offsetHeight * Number(getComputedStyle(nav).flexDirection === 'row')}px`)
    }
    tops = sections.map((s, i) => (i === 0 ? 0 : s.offsetTop - early))
    end = root.scrollHeight - window.innerHeight
  }
  const go = (p: { scene: SceneId; t: number }) =>
    window.scrollTo({ top: scrollFor(p.scene, p.t, tops, end), behavior: 'instant' })
  const pose = () => poseAt(place.scene, place.t, { kind: choice.kind, hour: new Date().getHours(), viewWidth: stage.width, town: art.town })

  /** The holder is as tall as the largest viewport, so a folding address bar changes nothing. */
  const resize = () => {
    const now = `${holder.clientWidth}x${holder.clientHeight}@${devicePixelRatio}`
    // But the page then scrolls less far.
    if (now === size) return measure()
    size = now
    stage.resize(holder.clientWidth, holder.clientHeight, devicePixelRatio)
    for (const [k, v] of Object.entries(stage.screen)) holder.parentElement!.style.setProperty(`--screen-${k}`, String(v))
    measure()
    go(place)
  }

  let frame = 0
  let ride = 0
  const stop = (): undefined => {
    over.abort()
    cancelAnimationFrame(frame)
    cancelAnimationFrame(ride)
    stage.dispose()
    canvas.remove()
    for (const s of sections) s.classList.remove('now')
    root.classList.remove('live')
    delete root.dataset.scene
    history.scrollRestoration = 'auto'
  }

  // The page is much longer once it is live, so the browser cannot restore its own position.
  history.scrollRestoration = 'manual'
  const from = start()
  holder.append(canvas)
  root.classList.add('live')
  delete root.dataset.still
  measure()
  if (saved) choice.kind = root.dataset.kind = saved.kind
  place = from.scene === 'desk' || from === saved || from.t === 1 ? from : locate(document.getElementById(from.scene)!.offsetTop, tops, end)
  resize()

  /** Moves the page for the visitor, until they do it themselves. */
  const travel = (to: number, ms: number) => {
    const from = window.scrollY
    const began = performance.now()
    cancelAnimationFrame(ride)
    const step = (now: number) => {
      const t = Math.min(1, Math.max(0, (now - began) / ms))
      window.scrollTo({ top: from + (to - from) * ease(t), behavior: 'instant' })
      if (t < 1) ride = requestAnimationFrame(step)
    }
    ride = requestAnimationFrame(step)
  }
  for (const type of ['wheel', 'touchstart', 'pointerdown', 'keydown'] as const) {
    addEventListener(type, () => cancelAnimationFrame(ride), { passive: true, signal })
  }

  picker.scene = () => locate(window.scrollY, tops, end).scene
  picker.dropped = () => travel(scrollFor('fall', 0.12, tops, end), 1800)
  document.querySelector('[data-again]')!.addEventListener('click', () => {
    go({ scene: 'desk', t: 0 })
    picker.update('desk', 0)
    document.querySelector<HTMLElement>(`[data-file="${choice.kind}"]`)!.focus({ preventScroll: true })
  }, { signal })

  // The menu moves within the page and leaves no trail for Back to walk through.
  for (const a of nav.querySelectorAll<HTMLAnchorElement>('a:not([href="#home"])')) {
    a.addEventListener('click', (e) => {
      e.preventDefault()
      window.scrollTo({ top: document.getElementById(a.hash.slice(1))!.offsetTop, behavior: 'instant' })
    }, { signal })
  }

  // The download is at the very end, once the Mac is back.
  for (const a of document.querySelectorAll<HTMLAnchorElement>('a[href="#download"], a[href="#home"]')) {
    a.addEventListener('click', (e) => {
      e.preventDefault()
      go({ scene: 'home', t: 1 })
      if (a.classList.contains('skip')) {
        requestAnimationFrame(() => document.querySelector<HTMLElement>('#download .button:not([hidden])')!.focus({ preventScroll: true }))
      }
    }, { signal })
  }

  let last = 0
  const draw = (ms: number) => {
    if (last) stage.quality.sample(ms - last)
    last = ms
    place = locate(window.scrollY, tops, end)
    const p = pose()
    for (const phase of [p.sky.from, p.sky.to]) if (!art.skies.has(phase)) art.sky(phase).catch(() => {})
    stage.render(p, choice.kind, ms / 1000)
    if (root.dataset.scene !== place.scene) {
      root.dataset.scene = place.scene
      o.mark(place.scene)
      for (const s of sections) s.classList.toggle('now', s.id === place.scene)
    }
    picker.update(place.scene, place.t)
    root.dataset.quality = String(stage.quality.level)
    root.dataset.t = place.t.toFixed(4)
    root.dataset.sky = p.sky.mix > 0.5 ? p.sky.to : p.sky.from
    frame = requestAnimationFrame(draw)
  }
  frame = requestAnimationFrame(draw)

  addEventListener('resize', resize, { signal })
  canvas.addEventListener('webglcontextlost', o.lost, { signal })
  // Located again: the last frame may be older than the last scroll. Browsers may drop a history entry's
  // state when it is set this late, but not session storage.
  addEventListener('pagehide', () => {
    try {
      sessionStorage.setItem(PLACE + location.pathname, JSON.stringify({ ...locate(window.scrollY, tops, end), kind: choice.kind }))
    } catch {} // Storage may be off; then a reload starts at the desk.
  }, { signal })
  // The other skies, before they are needed.
  void (async () => {
    for (const phase of ['day', 'sunset', 'night'] as const) await art.sky(phase).catch(() => {})
  })()

  return { stop }
}
