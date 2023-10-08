import { pageRecord, paths, readGuide } from '../../../../lib/content.mjs'

export const dynamic = 'force-static'
export const generateStaticParams = paths

export async function GET(_, { params }) {
  const { slug } = await params
  const { title, description } = await readGuide(slug)
  return Response.json(pageRecord(`docs/${slug}/`, title, description))
}
