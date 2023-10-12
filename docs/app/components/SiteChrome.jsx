'use client'

import Link from 'next/link'
import { usePathname } from 'next/navigation'
import { useEffect, useLayoutEffect, useRef, useState } from 'react'
import { asset, site } from '../../lib/site.mjs'
import { ThemeProvider, useTheme } from './ThemeContext'

const POSES = {
  welcome: asset('/art/octopus-welcome.webp'),
  health: asset('/art/octopus-health.webp'),
  explore: asset('/art/octopus-explore.webp'),
  privacy: asset('/art/octopus-privacy.webp'),
}

const TIPS = [
  { pose: 'welcome', text: 'Hi! Your Apple Health history belongs on your desk, never in a stranger’s cloud.' },
  { pose: 'health', text: 'Nighttime vitals follow Sleep automatically — one tap keeps them aligned.' },
  { pose: 'explore', text: 'Spot an iOS 30-day limit? Choose “All Recorded Data” once so every period works later.' },
  { pose: 'privacy', text: 'Every sync pins your Mac’s TLS certificate from a 5-minute QR. Zero cloud hops.' },
]

function prefersReducedMotion() {
  return typeof window !== 'undefined' && window.matchMedia('(prefers-reduced-motion: reduce)').matches
}

function routeDefaults(pathname) {
  if (pathname.includes('/docs/health-access')) {
    return { pose: 'health', text: 'Tip: Pick “All Recorded Data” in Apple Health so every Octopus export period works later.' }
  }
  if (pathname.includes('/docs/sync')) {
    return { pose: 'explore', text: 'Copy any indexit command with one click. After pairing once, you can omit --pair.' }
  }
  if (pathname.includes('/docs/privacy') || pathname.includes('/docs/support')) {
    return { pose: 'privacy', text: 'Zero cloud servers. Disconnecting or revoking always preserves your Mac archive.' }
  }
  if (pathname.includes('/docs/troubleshooting')) {
    return { pose: 'explore', text: 'Most history gaps come from iOS’s 30-day permission option — quick to switch in Health.' }
  }
  if (pathname.includes('/docs/')) {
    return { pose: 'welcome', text: 'You can inspect coverage and nights right on your iPhone before pairing a Mac.' }
  }
  if (pathname.includes('/changelog')) {
    return { pose: 'welcome', text: 'Every tagged release publishes HTML, Markdown, and JSON twins.' }
  }
  return { pose: 'welcome', text: 'Hi! Click the diorama or flip any switch below to see how your data stays yours.' }
}

function ThemeToggleButton() {
  const { mode, resolved, cycle } = useTheme()
  const label = mode === 'system'
    ? (resolved === 'dark' ? '◐ Auto' : '◑ Auto')
    : mode === 'dark'
      ? '☾ Dark'
      : '☀ Light'
  const title = mode === 'system'
    ? `Following system theme (${resolved}). Click to override.`
    : `Theme locked to ${mode}. Click to switch.`

  return (
    <button type="button" className="theme-toggle" onClick={cycle} title={title} aria-label={title}>
      <span>{label}</span>
    </button>
  )
}

function LivingOctopus() {
  const pathname = usePathname() || '/'
  const initial = routeDefaults(pathname)
  const [pose, setPose] = useState(initial.pose)
  const [text, setText] = useState(initial.text)
  const [bubbleHidden, setBubbleHidden] = useState(false)
  const [tucked, setTucked] = useState(false)
  const [hopping, setHopping] = useState(false)
  const tipRef = useRef(0)
  const stageRef = useRef(null)

  useEffect(() => {
    try {
      if (localStorage.getItem('octopus-buddy-tucked') === '1') setTucked(true)
    } catch {}
  }, [])

  useEffect(() => {
    const next = routeDefaults(pathname)
    setPose(next.pose)
    setText(next.text)
  }, [pathname])

  const triggerHop = () => {
    if (prefersReducedMotion()) return
    setHopping(false)
    requestAnimationFrame(() => setHopping(true))
    const stage = stageRef.current
    if (!stage) return
    const colors = ['#EE6C4D', '#1B7F79', '#F7C4AD', '#7EE3D6']
    for (let i = 0; i < 7; i++) {
      const s = document.createElement('span')
      s.className = 'sparkle'
      const angle = (Math.PI * 2 * i) / 7 + (Math.random() - 0.5) * 0.4
      const dist = 32 + Math.random() * 24
      s.style.left = '50%'
      s.style.top = '45%'
      s.style.background = colors[i % colors.length]
      s.style.setProperty('--dx', `${Math.cos(angle) * dist}px`)
      s.style.setProperty('--dy', `${Math.sin(angle) * dist - 12}px`)
      stage.appendChild(s)
      setTimeout(() => s.remove(), 780)
    }
  }

  useEffect(() => {
    const onBuddy = event => {
      const { text: msg, pose: nextPose, hop } = event.detail || {}
      if (nextPose && POSES[nextPose]) setPose(nextPose)
      if (msg) setText(msg)
      if (hop) triggerHop()
    }
    window.addEventListener('octopus:buddy', onBuddy)
    return () => window.removeEventListener('octopus:buddy', onBuddy)
  }, [])

  // Gentle cursor lean — disabled when prefers-reduced-motion is enabled
  useEffect(() => {
    const mq = window.matchMedia('(prefers-reduced-motion: reduce)')
    const onMove = event => {
      const el = stageRef.current
      if (!el || mq.matches) return
      const r = el.getBoundingClientRect()
      const dx = Math.max(-1, Math.min(1, (event.clientX - (r.left + r.width / 2)) / 500))
      const dy = Math.max(-1, Math.min(1, (event.clientY - (r.top + r.height / 2)) / 500))
      el.style.transform = `translate(${(dx * 5).toFixed(1)}px, ${(dy * 4).toFixed(1)}px) rotate(${(dx * 5).toFixed(1)}deg)`
    }
    const onPrefChange = () => {
      if (mq.matches && stageRef.current) stageRef.current.style.transform = ''
    }
    window.addEventListener('mousemove', onMove, { passive: true })
    mq.addEventListener('change', onPrefChange)
    return () => {
      window.removeEventListener('mousemove', onMove)
      mq.removeEventListener('change', onPrefChange)
    }
  }, [])

  useEffect(() => {
    const sections = document.querySelectorAll('[data-buddy-pose]')
    if (!sections.length || !('IntersectionObserver' in window)) return
    const io = new IntersectionObserver(entries => {
      entries.forEach(entry => {
        if (entry.isIntersecting) {
          const p = entry.target.dataset.buddyPose
          const m = entry.target.dataset.buddyMsg
          if (p && POSES[p]) setPose(p)
          if (m) setText(m)
        }
      })
    }, { threshold: 0.45 })
    sections.forEach(section => io.observe(section))
    return () => io.disconnect()
  }, [pathname])

  const handleClick = () => {
    if (tucked) {
      setTucked(false)
      try { localStorage.setItem('octopus-buddy-tucked', '0') } catch {}
    }
    setBubbleHidden(false)
    tipRef.current = (tipRef.current + 1) % TIPS.length
    setPose(TIPS[tipRef.current].pose)
    setText(TIPS[tipRef.current].text)
    triggerHop()
  }

  const toggleTuck = () => {
    setTucked(prev => {
      const next = !prev
      try { localStorage.setItem('octopus-buddy-tucked', next ? '1' : '0') } catch {}
      return next
    })
  }

  const showBubble = !tucked && !bubbleHidden

  return (
    <div className={`buddy-wrap${tucked ? ' tucked' : ''}`}>
      {showBubble && (
        <div className="buddy-bubble" role="status" aria-live="polite">
          <button
            type="button"
            className="buddy-close"
            onClick={() => setBubbleHidden(true)}
            aria-label="Hide mascot message"
          >
            ×
          </button>
          <span>{text}</span>
        </div>
      )}
      <button
        type="button"
        className={`buddy-stage${hopping ? ' hop' : ''}`}
        ref={stageRef}
        onClick={handleClick}
        onAnimationEnd={() => setHopping(false)}
        aria-label="Octopus companion — click for a helpful tip"
        title="Click Octopus for a friendly tip"
      >
        <span className="buddy-shadow" aria-hidden="true" />
        <img className="buddy-img" src={POSES[pose]} width={94} height={94} alt="" />
      </button>
      <button type="button" className="buddy-tuck" onClick={toggleTuck}>
        {tucked ? 'show octopus' : 'hide buddy'}
      </button>
    </div>
  )
}

function ChromeInner({ children }) {
  const pathname = usePathname() || '/'
  const barRef = useRef(null)
  const pageRef = useRef(null)
  const scrollPositions = useRef(new Map())
  const returningTo = useRef(null)
  const headerRef = useRef(null)
  const menuRef = useRef(null)
  const [menuOpen, setMenuOpen] = useState(false)

  useEffect(() => {
    setMenuOpen(false)
  }, [pathname])

  useEffect(() => {
    if (!menuOpen) return
    const dismiss = event => {
      if (!headerRef.current?.contains(event.target)) setMenuOpen(false)
    }
    const escape = event => {
      if (event.key === 'Escape') {
        setMenuOpen(false)
        menuRef.current?.focus()
      }
    }
    const desktop = window.matchMedia('(min-width: 981px)')
    const close = () => setMenuOpen(false)
    desktop.addEventListener('change', close)
    document.addEventListener('pointerdown', dismiss)
    document.addEventListener('focusin', dismiss)
    document.addEventListener('keydown', escape)
    return () => {
      desktop.removeEventListener('change', close)
      document.removeEventListener('pointerdown', dismiss)
      document.removeEventListener('focusin', dismiss)
      document.removeEventListener('keydown', escape)
    }
  }, [menuOpen])

  useLayoutEffect(() => {
    const page = pageRef.current
    // Next handles window scrolling. Keep the mobile scroll region in sync with history.
    const currentPath = window.location.pathname
    let scroller = document.documentElement
    const selectScroller = () => {
      scroller = getComputedStyle(page).overflowY === 'auto' ? page : document.documentElement
      if (scroller === page) page.tabIndex = 0
      else page.removeAttribute('tabindex')
    }
    selectScroller()
    // Capture before the router commits the new pathname.
    const onPopState = () => {
      returningTo.current = window.location.pathname
    }
    const restored = returningTo.current === currentPath
      ? scrollPositions.current.get(pathname)
      : undefined
    returningTo.current = null
    if (scroller === page && (restored !== undefined || !window.location.hash)) {
      page.scrollTo({ top: restored ?? 0, behavior: 'instant' })
    }
    const update = () => {
      if (window.location.pathname !== currentPath) return
      if (scroller === page) scrollPositions.current.set(pathname, page.scrollTop)
      const max = scroller.scrollHeight - scroller.clientHeight
      const fraction = max > 0 ? Math.max(0, Math.min(1, scroller.scrollTop / max)) : 0
      if (barRef.current) barRef.current.style.width = `${fraction * 100}%`
    }
    const onResize = () => {
      selectScroller()
      update()
    }
    window.addEventListener('popstate', onPopState, true)
    window.addEventListener('scroll', update, { passive: true })
    page.addEventListener('scroll', update, { passive: true })
    window.addEventListener('resize', onResize)
    update()
    return () => {
      window.removeEventListener('popstate', onPopState, true)
      window.removeEventListener('scroll', update)
      page.removeEventListener('scroll', update)
      window.removeEventListener('resize', onResize)
    }
  }, [pathname])

  useEffect(() => {
    if (prefersReducedMotion()) return
    const nodes = document.querySelectorAll('.reveal')
    if (!nodes.length || !('IntersectionObserver' in window)) return
    const vh = window.innerHeight || 900
    const io = new IntersectionObserver(entries => {
      entries.forEach(entry => {
        if (entry.isIntersecting) {
          entry.target.classList.add('is-visible')
          io.unobserve(entry.target)
        }
      })
    }, { threshold: 0.08 })
    nodes.forEach(node => {
      const rect = node.getBoundingClientRect()
      if (rect.top > vh * 0.96) {
        node.classList.add('will-reveal')
        io.observe(node)
      } else {
        node.classList.remove('will-reveal')
        node.classList.add('is-visible')
      }
    })
    return () => io.disconnect()
  }, [pathname])

  const isHome = pathname === '/' || pathname === ''
  const isDocs = pathname.startsWith('/docs') && !pathname.startsWith('/docs/sync') && !pathname.startsWith('/docs/privacy')
  const isSync = pathname.startsWith('/docs/sync')
  const isPrivacy = pathname.startsWith('/docs/privacy')
  const isReleases = pathname.startsWith('/changelog')

  return (
    <>
      <div className="scroll-progress" ref={barRef} aria-hidden="true" />
      <a className="skip" href="#main">Skip to content</a>
      <header
        ref={headerRef}
        className="site-header"
        onClick={event => {
          if (event.target.closest('a')) setMenuOpen(false)
        }}
      >
        <div className="wrap nav-inner">
          <div className="brand-group">
            <Link className="brand" href="/" aria-label="Octopus home">
              <span className="brand-icon"><img src={asset('/icon.png')} width="40" height="40" alt="" /></span>
              <span className="brand-name">Octopus</span>
            </Link>
            <a className="brand-pill" href={site.lifeos}>for LifeOS</a>
          </div>
          <button
            ref={menuRef}
            className="menu-toggle"
            type="button"
            aria-label="Menu"
            aria-expanded={menuOpen}
            aria-controls="primary-nav"
            onClick={() => setMenuOpen(open => !open)}
          >
            <svg width="24" height="24" viewBox="0 0 24 24" aria-hidden="true">
              <path d={menuOpen ? 'M5 5L19 19M19 5L5 19' : 'M3 5H21M3 12H21M3 19H21'} stroke="currentColor" strokeWidth="2" strokeLinecap="round" />
            </svg>
          </button>
          <nav id="primary-nav" className="nav-links" aria-label="Primary">
            <Link className={isHome ? 'active' : undefined} href="/">Overview</Link>
            <Link className={isDocs ? 'active' : undefined} href="/docs/get-started/">Guide</Link>
            <Link className={isSync ? 'active' : undefined} href="/docs/sync/">Sync</Link>
            <Link className={isPrivacy ? 'active' : undefined} href="/docs/privacy/">Your data</Link>
            <Link className={isReleases ? 'active' : undefined} href="/changelog/">Releases</Link>
            <a href={site.repo}>GitHub <span aria-hidden="true">↗</span></a>
            <ThemeToggleButton />
          </nav>
        </div>
      </header>
      <div className="page-scroll" ref={pageRef} role="region" aria-label="Page content">
        <main id="main">{children}</main>
        <footer className="site-footer">
          <div className="wrap footer-inner">
            <div>
              <strong>Octopus</strong> · Tactile iPhone companion for <a href={site.lifeos}>LifeOS</a> from <a href={site.lab}>OctoLab</a>.
            </div>
            <nav className="footer-links" aria-label="Resources">
              <Link href="/docs/support/">Support</Link>
              <a href={site.indexit}>indexit</a>
              <a href={site.lifeos}>LifeOS</a>
              <a href={asset('/index.md')}>Markdown</a>
              <a href={asset('/llms.txt')}>For agents</a>
            </nav>
          </div>
        </footer>
        <LivingOctopus />
      </div>
    </>
  )
}

export function SiteChrome({ children }) {
  return (
    <ThemeProvider>
      <ChromeInner>{children}</ChromeInner>
    </ThemeProvider>
  )
}
