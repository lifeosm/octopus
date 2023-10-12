import Link from 'next/link'
import { asset, guides } from '../../lib/site.mjs'

export function DocSidebar({ current, releases = [] }) {
  return (
    <aside className="docs-rail" aria-label="Documentation navigation">
      <div className="rail-title">Field Manual</div>
      {guides.map((guide, index) => (
        <Link
          key={guide.slug}
          className="rail-link"
          aria-current={current === guide.slug ? 'page' : undefined}
          href={`/docs/${guide.slug}/`}
        >
          <span>{guide.label}</span>
          <span className="rail-num">{String(index + 1).padStart(2, '0')}</span>
        </Link>
      ))}
      <div className="rail-title">Releases &amp; Agents</div>
      <Link
        className="rail-link"
        aria-current={current === 'changelog' ? 'page' : undefined}
        href="/changelog/"
      >
        <span>All releases</span>
        <span className="rail-num">LOG</span>
      </Link>
      {releases.map(({ tag, path }) => (
        <Link
          key={tag}
          className="rail-link"
          aria-current={current === tag ? 'page' : undefined}
          href={`/${path}`}
        >
          <span>{tag}</span>
          <span className="rail-num">TAG</span>
        </Link>
      ))}
      <a className="rail-link" href={asset('/llms.txt')}>
        <span>/llms.txt</span>
        <span className="rail-num">AI</span>
      </a>
    </aside>
  )
}
