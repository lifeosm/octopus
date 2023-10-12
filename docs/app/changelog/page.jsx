import Link from 'next/link'
import { pageRecord } from '../../lib/content.mjs'
import { readReleases, releasesDescription, releasesTitle } from '../../lib/releases.mjs'
import { canonical } from '../../lib/site.mjs'
import { DocSidebar } from '../components/DocSidebar'
import { DocTwinBar } from '../components/DocTwinBar'

export const metadata = {
  title: releasesTitle,
  description: releasesDescription,
  alternates: { canonical: canonical('changelog/') },
}

export default async function Changelog() {
  const releases = await readReleases()
  const mdText = `# ${releasesTitle}\n\n${releasesDescription}\n\n${releases.map(({ path, title, description }) => `- [${title}](${canonical(`${path}index.md`)}) · ${description}`).join('\n')}`
  const jsonText = JSON.stringify({
    ...pageRecord('changelog/', releasesTitle, releasesDescription),
    releases: releases.map(({ tag, title, path }) => ({ tag, title, url: canonical(path) })),
  }, null, 2)

  return (
    <div className="wrap docs-shell">
      <DocSidebar current="changelog" releases={releases} />
      <article className="doc-paper prose">
        <DocTwinBar mdText={mdText} jsonText={jsonText} />
        <h1>{releasesTitle}</h1>
        <p className="doc-lede">{releasesDescription}</p>
        {releases.map(({ tag, path, title, description }) => (
          <section className="release-entry" key={tag}>
            <span className="release-tag">{tag} · Source release</span>
            <h2><Link href={`/${path}`}>{title}</Link></h2>
            <p>{description}</p>
          </section>
        ))}
        <div className="doc-end">
          <div className="doc-end-links">
            <a href="./index.md">Markdown</a>
            <a href="./index.json">JSON</a>
          </div>
          <Link className="btn btn-secondary" href="/docs/get-started/">Read the guide <span aria-hidden="true">→</span></Link>
        </div>
      </article>
    </div>
  )
}
