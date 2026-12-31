import type { SceneId } from './copy'
import { seen, showStills } from './fallback'
import type { Live } from './live'
import { Choice } from './story/kinds'
import { mountDownload } from './ui/download'
import { mountLanguage } from './ui/language'
import { mountNav } from './ui/nav'
import { mountPicker } from './ui/picker'

const root = document.documentElement
const scene = () => (root.dataset.scene as SceneId | undefined) ?? seen()

mountDownload(document.getElementById('download')!)
mountLanguage(document.querySelector<HTMLAnchorElement>('header [data-lang]')!, scene)
const mark = mountNav(document.querySelector('nav')!)
const choice = new Choice()
const picker = mountPicker(document.getElementById('desktop')!, choice)
document.querySelector('[data-again]')!.addEventListener('click', () => {
  if (!root.classList.contains('live')) document.getElementById('desk')!.scrollIntoView()
})

const calm = matchMedia('(prefers-reduced-motion: reduce)')
let live: Live | undefined
let turn = 0
/** The stills are a whole page of their own, so nobody needs to wait longer than this. */
const PATIENCE = 20_000

/** The 3D code and its pictures are fetched only where they will be used. */
async function begin() {
  const mine = ++turn
  const stills = (why: Parameters<typeof showStills>[0]) => {
    turn++
    const at = scene()
    live?.stop()
    live = undefined
    picker.rest()
    showStills(why, at)
  }
  if (calm.matches) return stills('reduced-motion')
  if (!canDraw()) return stills('no-webgl')
  const late = setTimeout(() => mine === turn && !live && stills('load-failed'), PATIENCE)
  try {
    const { startLive } = await import('./live')
    if (mine !== turn) return
    const started = await startLive({ choice, picker, seen, mark, lost: () => stills('context-lost'), wanted: () => mine === turn })
    if (started) live = started
  } catch (e) {
    console.warn(e)
    if (mine === turn) stills('load-failed')
  } finally {
    clearTimeout(late)
  }
}

function canDraw(): boolean {
  const gl = document.createElement('canvas').getContext('webgl2')
  gl?.getExtension('WEBGL_lose_context')?.loseContext()
  return Boolean(gl)
}

calm.addEventListener('change', begin)
void begin()
