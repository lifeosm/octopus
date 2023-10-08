import { pageRecord } from '../../../lib/content.mjs'

export const dynamic = 'force-static'

export function GET() {
  return Response.json(pageRecord('docs/', 'Guide', 'Get started with Octopus and manage Apple Health history.'))
}
