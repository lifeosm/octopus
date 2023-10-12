import Link from 'next/link'
import { importPage } from 'nextra/pages'
import { notFound } from 'next/navigation'
import { pageRecord, paths, readGuide } from '../../../lib/content.mjs'
import { readReleases } from '../../../lib/releases.mjs'
import { canonical, guides } from '../../../lib/site.mjs'
import { DocSidebar } from '../../components/DocSidebar'
import { DocTwinBar, ProseEnhancer } from '../../components/DocTwinBar'

export const dynamicParams = false
export const generateStaticParams = paths

export async function generateMetadata({ params }) {
  const { slug } = await params
  const { title, description } = await readGuide(slug)
  return { title, description, alternates: { canonical: canonical(`docs/${slug}/`) } }
}

export default async function Guide({ params }) {
  const { slug } = await params
  const current = guides.findIndex(guide => guide.slug === slug)
  if (current < 0) notFound()
  const [{ default: Body, metadata }, guideData, releases] = await Promise.all([
    importPage(['docs', slug]),
    readGuide(slug),
    readReleases(),
  ])
  const prev = guides[current - 1]
  const next = guides[current + 1]
  const mdText = `# ${guideData.title}\n\n${guideData.description}\n\n${guideData.body}`
  const jsonText = JSON.stringify(pageRecord(`docs/${slug}/`, guideData.title, guideData.description), null, 2)

  return (
    <div className="wrap docs-shell">
      <DocSidebar current={slug} releases={releases} />
      <article className="doc-paper prose">
        <DocTwinBar mdText={mdText} jsonText={jsonText} />
        <h1>{metadata.title}</h1>
        <p className="doc-lede">{metadata.description}</p>
        <Body />
        <ProseEnhancer />
        <div className="doc-end">
          <div className="doc-end-links">
            <a href="./index.md">Markdown</a>
            <a href="./index.json">JSON</a>
            {prev && <Link href={`/docs/${prev.slug}/`}>← {prev.label}</Link>}
          </div>
          {next
            ? <Link className="btn btn-primary" href={`/docs/${next.slug}/`}>{next.label} <span aria-hidden="true">→</span></Link>
            : <Link className="btn btn-teal" href="/changelog/">Release history <span aria-hidden="true">→</span></Link>}
        </div>
      </article>
    </div>
  )
}
