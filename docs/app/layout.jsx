import '@fontsource-variable/fraunces'
import '@fontsource-variable/fraunces/wght-italic.css'
import '@fontsource-variable/plus-jakarta-sans'
import '@fontsource-variable/jetbrains-mono'
import { canonical, site } from '../lib/site.mjs'
import { SiteChrome } from './components/SiteChrome'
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

const themeBootScript = `try{var t=localStorage.getItem('octopus-theme');if(t==='light'||t==='dark'){document.documentElement.dataset.theme=t;}}catch(e){}`

export default function Root({ children }) {
  return (
    <html lang="en" suppressHydrationWarning>
      <head>
        <script dangerouslySetInnerHTML={{ __html: themeBootScript }} />
      </head>
      <body>
        <SiteChrome>{children}</SiteChrome>
      </body>
    </html>
  )
}
