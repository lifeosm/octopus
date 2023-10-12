export const site = {
  name: 'Octopus',
  description: 'Choose which Apple Health records to read and bring selected history to indexit on your Mac.',
  repo: 'https://github.com/lifeosm/octopus',
  indexit: 'https://indexit.octolab.org/',
  lifeos: 'https://lifeos.company/',
  lab: 'https://www.octolab.org/',
}

export const base = process.env.BASE_PATH || ''
export const asset = path => `${base}${path}`
const localSite = `http://localhost:3000${base}/`
const origin = new URL(`${(process.env.SITE_URL || localSite).replace(/\/+$/, '')}/`)
export const canonical = path => new URL(path.replace(/^\//, ''), origin).href

export const guides = [
  { slug: 'get-started', label: 'Get started' },
  { slug: 'health-access', label: 'Health access' },
  { slug: 'sync', label: 'Sync with indexit' },
  { slug: 'privacy', label: 'Your data' },
  { slug: 'troubleshooting', label: 'Troubleshooting' },
  { slug: 'support', label: 'Support' },
]
