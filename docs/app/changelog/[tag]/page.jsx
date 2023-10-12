import Image from 'next/image'
import Link from 'next/link'
import { importPage } from 'nextra/pages'
import { pageRecord } from '../../../lib/content.mjs'
import { readRelease, readReleases, releasePaths } from '../../../lib/releases.mjs'
import { asset, canonical } from '../../../lib/site.mjs'
import { DocSidebar } from '../../components/DocSidebar'
import { DocTwinBar, ProseEnhancer } from '../../components/DocTwinBar'

export const dynamicParams = false
export const generateStaticParams = releasePaths

export async function generateMetadata({ params }) {
  const { tag } = await params
  const { title, description, path, cover } = await readRelease(tag)
  return {
    title,
    description,
    alternates: { canonical: canonical(path) },
    ...(cover ? { openGraph: { title, description, images: [{ url: canonical(cover), width: 1200, height: 630 }] } } : {}),
  }
}

export default async function ReleaseNote({ params }) {
  const { tag } = await params
  const [{ default: Body }, release, releases] = await Promise.all([
    importPage(['changelog', tag]),
    readRelease(tag),
    readReleases(),
  ])
  const jsonText = JSON.stringify(pageRecord(release.path, release.title, release.description), null, 2)

  return (
    <div className="wrap docs-shell">
      <DocSidebar current={tag} releases={releases} />
      <article className="doc-paper prose">
        <DocTwinBar mdText={release.body} jsonText={jsonText} />
        <span className="release-tag">{tag} · Source release</span>
        {release.cover && (
          <Image
            className="release-cover"
            src={asset(`/${release.cover}`)}
            width={1200}
            height={630}
            sizes="(max-width: 760px) 94vw, 740px"
            alt=""
          />
        )}
        <Body />
        <ProseEnhancer />
        <div className="doc-end">
          <div className="doc-end-links">
            <a href="./index.md">Markdown</a>
            <a href="./index.json">JSON</a>
          </div>
          <Link className="btn btn-secondary" href="/changelog/">← All releases</Link>
        </div>
      </article>
    </div>
  )
}
