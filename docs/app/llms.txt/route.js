import { readReleases } from '../../lib/releases.mjs'
import { md, readGuide } from '../../lib/content.mjs'
import { canonical, guides, site } from '../../lib/site.mjs'

export const dynamic = 'force-static'

export async function GET() {
  const docs = await Promise.all(guides.map(async ({ slug }) => {
    const { title, description } = await readGuide(slug)
    return `- [${title}](${canonical(`docs/${slug}/index.md`)}): ${description}`
  }))
  const releases = (await readReleases()).map(({ title, path }) => `- [${title}](${canonical(`${path}index.md`)})`)
  return md(`# ${site.name}\n\n> ${site.description}\n\n## Guides\n\n${docs.join('\n')}\n\n## Release history\n\n- [All releases](${canonical('changelog/index.md')})\n${releases.join('\n')}`)
}
