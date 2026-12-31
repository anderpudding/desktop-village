import type { SceneId } from './copy'
import { loadArt } from './render/art'
import { Stage } from './render/stage'
import { Choice } from './story/kinds'
import { poseAt } from './story/pose'
import { locate, SCENES, scrollFor } from './story/timeline'

const root = document.documentElement

const PLACE = 'place:'

/** Where the visitor was, if they are coming back to this page rather than opening it anew. */
function recall(): { scene: SceneId; t: number } | undefined {
  const [visit] = performance.getEntriesByType('navigation') as PerformanceNavigationTiming[]
  if (visit?.type !== 'reload' && visit?.type !== 'back_forward') return
  try {
    const p = JSON.parse(sessionStorage.getItem(PLACE + location.pathname) ?? 'null')
    if (SCENES.some((s) => s.id === p?.scene) && p.t >= 0 && p.t <= 1) return p
  } catch {}
}

async function start() {
  const art = await loadArt(`${import.meta.env.BASE_URL}art/`)
  const holder = document.getElementById('stage')!
  const canvas = document.createElement('canvas')
  const stage = new Stage(canvas, art)
  const choice = new Choice()
  const sections = SCENES.map((s) => document.getElementById(s.id)!)
  SCENES.forEach((s, i) => sections[i]!.style.setProperty('--screens', String(s.length)))

  let tops: number[] = []
  let end = 0
  let place: { scene: SceneId; t: number } = { scene: 'desk', t: 0 }
  let size = ''

  /** A scene begins as its words come up, just before they reach the top. */
  const measure = () => {
    const early = holder.clientHeight * 0.3
    tops = sections.map((s, i) => (i === 0 ? 0 : s.offsetTop - early))
    end = root.scrollHeight - window.innerHeight
  }
  const go = (p: { scene: SceneId; t: number }) =>
    window.scrollTo({ top: scrollFor(p.scene, p.t, tops, end), behavior: 'instant' })
  const pose = () => poseAt(place.scene, place.t, { kind: choice.kind, hour: new Date().getHours(), viewWidth: stage.width, town: art.town })

  /** The holder is as tall as the largest viewport, so a folding address bar changes nothing. */
  const resize = () => {
    const now = `${holder.clientWidth}x${holder.clientHeight}@${devicePixelRatio}`
    if (now === size) return
    size = now
    stage.resize(holder.clientWidth, holder.clientHeight, devicePixelRatio)
    measure()
    go(place)
  }

  // The page is much longer once it is live, so the browser cannot restore its own position.
  const saved = recall()
  history.scrollRestoration = 'manual'
  const before = place
  holder.append(canvas)
  root.classList.add('live')
  measure()
  if (saved) place = saved
  else if (location.hash && document.querySelector(location.hash)) {
    place = locate(document.querySelector<HTMLElement>(location.hash)!.offsetTop, tops, end)
  } else place = window.scrollY > 0 ? locate(window.scrollY, tops, end) : before
  resize()
  const first = pose()
  await Promise.all([art.sky(first.sky.from), art.sky(first.sky.to)])

  const draw = (ms: number) => {
    place = locate(window.scrollY, tops, end)
    const p = pose()
    for (const phase of [p.sky.from, p.sky.to]) if (!art.skies.has(phase)) art.sky(phase).catch(() => {})
    stage.render(p, choice.kind, ms / 1000)
    if (root.dataset.scene !== place.scene) {
      root.dataset.scene = place.scene
      for (const s of sections) s.classList.toggle('now', s.id === place.scene)
    }
    root.dataset.t = place.t.toFixed(4)
    root.dataset.sky = p.sky.mix > 0.5 ? p.sky.to : p.sky.from
    requestAnimationFrame(draw)
  }
  requestAnimationFrame(draw)

  addEventListener('resize', resize)
  // Located again: the last frame may be older than the last scroll. Browsers may drop a history entry's
  // state when it is set this late, but not session storage.
  addEventListener('pagehide', () => {
    try {
      sessionStorage.setItem(PLACE + location.pathname, JSON.stringify(locate(window.scrollY, tops, end)))
    } catch {} // Storage may be off; then a reload starts at the desk.
  })
  // The other skies, before they are needed.
  for (const phase of ['day', 'sunset', 'night'] as const) await art.sky(phase).catch(() => {})
}

start().catch((e) => console.error(e))
