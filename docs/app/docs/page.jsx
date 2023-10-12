import Link from 'next/link'
import { pageRecord, readGuide } from '../../lib/content.mjs'
import { readReleases } from '../../lib/releases.mjs'
import { canonical, guides } from '../../lib/site.mjs'
import { DocSidebar } from '../components/DocSidebar'
import { DocTwinBar } from '../components/DocTwinBar'

export const metadata = { title: 'Guide', alternates: { canonical: canonical('docs/') } }

export default async function DocsHome() {
  const [pages, releases] = await Promise.all([
    Promise.all(guides.map(async guide => ({ ...guide, ...await readGuide(guide.slug) }))),
    readReleases(),
  ])
  const lede = 'Read your Health history, choose the records to bring across, and keep control of the connection.'
  const mdText = `# Guide\n\n${lede}\n\n${pages.map(({ slug, title, description }) => `- [${title}](${canonical(`docs/${slug}/index.md`)}) · ${description}`).join('\n')}`
  const jsonText = JSON.stringify(pageRecord('docs/', 'Guide', lede), null, 2)

  return (
    <div className="wrap docs-shell">
      <DocSidebar releases={releases} />
      <article className="doc-paper prose">
        <DocTwinBar mdText={mdText} jsonText={jsonText} />
        <h1>Guide</h1>
        <p className="doc-lede">{lede}</p>
        <ul className="guide-cards">
          {pages.map(({ slug, title, description }) => (
            <li key={slug}>
              <Link className="guide-card" href={`/docs/${slug}/`}>
                <strong>{title}</strong>
                <span>{description}</span>
              </Link>
            </li>
          ))}
        </ul>
        <div className="doc-end">
          <div className="doc-end-links">
            <a href="./index.md">Markdown</a>
            <a href="./index.json">JSON</a>
          </div>
          <Link className="btn btn-primary" href="/docs/get-started/">Get started <span aria-hidden="true">→</span></Link>
        </div>
      </article>
    </div>
  )
}
