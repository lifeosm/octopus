import Link from 'next/link'
import '@fontsource-variable/archivo'
import '@fontsource-variable/jetbrains-mono'
import { asset, canonical, site } from '../lib/site.mjs'
import './styles.css'

export const metadata = {
  metadataBase: new URL(canonical('')),
  title: { default: 'Octopus · Your health history is yours', template: '%s · Octopus' },
  description: site.description,
  openGraph: {
    siteName: site.name,
    type: 'website',
    images: [{ url: canonical('thumb.png'), width: 1200, height: 630, alt: 'Octopus, the Apple Health companion for iPhone' }],
  },
  twitter: { card: 'summary_large_image' },
}

export default function Root({ children }) {
  return (
    <html lang="en">
      <body>
        <a className="skip" href="#main">Skip to content</a>
        <header className="topbar">
          <div className="wrap top-inner">
            <Link className="brand" href="/" aria-label="Octopus home">
              <img src={asset('/icon.png')} width="34" height="34" alt="" />
              Octopus
            </Link>
            <nav aria-label="Primary">
              <Link href="/docs/">Guide</Link>
              <Link href="/changelog/">Releases</Link>
              <Link href="/docs/privacy/">Your data</Link>
              <a href={site.repo}>GitHub <span aria-hidden="true">↗</span></a>
            </nav>
          </div>
        </header>
        <main id="main">{children}</main>
        <footer className="footer">
          <div className="wrap footer-inner">
            <div><strong>Octopus</strong><p>An iPhone app for LifeOS from <a href={site.lab}>OctoLab</a>.</p></div>
            <nav aria-label="Resources">
              <Link href="/docs/support/">Support</Link>
              <a href={site.indexit}>indexit</a>
              <a href={asset('/index.md')}>Markdown</a>
              <a href={asset('/llms.txt')}>For agents</a>
            </nav>
          </div>
        </footer>
      </body>
    </html>
  )
}
