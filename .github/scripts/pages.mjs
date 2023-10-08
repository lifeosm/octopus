import { readFileSync } from 'node:fs'

const settings = JSON.parse(readFileSync(new URL('../settings.json', import.meta.url), 'utf8')).pages
const site = new URL(`https://${settings.cname}/`)
const [command, baseURL] = process.argv.slice(2)

if (command === 'site-env') {
  console.log(`SITE_URL=${site.href}`)
  console.log(`BASE_PATH=${site.pathname.replace(/\/$/, '')}`)
} else if (command === 'check') {
  const slug = process.env.GITHUB_REPOSITORY
  const token = process.env.GH_TOKEN
  if (!slug || !token || !baseURL) throw new Error('Pages check requires a repository, token and deployment URL')
  const response = await fetch(`${process.env.GITHUB_API_URL || 'https://api.github.com'}/repos/${slug}/pages`, {
    headers: { Authorization: `Bearer ${token}`, Accept: 'application/vnd.github+json' },
    signal: AbortSignal.timeout(15000),
  })
  if (!response.ok) throw new Error(`GitHub Pages settings lookup failed with HTTP ${response.status}`)
  const pages = await response.json()
  for (const [key, value] of Object.entries(settings)) {
    if (pages[key] !== value) throw new Error(`GitHub Pages ${key} is ${pages[key]}; .github/settings.json expects ${value}`)
  }
  if (pages.https_certificate && pages.https_certificate.state !== 'approved') {
    throw new Error(`GitHub Pages certificate is ${pages.https_certificate.state}`)
  }
  if (new URL(baseURL).href !== site.href || pages.html_url !== site.href) {
    throw new Error(`GitHub Pages base URL differs from ${site.href}. Check the custom domain and Enforce HTTPS.`)
  }
  console.log(`GitHub Pages serves ${site.href} with HTTPS enforced`)
} else {
  throw new Error('Usage: pages.mjs site-env | check <base-url>')
}
