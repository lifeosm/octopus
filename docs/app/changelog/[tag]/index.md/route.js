import { md } from '../../../../lib/content.mjs'
import { readRelease, releasePaths } from '../../../../lib/releases.mjs'

export const dynamic = 'force-static'
export const generateStaticParams = releasePaths

export async function GET(_, { params }) {
  const { tag } = await params
  return md((await readRelease(tag)).body)
}
