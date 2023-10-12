import Link from 'next/link'
import { home } from '../lib/home.mjs'
import { asset, canonical, site } from '../lib/site.mjs'
import { HeroDiorama } from './components/HeroDiorama'
import { NightExplorer } from './components/NightExplorer'
import { PhoneScreen } from './components/PhoneScreen'
import { PrivacyBand } from './components/PrivacyBand'
import { TactileWorkbench } from './components/TactileWorkbench'

export const metadata = { alternates: { canonical: canonical('') } }

export default function Home() {
  return (
    <>
      <section
        className="hero"
        aria-labelledby="hero-title"
        data-buddy-pose="welcome"
        data-buddy-msg="Hi! Click the diorama stage to watch a local health card hop from iPhone to Mac."
      >
        <div className="wrap hero-grid">
          <div className="reveal is-visible">
            <div className="eyebrow"><span className="pulse-dot" /> Tactile iPhone Companion · Zero Cloud</div>
            <h1 id="hero-title">Your phone history <em>belongs in your hands.</em></h1>
            <p className="hero-lead">{home.intro}</p>
            <div className="hero-cta">
              <Link className="btn btn-primary" href="/docs/get-started/">Start the 3-step guide <span aria-hidden="true">→</span></Link>
              <a className="btn btn-secondary" href="#workbench">Try interactive workbench <span aria-hidden="true">↓</span></a>
            </div>
            <div className="trust-strip">
              <span><b>●</b> Local Wi-Fi + pinned TLS</span>
              <span><b>●</b> Preview on iPhone first</span>
              <span><b>●</b> JSONL · TSV · Markdown</span>
            </div>
          </div>
          <HeroDiorama />
        </div>
      </section>

      <section
        className="section"
        id="workbench"
        aria-labelledby="workbench-title"
        data-buddy-pose="health"
        data-buddy-msg="Flip the tactile switches! Try turning Sleep off, or hit Export to watch me carry your data across Wi-Fi."
      >
        <div className="wrap">
          <div className="section-head reveal">
            <div className="section-kicker">Interactive Workbench · You hold the switches</div>
            <h2 id="workbench-title">Pick your signals. Watch Octopus carry them home.</h2>
            <p>Toggle metrics and periods just like in the iOS app. Nighttime vitals stay linked to Sleep, iOS 30-day cutoffs show transparently, and simulating an export shows what arrives in <a href={site.indexit}><code>indexit</code></a>.</p>
          </div>
          <TactileWorkbench />
        </div>
      </section>

      <section
        className="section"
        aria-labelledby="night-title"
        data-buddy-pose="explore"
        data-buddy-msg="Drag the night timeline to see how Octopus previews sleep stages and absolute wrist temperature right on iPhone!"
      >
        <div className="wrap">
          <div className="section-head reveal">
            <div className="section-kicker">Preview on iPhone first · No Mac required</div>
            <h2 id="night-title">{home.access.title}</h2>
            <p>{home.access.text}</p>
          </div>
          <NightExplorer />
        </div>
      </section>

      <section
        className="section"
        aria-labelledby="workflow-title"
        data-buddy-pose="welcome"
        data-buddy-msg="Just three calm steps — switch your system theme or click Auto in the header to see dark-mode iPhone screens!"
      >
        <div className="wrap">
          <div className="section-head reveal">
            <div className="section-kicker">Three calm steps · Real iOS interface</div>
            <h2 id="workflow-title">From pocket sensor to permanent local archive.</h2>
            <p>No accounts to register, no subscriptions, and no third-party server ever touching your biometrics.</p>
          </div>
          <div className="steps-grid">
            {home.steps.map((step, index) => (
              <article className="step-card reveal" key={step.title}>
                <div className="step-num">{String(index + 1).padStart(2, '0')}</div>
                <h3>{step.title}</h3>
                <p>{step.text}</p>
                <figure className="phone-frame">
                  <PhoneScreen name={step.screen} alt={step.alt} />
                </figure>
              </article>
            ))}
          </div>
        </div>
      </section>

      <section
        className="section"
        aria-labelledby="ecosystem-title"
        data-buddy-pose="explore"
        data-buddy-msg="Octopus + indexit = your phone data joins Telegram, Notes, Reminders, and Voice Memos on your own Mac!"
      >
        <div className="wrap">
          <div className="eco-box reveal">
            <div>
              <div className="section-kicker" style={{ color: '#8EF0E4' }}>Companion to <a className="eco-link" href={site.indexit}>indexit</a> · Bridge to <a className="eco-link" href={site.lifeos}>LifeOS</a></div>
              <h2 id="ecosystem-title">One friendly octopus for every silo on your phone.</h2>
              <p><strong><a className="eco-link" href={site.indexit}>indexit</a></strong> brings Telegram, Apple Notes, Reminders, Voice Memos, and Apple Health into your Mac terminal and local coding agents. Octopus is the phone-side companion that unlocks what stays trapped on iOS — starting with HealthKit, ready for future <a className="eco-link" href={site.lifeos}>LifeOS</a> workflows.</p>
              <div className="eco-actions">
                <Link className="btn btn-primary" href="/docs/sync/">Read the indexit sync guide <span aria-hidden="true">→</span></Link>
                <a className="btn btn-eco-ghost" href={asset('/llms.txt')}>Inspect /llms.txt</a>
              </div>
            </div>
            <div className="eco-nodes">
              <div className="eco-node">
                <div><strong>Octopus on iPhone</strong><span>Inspect HealthKit coverage, sleep stages, vitals &amp; local queue</span></div>
                <span className="eco-chip">LIVE · v0.0.1</span>
              </div>
              <div className="eco-node">
                <div><strong>indexit on Mac</strong><span>Telegram · Notes · Reminders · Voice Memos · Apple Health</span></div>
                <span className="eco-chip">JSONL · TSV · MD</span>
              </div>
              <div className="eco-node">
                <div><strong>AI Agents &amp; Future LifeOS</strong><span>Bundled coding agent skills, <code>/llms.txt</code>, personal queries under your control</span></div>
                <span className="eco-chip future">YOUR RULES</span>
              </div>
            </div>
          </div>
        </div>
      </section>

      <section
        className="section"
        style={{ paddingTop: '16px' }}
        aria-labelledby="boundary-title"
        data-buddy-pose="privacy"
        data-buddy-msg="Click my shield mascot! You can pause, disconnect, or revoke any pairing without losing your Mac archive."
      >
        <div className="wrap">
          <PrivacyBand title={home.sharing.title} text={home.sharing.text} />
        </div>
      </section>
    </>
  )
}
