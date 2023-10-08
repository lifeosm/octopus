import Link from 'next/link'
import { importPage } from 'nextra/pages'
import { notFound } from 'next/navigation'
import { paths, readGuide } from '../../../lib/content.mjs'
import { canonical, guides } from '../../../lib/site.mjs'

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
  const { default: Body, metadata } = await importPage(['docs', slug])
  const next = guides[current + 1]
  return (
    <div className="doc-shell wrap">
      <nav className="doc-menu" aria-label="Guide">
        {guides.map(guide => <Link aria-current={guide.slug === slug ? 'page' : undefined} key={guide.slug} href={`/docs/${guide.slug}/`}>{guide.label}</Link>)}
      </nav>
      <article className="prose">
        <h1>{metadata.title}</h1>
        <p className="doc-lede">{metadata.description}</p>
        <Body />
        <div className="doc-end">
          <a href="./index.md">Markdown</a>
          <a href="./index.json">JSON</a>
          {next && <Link className="doc-next" href={`/docs/${next.slug}/`}>{next.label} →</Link>}
        </div>
      </article>
    </div>
  )
}
