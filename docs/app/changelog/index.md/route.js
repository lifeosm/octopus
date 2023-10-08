import { md } from '../../../lib/content.mjs'
import { canonical } from '../../../lib/site.mjs'
import { readReleases, releasesTitle, releasesDescription } from '../../../lib/releases.mjs'

export const dynamic = 'force-static'

export async function GET() {
  const releases = await readReleases()
  const links = releases.map(({ path, title, description }) => `- [${title}](${canonical(`${path}index.md`)}) · ${description}`)
  return md(`# ${releasesTitle}\n\n${releasesDescription}\n\n${links.join('\n')}`)
}
