import { releasePaths } from '../lib/releases.mjs'
import { canonical, guides } from '../lib/site.mjs'

export const dynamic = 'force-static'

export default async function sitemap() {
  const releases = await releasePaths()
  return ['', 'docs/', 'changelog/', ...guides.map(({ slug }) => `docs/${slug}/`),
    ...releases.map(({ tag }) => `changelog/${tag}/`)].map(path => ({ url: canonical(path) }))
}
