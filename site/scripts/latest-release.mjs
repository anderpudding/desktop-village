// Prints the address of the newest DMG for DOWNLOAD_URL, or of the release page when it cannot be found.
import { pathToFileURL } from 'node:url'

const REPO = 'anderpudding/desktop-village'
const PAGE = `https://github.com/${REPO}/releases/latest`

/** @param {any} release @returns {string} */
export function dmgUrl(release) {
  const urls = (release?.assets ?? []).map((/** @type {any} */ a) => a?.browser_download_url)
  return (
    urls.find(
      (/** @type {any} */ u) =>
        typeof u === 'string' && u.startsWith(`https://github.com/${REPO}/releases/download/`) && u.endsWith('.dmg'),
    ) ?? PAGE
  )
}

if (import.meta.url === pathToFileURL(process.argv[1] ?? '').href) {
  let release = null
  try {
    const api = process.env.GITHUB_API_URL ?? 'https://api.github.com'
    const token = process.env.GITHUB_TOKEN
    const r = await fetch(`${api}/repos/${REPO}/releases/latest`, {
      headers: { accept: 'application/vnd.github+json', ...(token ? { authorization: `Bearer ${token}` } : {}) },
      signal: AbortSignal.timeout(15000),
    })
    if (r.ok) release = await r.json()
    else console.error(`latest release: ${r.status}`)
  } catch (e) {
    console.error(`latest release: ${e}`)
  }
  console.log(dmgUrl(release))
}
