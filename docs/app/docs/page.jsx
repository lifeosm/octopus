import Link from 'next/link'
import { canonical, guides } from '../../lib/site.mjs'
import { readGuide } from '../../lib/content.mjs'

export const metadata = { title: 'Guide', alternates: { canonical: canonical('docs/') } }

export default async function DocsHome() {
  const pages = await Promise.all(guides.map(async guide => ({ ...guide, ...await readGuide(guide.slug) })))
  return (
    <div className="wrap doc-shell">
      <nav className="doc-menu" aria-label="Guide">
        {guides.map(({ slug, label }) => <Link key={slug} href={`/docs/${slug}/`}>{label}</Link>)}
      </nav>
      <article className="prose">
        <h1>Guide</h1>
        <p className="doc-lede">Read your Health history, choose the records to bring across, and keep control of the connection.</p>
        <ul>{pages.map(({ slug, title, description }) => <li key={slug}><Link href={`/docs/${slug}/`}>{title}</Link> · {description}</li>)}</ul>
        <div className="doc-end"><a href="./index.md">Markdown</a><a href="./index.json">JSON</a></div>
      </article>
    </div>
  )
}
