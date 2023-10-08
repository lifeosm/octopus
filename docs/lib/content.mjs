import { readFile } from 'node:fs/promises'
import { join } from 'node:path'
import { parse } from 'yaml'
import { canonical, guides, site } from './site.mjs'

export function paths() {
  return guides.map(({ slug }) => ({ slug }))
}

export async function readGuide(slug) {
  if (!guides.some(guide => guide.slug === slug)) throw new Error('Unknown guide page')
  const raw = await readFile(join(process.cwd(), 'content', 'docs', `${slug}.mdx`), 'utf8')
  const frontmatter = raw.match(/^---\n([\s\S]+?)\n---\n([\s\S]*)$/)
  if (!frontmatter) throw new Error(`Missing front matter in ${slug}`)
  const { title, description } = parse(frontmatter[1])
  if (!title || !description) throw new Error(`Missing guide metadata for ${slug}`)
  return { title, description, body: frontmatter[2].trim() }
}

export function pageRecord(path, title, description) {
  return {
    title,
    description,
    url: canonical(path),
    markdown: canonical(`${path}index.md`),
    repository: site.repo,
  }
}

export const md = content => new Response(`${content.trim()}\n`, {
  headers: { 'Content-Type': 'text/markdown; charset=utf-8' },
})
