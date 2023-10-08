import { md, paths, readGuide } from '../../../../lib/content.mjs'

export const dynamic = 'force-static'
export const generateStaticParams = paths

export async function GET(_, { params }) {
  const { slug } = await params
  const { title, description, body } = await readGuide(slug)
  return md(`# ${title}\n\n${description}\n\n${body}`)
}
