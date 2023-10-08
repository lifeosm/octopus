import { pageRecord } from '../../../../lib/content.mjs'
import { readRelease, releasePaths } from '../../../../lib/releases.mjs'

export const dynamic = 'force-static'
export const generateStaticParams = releasePaths

export async function GET(_, { params }) {
  const { tag } = await params
  const { path, title, description } = await readRelease(tag)
  return Response.json({ ...pageRecord(path, title, description), tag })
}
