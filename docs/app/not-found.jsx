import Link from 'next/link'
import { asset } from '../lib/site.mjs'

export default function NotFound() {
  return (
    <section className="wrap" style={{ paddingBlock: '4.5rem' }}>
      <div className="doc-paper prose" style={{ textAlign: 'center', maxWidth: '640px', marginInline: 'auto' }}>
        <img
          src={asset('/art/octopus-welcome.webp')}
          width={140}
          height={140}
          alt=""
          style={{ margin: '0 auto 16px', display: 'block' }}
        />
        <h1>Page not found</h1>
        <p className="doc-lede">That page drifted out of the reef. Head back to the overview or open the guide.</p>
        <div style={{ display: 'flex', justifyContent: 'center', gap: '12px', flexWrap: 'wrap' }}>
          <Link className="btn btn-primary" href="/">Go to Overview</Link>
          <Link className="btn btn-secondary" href="/docs/get-started/">Open the Octopus guide</Link>
        </div>
      </div>
    </section>
  )
}
