'use client'

import { useEffect, useRef, useState } from 'react'
import { asset } from '../../lib/site.mjs'

async function copyToClipboard(text) {
  if (!navigator.clipboard?.writeText) return false
  try {
    await navigator.clipboard.writeText(text)
    return true
  } catch {
    return false
  }
}

export function DocTwinBar({ mdText, jsonText }) {
  const [open, setOpen] = useState(null) // null | 'md' | 'json'
  const [copyStatus, setCopyStatus] = useState('idle') // idle | ok | err
  const copyTimerRef = useRef(0)
  const copyReqIdRef = useRef(0)

  useEffect(() => () => {
    copyReqIdRef.current += 1
    window.clearTimeout(copyTimerRef.current)
  }, [])

  const toggle = kind => {
    const next = open === kind ? null : kind
    setOpen(next)
    if (next) {
      window.dispatchEvent(new CustomEvent('octopus:buddy', {
        detail: { text: `Viewing machine-readable ${next.toUpperCase()} twin — built for coding agents!`, pose: 'explore' },
      }))
    }
  }

  const copyMd = async () => {
    const reqId = ++copyReqIdRef.current
    window.clearTimeout(copyTimerRef.current)
    const ok = await copyToClipboard(mdText)
    if (reqId !== copyReqIdRef.current) return
    setCopyStatus(ok ? 'ok' : 'err')
    copyTimerRef.current = window.setTimeout(() => {
      if (reqId === copyReqIdRef.current) setCopyStatus('idle')
    }, 1600)
  }

  const copyLabel = copyStatus === 'ok' ? 'Copied ✓' : copyStatus === 'err' ? 'Copy failed' : 'Copy .md'

  return (
    <>
      <div className="agent-bar">
        <span><strong>Machine-readable twin:</strong> exact Markdown &amp; JSON for agents</span>
        <div className="twin-btn-group">
          <button type="button" className={`twin-btn${open === 'md' ? ' active' : ''}`} aria-pressed={open === 'md'} onClick={() => toggle('md')}>index.md</button>
          <button type="button" className={`twin-btn${open === 'json' ? ' active' : ''}`} aria-pressed={open === 'json'} onClick={() => toggle('json')}>index.json</button>
          <a className="twin-btn" href={asset('/llms.txt')}>/llms.txt</a>
          <button type="button" className="twin-btn" onClick={copyMd}>{copyLabel}</button>
        </div>
      </div>
      {open && (
        <pre className="twin-drawer" aria-live="polite">{open === 'md' ? mdText : jsonText}</pre>
      )}
    </>
  )
}

export function ProseEnhancer() {
  useEffect(() => {
    const blocks = document.querySelectorAll('.prose pre')
    const added = []
    blocks.forEach(pre => {
      if (pre.parentElement?.classList.contains('pre-copy-wrap')) return
      const wrap = document.createElement('div')
      wrap.className = 'pre-copy-wrap'
      pre.parentNode.insertBefore(wrap, pre)
      wrap.appendChild(pre)
      const btn = document.createElement('button')
      btn.type = 'button'
      btn.className = 'code-copy'
      btn.textContent = 'Copy'
      const entry = { wrap, pre, btn, timer: 0, reqId: 0 }
      btn.addEventListener('click', async () => {
        const reqId = ++entry.reqId
        window.clearTimeout(entry.timer)
        const ok = await copyToClipboard(pre.textContent.trim())
        if (reqId !== entry.reqId) return
        btn.textContent = ok ? 'Copied ✓' : 'Copy failed'
        entry.timer = window.setTimeout(() => {
          if (reqId === entry.reqId) btn.textContent = 'Copy'
        }, 1600)
      })
      wrap.appendChild(btn)
      added.push(entry)
    })
    return () => {
      added.forEach(entry => {
        entry.reqId += 1
        window.clearTimeout(entry.timer)
        entry.btn.remove()
        if (entry.wrap.parentNode) {
          entry.wrap.parentNode.insertBefore(entry.pre, entry.wrap)
          entry.wrap.remove()
        }
      })
    }
  }, [])
  return null
}
