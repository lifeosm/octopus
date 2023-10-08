import { pageRecord } from '../../lib/content.mjs'
import { home } from '../../lib/home.mjs'

export const dynamic = 'force-static'

export function GET() {
  return Response.json(pageRecord('', home.title, home.intro))
}
