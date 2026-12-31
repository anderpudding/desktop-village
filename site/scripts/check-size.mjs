// Fails when the built site is heavier than docs/superpowers/specs/2026-12-30-promo-website-design.md allows.
import { readdirSync, readFileSync } from 'node:fs'
import { gzipSync } from 'node:zlib'

const dist = new URL('../dist/', import.meta.url).pathname
const files = readdirSync(dist, { recursive: true, withFileTypes: true })
  .filter((f) => f.isFile())
  .map((f) => `${f.parentPath}/${f.name}`.replace(/\/+/g, '/').slice(dist.length))
const size = (list) => list.reduce((sum, f) => sum + gzipSync(readFileSync(dist + f)).length, 0)

/** Everything until the first scene is drawn. The other language's page is counted too, which does no harm. */
const first = files.filter((f) => !f.startsWith('og/') && !/^stills\/(?!desk)/.test(f) && !/^art\/sky\/(?!dawn)/.test(f))
const all = files.filter((f) => !f.startsWith('og/') && !f.startsWith('stills/'))

let heavy = false
for (const [name, list, limit] of [['first scene', first, 1.5], ['everything', all, 4]]) {
  const mb = size(list) / 1e6
  console.log(`${name}: ${mb.toFixed(2)} MB of ${limit} MB (${list.length} files, gzip)`)
  if (list.length === 0 || mb > limit) heavy = true
}
process.exit(heavy ? 1 : 0)
