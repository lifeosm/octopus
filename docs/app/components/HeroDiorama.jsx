'use client'

import { useEffect, useRef, useState } from 'react'
import { asset } from '../../lib/site.mjs'

function notifyBuddy(text, pose, hop = false) {
  window.dispatchEvent(new CustomEvent('octopus:buddy', { detail: { text, pose, hop } }))
}

function prefersReducedMotion() {
  return typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches
}

export function HeroDiorama() {
  const stageRef = useRef(null)
  const [flyKey, setFlyKey] = useState(0)
  const [booping, setBooping] = useState(false)
  const [chunk, setChunk] = useState(14)

  useEffect(() => {
    const stage = stageRef.current
    if (!stage) return
    const mq = window.matchMedia('(prefers-reduced-motion: reduce)')
    let targetX = 0
    let targetY = 0
    let curX = 0
    let curY = 0
    let raf = 0

    const stopRaf = () => {
      if (raf) {
        cancelAnimationFrame(raf)
        raf = 0
      }
    }

    const tick = () => {
      curX += (targetX - curX) * 0.14
      curY += (targetY - curY) * 0.14
      const settled = Math.abs(targetX - curX) < 0.02 && Math.abs(targetY - curY) < 0.02
      if (settled) {
        curX = targetX
        curY = targetY
      }
      if (!stage.classList.contains('boop')) {
        stage.style.transform = settled && targetX === 0 && targetY === 0
          ? ''
          : `rotateY(${curX.toFixed(2)}deg) rotateX(${curY.toFixed(2)}deg)`
      }
      raf = settled ? 0 : requestAnimationFrame(tick)
    }

    const scheduleTick = () => {
      if (!raf && !mq.matches) {
        raf = requestAnimationFrame(tick)
      }
    }

    const onMove = event => {
      if (mq.matches) return
      const r = stage.getBoundingClientRect()
      targetX = ((event.clientX - r.left) / r.width - 0.5) * 10
      targetY = -((event.clientY - r.top) / r.height - 0.5) * 8
      scheduleTick()
    }
    const onLeave = () => {
      targetX = 0
      targetY = 0
      scheduleTick()
    }
    const onPrefChange = () => {
      if (mq.matches) {
        stopRaf()
        stage.style.transform = ''
      }
    }

    stage.addEventListener('mousemove', onMove)
    stage.addEventListener('mouseleave', onLeave)
    mq.addEventListener('change', onPrefChange)

    let firstTimer = 0
    let interval = 0
    if (!mq.matches) {
      firstTimer = window.setTimeout(() => setFlyKey(k => k + 1), 1200)
      interval = window.setInterval(() => {
        if (!mq.matches && !document.hidden) setFlyKey(k => k + 1)
      }, 6500)
    }

    return () => {
      stopRaf()
      window.clearTimeout(firstTimer)
      window.clearInterval(interval)
      stage.removeEventListener('mousemove', onMove)
      stage.removeEventListener('mouseleave', onLeave)
      mq.removeEventListener('change', onPrefChange)
    }
  }, [])

  const handleBoop = () => {
    setChunk(c => c + 1)
    if (!prefersReducedMotion()) {
      setFlyKey(k => k + 1)
      setBooping(false)
      requestAnimationFrame(() => setBooping(true))
      const stage = stageRef.current
      if (stage) {
        const colors = ['#EE6C4D', '#1B7F79', '#F7C4AD', '#7EE3D6']
        for (let i = 0; i < 10; i++) {
          const s = document.createElement('span')
          s.className = 'sparkle'
          const angle = (Math.PI * 2 * i) / 10 + (Math.random() - 0.5) * 0.4
          const dist = 42 + Math.random() * 32
          s.style.left = '52%'
          s.style.top = '48%'
          s.style.background = colors[i % colors.length]
          s.style.setProperty('--dx', `${Math.cos(angle) * dist}px`)
          s.style.setProperty('--dy', `${Math.sin(angle) * dist - 14}px`)
          stage.appendChild(s)
          setTimeout(() => s.remove(), 780)
        }
      }
    }
    notifyBuddy('Boop! Another encrypted Health card safely tucked into indexit.', 'health', true)
  }

  return (
    <div className="diorama-wrap reveal is-visible">
      <div
        className={`diorama-stage${booping ? ' boop' : ''}`}
        ref={stageRef}
        role="button"
        tabIndex={0}
        onClick={handleBoop}
        onKeyDown={e => { if (e.key === 'Enter' || e.key === ' ') { e.preventDefault(); handleBoop() } }}
        onAnimationEnd={() => setBooping(false)}
        aria-label="Interactive Octopus diorama — click to send a sample health card from iPhone to indexit"
      >
        <div className="diorama-canvas">
          <img
            className="hero-art"
            src={asset('/art/octopus-hero.webp')}
            width={1280}
            height={720}
            alt="The coral Octopus mascot moves a frosted heartbeat card from an iPhone displaying subtle monthly bars into a teal archive box beside a MacBook."
          />
          {flyKey > 0 && <div key={flyKey} className="flying-card fly" aria-hidden="true">♥</div>}
          <div className="float-token t1">
            <div className="token-badge coral" aria-hidden="true">♥</div>
            <div className="token-meta"><strong>8 HealthKit signals</strong><span>Sleep · HRV · Vitals · Weight</span></div>
          </div>
          <div className="float-token t3">
            <div className="token-badge teal" aria-hidden="true">🔒</div>
            <div className="token-meta"><strong>TLS Pinned</strong><span>LAN only</span></div>
          </div>
          <div className="float-token t2">
            <div className="token-badge teal" aria-hidden="true">🗃</div>
            <div className="token-meta"><strong>indexit archive</strong><span>Chunk #{chunk} · LAN OK</span></div>
          </div>
        </div>
        <div className="bridge-bar">
          <span>iPhone · Octopus</span>
          <div className="bridge-track" aria-hidden="true"><div className="bridge-packet" /></div>
          <span>Mac · indexit</span>
        </div>
      </div>
      <p className="diorama-hint">Move cursor to tilt in 3D · Click diorama to send a card</p>
    </div>
  )
}
