import { releasePaths } from '../lib/releases.mjs'
import assert from 'node:assert/strict'
import { readFile, stat } from 'node:fs/promises'
import { join, posix } from 'node:path'
import { base, canonical, guides } from '../lib/site.mjs'

const dist = process.argv[2] || 'dist'
const paths = ['', 'docs/', 'changelog/', ...guides.map(({ slug }) => `docs/${slug}/`),
  ...(await releasePaths()).map(({ tag }) => `changelog/${tag}/`)]
const sitemap = await readFile(join(dist, 'sitemap.xml'), 'utf8')
const llms = await readFile(join(dist, 'llms.txt'), 'utf8')
const escaped = value => value.replaceAll('&', '&amp;').replaceAll('"', '&quot;').replaceAll("'", '&#x27;')
const exists = async path => Boolean(await stat(path).catch(error => error.code === 'ENOENT' ? null : Promise.reject(error)))

for (const path of paths) {
  const prefix = join(dist, path)
  const [html, markdown, raw] = await Promise.all(
    ['index.html', 'index.md', 'index.json'].map(file => readFile(join(prefix, file), 'utf8')),
  )
  const facts = JSON.parse(raw)
  assert.equal(facts.url, canonical(path))
  assert.equal(facts.markdown, canonical(`${path}index.md`))
  assert.ok(html.includes(escaped(facts.title)) || path === '', `missing title at ${path}`)
  assert.ok(markdown.startsWith(`# ${facts.title}\n`), `Markdown title differs at ${path}`)
  assert.ok(sitemap.includes(canonical(path)), `sitemap missing ${path}`)
  if (path && path !== "docs/") assert.ok(llms.includes(facts.markdown), `llms.txt missing ${path}`)
  for (const [tag] of html.matchAll(/<(?:a|link|img|script|source)\b[^>]*>/g)) {
    if (tag.includes('rel="preconnect"')) continue
    const value = tag.match(/ (?:href|src|srcset)="([^"]+)"/i)
    if (!value) continue
    // The static export's picture sources each name a single asset.
    const url = new URL(value[1].replaceAll('&amp;', '&'), canonical(path))
    if (url.origin !== new URL(canonical('')).origin) continue
    const target = decodeURIComponent(url.pathname)
    assert.ok(!base || target === base || target.startsWith(`${base}/`), `link escaped BASE_PATH: ${target}`)
    const local = join(dist, target.slice(base.length))
    assert.ok(await exists(posix.extname(target) ? local : join(local, 'index.html')), `missing local asset or page: ${target}`)
  }
}
console.log(`Checked HTML, Markdown, JSON and local assets on ${paths.length} pages`)
