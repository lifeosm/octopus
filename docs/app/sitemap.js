import { canonical, guides } from '../lib/site.mjs'

export const dynamic = 'force-static'

export default function sitemap() {
  return [canonical(''), canonical('docs/'), ...guides.map(({ slug }) => canonical(`docs/${slug}/`))].map(url => ({ url }))
}
