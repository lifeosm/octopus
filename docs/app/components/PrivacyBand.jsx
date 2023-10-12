'use client'

import Link from 'next/link'
import { useState } from 'react'
import { asset } from '../../lib/site.mjs'

export function PrivacyBand({ title, text }) {
  const [wiggling, setWiggling] = useState(false)

  const handleWiggle = () => {
    setWiggling(false)
    requestAnimationFrame(() => setWiggling(true))
    window.dispatchEvent(new CustomEvent('octopus:buddy', {
      detail: {
        text: 'Shield checked! Your pairing stays strictly on your local Wi-Fi.',
        pose: 'privacy',
        hop: true,
      },
    }))
  }

  return (
    <div className="privacy-band reveal">
      <button
        type="button"
        className={`privacy-mascot${wiggling ? ' wiggle' : ''}`}
        onClick={handleWiggle}
        onAnimationEnd={() => setWiggling(false)}
        aria-label="Octopus holding teal keyhole privacy shield — click to animate"
        title="Click to test the privacy shield"
      >
        <img src={asset('/art/octopus-privacy.webp')} width={136} height={136} alt="" />
      </button>
      <div>
        <h2 id="boundary-title" style={{ fontFamily: 'var(--serif)', fontSize: '29px', marginBottom: '8px' }}>{title}</h2>
        <p>{text}</p>
      </div>
      <Link className="btn btn-teal" href="/docs/privacy/">Read privacy boundary →</Link>
    </div>
  )
}
