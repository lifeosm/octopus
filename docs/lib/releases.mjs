import { access, readdir } from 'node:fs/promises'
import { join } from 'node:path'
import { readContent } from './content.mjs'

const stableTag = /^v(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)\.(?:0|[1-9][0-9]*)$/

export const releasesTitle = 'Release history'
export const releasesDescription = 'Source releases of Octopus for iPhone.'

export async function releasePaths() {
  const files = await readdir(join(process.cwd(), 'content', 'changelog'))
  return files.filter(file => file.endsWith('.md'))
    .map(file => file.slice(0, -3)).filter(tag => stableTag.test(tag))
    .sort((first, second) => second.localeCompare(first, 'en', { numeric: true }))
    .map(tag => ({ tag }))
}

export async function readRelease(tag) {
  if (!stableTag.test(tag)) throw new Error('Unknown Octopus release')
  const note = await readContent('changelog', tag, 'md')
  const heading = `# ${note.title}`
  if (!note.title.startsWith(`${tag} — `) || !note.body.startsWith(`${heading}\n`)) {
    throw new Error(`The note for ${tag} needs a matching release title`)
  }
  const cover = `art/releases/${tag}.png`
  const hasCover = await access(join(process.cwd(), 'public', cover)).then(() => true, error => {
    if (error.code === 'ENOENT') return false
    throw error
  })
  return { ...note, tag, path: `changelog/${tag}/`, cover: hasCover ? cover : null }
}

export async function readReleases() {
  return Promise.all((await releasePaths()).map(({ tag }) => readRelease(tag)))
}
