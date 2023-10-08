import { pageRecord } from '../../../lib/content.mjs'
import { readReleases, releasesTitle, releasesDescription } from '../../../lib/releases.mjs'

export const dynamic = 'force-static'

export async function GET() {
  const releases = await readReleases()
  return Response.json({
    ...pageRecord('changelog/', releasesTitle, releasesDescription),
    releases: releases.map(({ tag, title, description, path }) => ({ tag, ...pageRecord(path, title, description) })),
  })
}
