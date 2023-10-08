import { md, readGuide } from '../../lib/content.mjs'
import { canonical, guides, site } from '../../lib/site.mjs'

export const dynamic = 'force-static'

export async function GET() {
  const docs = await Promise.all(guides.map(async ({ slug }) => {
    const { title, description } = await readGuide(slug)
    return `- [${title}](${canonical(`docs/${slug}/index.md`)}): ${description}`
  }))
  return md(`# ${site.name}\n\n> ${site.description}\n\n## Guides\n\n${docs.join('\n')}`)
}
