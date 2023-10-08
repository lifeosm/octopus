import { md } from '../../lib/content.mjs'
import { home } from '../../lib/home.mjs'
import { canonical } from '../../lib/site.mjs'

export const dynamic = 'force-static'

export function GET() {
  const steps = home.steps.map(({ title, text }) => `## ${title}\n\n${text}`).join('\n\n')
  const control = [home.access, home.sharing].map(({ title, text }) => `## ${title}\n\n${text}`).join('\n\n')
  return md(`# ${home.title}\n\n${home.intro}\n\n${steps}\n\n${control}\n\n[Get started](${canonical('docs/get-started/')})\n`)
}
