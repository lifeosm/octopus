import nextra from 'nextra'

const staticExport = process.env.TARGET === 'static'
const basePath = process.env.BASE_PATH || ''
if (staticExport && !process.env.SITE_URL) {
  throw new Error('SITE_URL is required for the static export')
}

export default nextra({})({
  agentRules: false,
  experimental: { agentUpgrade: false },
  devIndicators: false,
  basePath,
  trailingSlash: true,
  env: { BASE_PATH: basePath },
  ...(staticExport ? { output: 'export', distDir: 'dist', images: { unoptimized: true } } : {}),
})
