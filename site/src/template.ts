import { KINDS } from './story/kinds.ts'
import { LANGUAGE, redirectFor } from './ui/language.ts'
import { copy, type FileKind, type Lang, type SceneId } from './copy.ts'

const REPO = 'https://github.com/anderpudding/desktop-village'
export const RELEASES = `${REPO}/releases/latest`

const escape = (s: string) =>
  s.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;')

/** The whole document for one language, readable before any script runs. `siteUrl` ends with a slash. */
export function renderPage(lang: Lang, opts: { siteUrl: string; downloadUrl: string }): string {
  const c = copy[lang]
  const other: Lang = lang === 'ko' ? 'en' : 'ko'
  const url = (l: Lang) => new URL(l === 'ko' ? 'ko/' : '', opts.siteUrl).href
  const base = new URL(opts.siteUrl).pathname
  const list = (lines: string[]) => `<ul>${lines.map((l) => `<li>${escape(l)}</li>`).join('')}</ul>`
  const download = `<a class="button" data-download href="${escape(opts.downloadUrl)}">${escape(c.ui.download)}</a>`

  const kinds = Object.entries(c.files) as [FileKind, { name: string; study: string }][]
  const more: Partial<Record<SceneId, string>> = {
    study: kinds.map(([k, f]) => `<p class="study-line" data-kind="${k}">${escape(f.study)}</p>`).join(''),
    promise: `<div class="promises">
        <div><h3>${escape(c.ui.looksTitle)}</h3>${list(c.promise.looks)}</div>
        <div><h3>${escape(c.ui.neverTitle)}</h3>${list(c.promise.never)}</div>
        <p class="fine">${escape(c.promise.access)}</p>
      </div>`,
    home: `<div id="download"><button type="button" class="button" data-send hidden>${escape(c.ui.sendToMac)}</button>
        <p role="status" data-copied="${escape(c.ui.copied)}"></p>
        ${download}
        <p class="small">${escape(c.ui.requirements)}</p>
        <button type="button" class="link" data-again>${escape(c.ui.again)}</button>
        <p class="small"><a href="${REPO}${lang === 'ko' ? '/blob/main/docs/i18n/README.ko.md#시작하기' : '#quick-start'}">${escape(c.ui.tested)}</a>
          · <a href="${REPO}">${escape(c.ui.source)}</a></p>
      </div>`,
  }
  const desktop = `<div id="desktop"><ul>${KINDS.map(
    ({ id, color }) =>
      `<li><button type="button" data-file="${id}" data-color="${color}" style="--file:${color}"><i class="file"></i><span>${escape(c.files[id].name)}</span></button></li>`,
  ).join('')}</ul><div id="trash"><i class="bin"></i><span>${escape(c.ui.trash)}</span></div></div>`
  // As large as they are, so nothing moves when they arrive.
  const still = (name: string, first: boolean, kind = '') =>
    `<img class="still" src="${base}stills/${name}.png" width="960" height="540" alt=""${first ? '' : ' loading="lazy"'}${kind && ` data-kind="${kind}"`} />`
  const stills = (id: SceneId) =>
    id === 'study' ? KINDS.map((k) => still(`study-${k.id}`, false, k.id)).join('') : still(id, id === 'desk')
  const sections = (Object.keys(c.scenes) as SceneId[])
    .map((id, i) => {
      const h = i === 0 ? 'h1' : 'h2'
      const s = c.scenes[id]
      return `<section id="${id}"><div class="track"><div class="words"><${h}>${escape(s.title)}</${h}>
      <p>${escape(s.body)}</p>${more[id] ?? ''}</div></div>${stills(id)}${id === 'desk' ? desktop : ''}</section>`
    })
    .join('\n    ')

  const menu = (Object.keys(c.scenes) as SceneId[])
    .map((id) => `<a href="#${id}"><span>${escape(c.menu[id])}</span></a>`)
    .join('')
  // Before anything is drawn. Later visits follow the language chosen here.
  const redirect = `(() => { let saved = null; try { saved = localStorage.getItem('${LANGUAGE}') } catch {}
      if ((${redirectFor})('en', saved, navigator.languages || [])) location.replace('${base}ko/' + location.search + location.hash) })()`

  return `<!doctype html>
<html lang="${lang}" data-kind="art">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover" />
${lang === 'en' ? `    <script>${redirect}</script>\n` : ''}    <title>${escape(c.meta.title)}</title>
    <meta name="description" content="${escape(c.meta.description)}" />
    <link rel="canonical" href="${url(lang)}" />
    <link rel="alternate" hreflang="en" href="${url('en')}" />
    <link rel="alternate" hreflang="ko" href="${url('ko')}" />
    <meta property="og:type" content="website" />
    <meta property="og:url" content="${url(lang)}" />
    <meta property="og:title" content="${escape(c.meta.title)}" />
    <meta property="og:description" content="${escape(c.meta.description)}" />
    <meta property="og:image" content="${new URL(`og/${lang}.png`, opts.siteUrl).href}" />
    <meta name="twitter:card" content="summary_large_image" />
    <link rel="icon" type="image/png" href="/icon.png" />
    <link rel="stylesheet" href="/src/style.css" />
    <script type="module" src="/src/main.ts"></script>
  </head>
  <body>
    <a class="skip" href="#download">${escape(c.ui.skipToDownload)}</a>
    <header>
      <strong>Tucktown</strong>
      <a data-lang="${other}" hreflang="${other}" lang="${other}" href="${base}${other === 'ko' ? 'ko/' : ''}">${escape(c.ui.language)}</a>
      ${download.replace('class="button"', 'class="button small-button"')}
    </header>
    <nav aria-label="${escape(c.ui.menu)}">${menu}</nav>
    <div id="stage" aria-hidden="true"></div>
    <main>
    ${sections}
    </main>
  </body>
</html>
`
}
