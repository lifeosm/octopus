import Link from 'next/link'
import { canonical } from '../../lib/site.mjs'
import { releasesTitle, releasesDescription, readReleases } from '../../lib/releases.mjs'

export const metadata = { title: releasesTitle, description: releasesDescription, alternates: { canonical: canonical('changelog/') } }

export default async function Changelog() {
  const releases = await readReleases()
  return (
    <div className="wrap doc-shell">
      <nav className="doc-menu" aria-label="Release history">
        <Link aria-current="page" href="/changelog/">All releases</Link>
        {releases.map(({ tag, path }) => <Link key={tag} href={`/${path}`}>{tag}</Link>)}
      </nav>
      <article className="prose">
        <h1>{releasesTitle}</h1>
        <p className="doc-lede">{releasesDescription}</p>
        {releases.map(({ tag, path, title, description }) => (
          <section className="release-entry" key={tag}>
            <h2><Link href={`/${path}`}>{title}</Link></h2>
            <p>{description}</p>
          </section>
        ))}
        <div className="doc-end"><a href="./index.md">Markdown</a><a href="./index.json">JSON</a></div>
      </article>
    </div>
  )
}
