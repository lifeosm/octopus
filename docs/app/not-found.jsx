import Link from 'next/link'

export default function NotFound() {
  return <section className="wrap prose" style={{ paddingBlock: '5rem' }}><h1>Page not found</h1><p><Link href="/docs/get-started/">Open the Octopus guide</Link></p></section>
}
