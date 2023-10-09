import Image from 'next/image'
import Link from 'next/link'
import { home } from '../lib/home.mjs'
import { asset, canonical } from '../lib/site.mjs'

export const metadata = { alternates: { canonical: canonical('') } }

const glyphs = {
  sliders: <><path d="M4 7h16M4 17h16"/><circle cx="9" cy="7" r="2.5"/><circle cx="15" cy="17" r="2.5"/></>,
  calendar: <><rect x="4" y="6" width="16" height="14" rx="3"/><path d="M4 10h16M9 4v4m6-4v4m-6 7h1m4 0h1"/></>,
  connection: <><rect x="3" y="5" width="6" height="14" rx="2"/><path d="M12 12h8m-3-3 3 3-3 3"/></>,
}

function Glyph({ name }) {
  return <svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" strokeWidth="1.65" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">{glyphs[name]}</svg>
}

function PhoneScreen({ name, alt, sizes }) {
  return (
    <picture>
      <source media="(prefers-color-scheme: dark)" srcSet={asset(`/art/${name}-dark.webp`)} />
      <Image src={asset(`/art/${name}.webp`)} width={720} height={1565} sizes={sizes} alt={alt} />
    </picture>
  )
}

export default function Home() {
  return (
    <>
      <section className="wrap hero" aria-labelledby="hero-title">
        <div className="hero-copy">
          <p className="kicker"><span /> Apple Health companion</p>
          <h1 id="hero-title">Your health history <em>is yours.</em></h1>
          <p className="intro">{home.intro}</p>
          <div className="hero-links">
            <Link className="button" href="/docs/get-started/">Get started <span aria-hidden="true">→</span></Link>
            <Link className="inline-link" href="/docs/privacy/">Where your data goes <span aria-hidden="true">↗</span></Link>
          </div>
        </div>
        <figure className="hero-art">
          <Image src={asset('/art/octopus-hero.webp')} width={1280} height={854} sizes="(max-width: 760px) 94vw, 55vw" preload alt="The coral Octopus mascot transfers a health card from an iPhone into a folder beside a Mac." />
          <figcaption><span className="path-dot" /> iPhone <span aria-hidden="true">→</span> indexit on Mac</figcaption>
        </figure>
      </section>
      <section className="workflow wrap" aria-labelledby="workflow-title">
        <h2 id="workflow-title">From a record to your own archive.</h2>
        <div className="steps">
          {home.steps.map(step => (
            <article className={`step ${step.icon}`} key={step.title}>
              <span className="step-icon"><Glyph name={step.icon} /></span>
              <h3>{step.title}</h3>
              <p>{step.text}</p>
              <figure className="step-screen">
                <PhoneScreen name={step.screen} alt={step.alt} sizes="218px" />
              </figure>
            </article>
          ))}
        </div>
      </section>
      <section className="wrap example" aria-labelledby="example-title">
        <figure className="screen-preview">
          <PhoneScreen name="history-coverage" sizes="(max-width: 760px) 240px, 278px" alt="Octopus shows an example history range, available weight and sleep, and an iOS access limit." />
          <figcaption>Octopus with example data</figcaption>
        </figure>
        <div className="example-copy">
          <h2 id="example-title">{home.access.title}</h2>
          <p>{home.access.text}</p>
          <Link className="inline-link" href="/docs/health-access/">Understand Health access <span aria-hidden="true">→</span></Link>
        </div>
      </section>
      <section className="wrap boundary" aria-labelledby="boundary-title">
        <div className="boundary-inner">
          <Image className="boundary-art" src={asset('/art/octopus-privacy.webp')} width={384} height={384} sizes="(max-width: 760px) 100px, 132px" alt="" />
          <div className="boundary-copy">
            <h2 id="boundary-title">{home.sharing.title}</h2>
            <p>{home.sharing.text}</p>
          </div>
          <Link className="button secondary" href="/docs/sync/">Read the sync guide <span aria-hidden="true">→</span></Link>
        </div>
      </section>
    </>
  )
}
