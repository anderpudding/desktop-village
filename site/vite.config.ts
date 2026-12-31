import { resolve } from 'node:path'
import { defineConfig, type Plugin } from 'vite'
import { RELEASES, renderPage } from './src/template.ts'

/** The public address, ending with a slash. Its path becomes the base, so a sub-path and a domain both work. */
const siteUrl = (process.env.SITE_URL || 'http://localhost:5173/').replace(/\/*$/, '/')
const downloadUrl = process.env.DOWNLOAD_URL || RELEASES

/** index.html and ko/index.html only mark where the pages are. */
const pages: Plugin = {
  name: 'tucktown-pages',
  transformIndexHtml: {
    order: 'pre',
    handler: (_, ctx) => renderPage(ctx.path.includes('/ko/') ? 'ko' : 'en', { siteUrl, downloadUrl }),
  },
}

export default defineConfig({
  base: new URL(siteUrl).pathname,
  plugins: [pages],
  build: {
    rollupOptions: {
      input: { en: resolve(import.meta.dirname, 'index.html'), ko: resolve(import.meta.dirname, 'ko/index.html') },
    },
  },
})
