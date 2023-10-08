import { md, readGuide } from '../../../lib/content.mjs'
import { canonical, guides } from '../../../lib/site.mjs'

export const dynamic = 'force-static'

export async function GET() {
  const pages = await Promise.all(guides.map(async ({ slug }) => {
    const { title, description } = await readGuide(slug)
    return `- [${title}](${canonical(`docs/${slug}/index.md`)}) · ${description}`
  }))
  return md(`# Guide\n\n${pages.join('\n')}`)
}
