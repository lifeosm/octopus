import Image from 'next/image'
import Link from 'next/link'
import { importPage } from 'nextra/pages'
import { asset, canonical } from '../../../lib/site.mjs'
import { readRelease, releasePaths } from '../../../lib/releases.mjs'

export const dynamicParams = false
export const generateStaticParams = releasePaths

export async function generateMetadata({ params }) {
  const { tag } = await params
  const { title, description, path, cover } = await readRelease(tag)
  return {
    title, description, alternates: { canonical: canonical(path) },
    ...(cover ? { openGraph: { title, description, images: [{ url: canonical(cover), width: 1200, height: 630 }] } } : {}),
  }
}

export default async function ReleaseNote({ params }) {
  const { tag } = await params
  const { default: Body } = await importPage(['changelog', tag])
  const { cover } = await readRelease(tag)
  return (
    <div className="wrap doc-shell">
      <nav className="doc-menu" aria-label="Release history">
        <Link href="/changelog/">All releases</Link>
        <Link aria-current="page" href={`/changelog/${tag}/`}>{tag}</Link>
      </nav>
      <article className="prose">
        {cover && <Image className="release-cover" src={asset(`/${cover}`)} width={1200} height={630} sizes="(max-width: 760px) 94vw, 740px" alt="" />}
        <Body />
        <div className="doc-end"><a href="./index.md">Markdown</a><a href="./index.json">JSON</a></div>
      </article>
    </div>
  )
}
