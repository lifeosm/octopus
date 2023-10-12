'use client'

import { useEffect, useRef, useState } from 'react'
import { asset } from '../../lib/site.mjs'

const PERIODS = [
  { id: '30d', label: '30 days', mult: 0.14, nights: 28, from: '--from 2026-11-27' },
  { id: '1y', label: '1 year', mult: 1, nights: 239, from: '--from 2025-12-27' },
  { id: '2y', label: '2 years', mult: 1.85, nights: 462, from: '--from 2024-12-27' },
  { id: 'all', label: 'All history', mult: 2.7, nights: 684, from: '' },
]

const METRICS = [
  { id: 'BodyMass', label: 'Weight', night: false },
  { id: 'SleepAnalysis', label: 'Sleep stages', night: false },
  { id: 'HeartRate', label: 'Heart rate', night: true },
  { id: 'RespiratoryRate', label: 'Respiratory rate', night: true },
  { id: 'OxygenSaturation', label: 'Blood oxygen', night: true },
  { id: 'WristTemp', label: 'Wrist temperature', night: true },
  { id: 'HRV_RMSSD', label: 'HRV · RMSSD', night: true },
  { id: 'HRV_SDNN', label: 'HRV · SDNN', night: true },
]

const MONTHS = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec']
const BASE_HEIGHTS = {
  '30d': [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 34, 96],
  '1y': [28, 68, 62, 74, 82, 76, 88, 80, 72, 90, 85, 78],
  '2y': [45, 58, 72, 80, 76, 84, 92, 88, 82, 94, 89, 96],
  'all': [62, 70, 78, 84, 90, 86, 95, 92, 88, 96, 94, 100],
}

function notifyBuddy(text, pose, hop = false) {
  window.dispatchEvent(new CustomEvent('octopus:buddy', { detail: { text, pose, hop } }))
}

async function copyToClipboard(text) {
  if (!navigator.clipboard?.writeText) return false
  try {
    await navigator.clipboard.writeText(text)
    return true
  } catch {
    return false
  }
}

export function TactileWorkbench() {
  const [periodId, setPeriodId] = useState('1y')
  const [selected, setSelected] = useState(['BodyMass', 'SleepAnalysis', 'HeartRate', 'RespiratoryRate', 'OxygenSaturation', 'WristTemp'])
  const [tab, setTab] = useState('cli')
  const [copyStatus, setCopyStatus] = useState('idle') // idle | ok | err
  const [syncState, setSyncState] = useState('idle') // idle | sending | tls | done
  const [runKey, setRunKey] = useState(0)
  const exportTimersRef = useRef([])
  const copyTimerRef = useRef(0)
  const copyReqIdRef = useRef(0)

  const clearExportTimers = () => {
    exportTimersRef.current.forEach(id => window.clearTimeout(id))
    exportTimersRef.current = []
  }

  const resetCopy = () => {
    copyReqIdRef.current += 1
    window.clearTimeout(copyTimerRef.current)
    copyTimerRef.current = 0
    setCopyStatus('idle')
  }

  useEffect(() => () => {
    clearExportTimers()
    copyReqIdRef.current += 1
    window.clearTimeout(copyTimerRef.current)
  }, [])

  const resetSync = () => {
    clearExportTimers()
    setSyncState('idle')
  }

  const period = PERIODS.find(p => p.id === periodId) || PERIODS[1]
  const hasSelection = selected.length > 0
  const recs = hasSelection ? Math.round(selected.length * 568 * period.mult) : 0
  const nights = selected.includes('SleepAnalysis') ? period.nights : 0
  const firstMetric = selected[0] || ''

  const toggleMetric = metric => {
    resetSync()
    resetCopy()
    const isOn = selected.includes(metric.id)
    let next = selected
    if (metric.id === 'SleepAnalysis') {
      if (isOn) {
        next = selected.filter(id => id !== 'SleepAnalysis' && !METRICS.find(m => m.id === id)?.night)
        notifyBuddy('Sleep turned off — nighttime vitals depend on Sleep, so they pause too!', 'health', true)
      } else {
        next = [...selected, 'SleepAnalysis']
        notifyBuddy('Sleep is back on! Now you can pick any nighttime vitals too.', 'health')
      }
    } else if (metric.night && !isOn) {
      next = Array.from(new Set([...selected, 'SleepAnalysis', metric.id]))
      notifyBuddy('Nighttime vital selected — I enabled Sleep automatically so nights align.', 'health')
    } else {
      next = isOn ? selected.filter(id => id !== metric.id) : [...selected, metric.id]
      notifyBuddy(
        next.length === 8
          ? 'All 8 signals enabled — the complete HealthKit picture!'
          : next.length === 0
            ? 'No metrics selected — pick at least one signal to export.'
            : `${next.length} of 8 signals selected. Change anytime without pairing again.`,
        next.length === 0 ? 'explore' : 'health',
      )
    }
    setSelected(next)
  }

  const fromArg = period.from ? ` ${period.from}` : ''
  // Executable commands / clean content only (no $ prompts or mock output)
  const copyPayloads = hasSelection
    ? {
        cli: `indexit apple health receive --listen 192.168.1.20:17844 --pair\nindexit apple health export --synced --metric ${firstMetric}${fromArg} -f markdown`,
        jsonl: `indexit apple health list --synced --metric ${firstMetric} --limit 2 | fx`,
        md: `## Apple Health · ${firstMetric} (${periodId})\n- Synced locally from iPhone via Octopus (pinned TLS)\n- Visible records: ${recs.toLocaleString('en-US')} · Sleep nights: ${nights}`,
        agent: `indexit apple health export --synced --metric ${firstMetric}${fromArg} -f markdown`,
      }
    : { cli: '', jsonl: '', md: '', agent: '' }

  const handleCopy = async () => {
    const payload = copyPayloads[tab]
    if (!payload) return
    const reqId = ++copyReqIdRef.current
    window.clearTimeout(copyTimerRef.current)
    const ok = await copyToClipboard(payload)
    if (reqId !== copyReqIdRef.current) return
    setCopyStatus(ok ? 'ok' : 'err')
    copyTimerRef.current = window.setTimeout(() => {
      if (reqId === copyReqIdRef.current) setCopyStatus('idle')
    }, 1600)
  }

  const handleSimulateExport = () => {
    if (!hasSelection) {
      notifyBuddy('Pick at least one metric switch above first!', 'explore', true)
      return
    }
    clearExportTimers()
    setSyncState('sending')
    setRunKey(k => k + 1)
    notifyBuddy(`Carrying ${selected.length} selected signals straight across your local Wi-Fi!`, 'health', true)
    exportTimersRef.current.push(window.setTimeout(() => setSyncState('tls'), 700))
    exportTimersRef.current.push(window.setTimeout(() => {
      setSyncState('done')
      notifyBuddy('Delivered to indexit on your Mac! Zero cloud servers involved.', 'privacy', true)
    }, 2050))
  }

  const tlsLabel = syncState === 'sending' ? 'Checking TLS…' : syncState === 'tls' || syncState === 'done' ? 'TLS Pinned ✓' : 'LAN · 192.168.1.20'
  const copyLabel = copyStatus === 'ok' ? 'Copied ✓' : copyStatus === 'err' ? 'Copy failed' : 'Copy'

  return (
    <div className="workbench reveal">
      <div>
        <span className="workbench-label">1. Choose history window</span>
        <div className="period-row" role="group" aria-label="History window">
          {PERIODS.map(p => (
            <button
              key={p.id}
              type="button"
              className={`period-btn${periodId === p.id ? ' active' : ''}`}
              aria-pressed={periodId === p.id}
              onClick={() => {
                resetSync()
                resetCopy()
                setPeriodId(p.id)
                notifyBuddy(`Window set to ${p.label}. Expanding later adds only missing records!`, 'explore')
              }}
            >
              {p.label}
            </button>
          ))}
        </div>

        <span className="workbench-label">2. Pick Apple Health metrics ({selected.length}/8)</span>
        <div className="switch-grid">
          {METRICS.map(m => {
            const on = selected.includes(m.id)
            return (
              <button
                key={m.id}
                type="button"
                className={`metric-pill${on ? ' on' : ''}`}
                aria-pressed={on}
                onClick={() => toggleMetric(m)}
              >
                <span>{m.label}</span>
                <span className="knob" aria-hidden="true" />
              </button>
            )
          })}
        </div>

        <div className="workbench-actions">
          <button
            type="button"
            className="btn btn-primary"
            disabled={!hasSelection || syncState === 'sending' || syncState === 'tls'}
            onClick={handleSimulateExport}
          >
            {syncState === 'sending' || syncState === 'tls'
              ? 'Sending over local Wi-Fi…'
              : syncState === 'done'
                ? 'Exported ✓ · Send again'
                : 'Simulate Export to Mac →'}
          </button>
          <span className="workbench-note">Matches iOS app: Sleep couples all 6 nighttime vitals</span>
        </div>

        <div className="courier-lane" aria-live="polite">
          <div className="lane-row">
            <div className={`lane-node${syncState === 'sending' ? ' lit' : ''}`}>🐙 Octopus</div>
            <div className="lane-path">
              <div className="lane-wire" />
              <span className={`lane-tls${syncState === 'tls' || syncState === 'done' ? ' ok' : ''}`}>{tlsLabel}</span>
              {runKey > 0 && (
                <img
                  key={runKey}
                  className="courier-octo running"
                  src={asset('/art/octopus-health.webp')}
                  width={46}
                  height={46}
                  alt=""
                />
              )}
            </div>
            <div className={`lane-node${syncState === 'done' ? ' lit' : ''}`}>🗃 indexit</div>
          </div>
        </div>
      </div>

      <div>
        <div className="coverage-card">
          <div className="coverage-head">
            <strong className="coverage-title">Visible monthly coverage</strong>
            <span className="coverage-estimate">{recs.toLocaleString('en-US')} records · {nights} nights</span>
          </div>
          <div className="bars" aria-hidden="true">
            {BASE_HEIGHTS[periodId].map((h, i) => {
              const scaled = hasSelection ? Math.max(h ? 10 : 0, Math.round(h * (0.4 + selected.length / 13))) : 4
              const limited = periodId !== '30d' && i < 2 && selected.includes('HeartRate')
              return (
                <div className="bar-col" key={MONTHS[i]}>
                  <div
                    className={`bar-fill${limited ? ' limited' : ''}`}
                    style={{ height: `${Math.min(100, scaled)}%`, opacity: hasSelection && h ? 1 : 0.15 }}
                  />
                  <span className="bar-lbl">{MONTHS[i]}</span>
                </div>
              )
            })}
          </div>
          <div className="coverage-foot">
            <span>Hatched bars = iOS 30-day limit detected</span>
            <b>Zero cloud hops</b>
          </div>
        </div>

        <div className="cli-shell">
          <div className="cli-tabs">
            <div className="cli-tab-group" role="tablist" aria-label="Output format">
              {[
                ['cli', 'indexit CLI'],
                ['jsonl', 'JSONL | fx'],
                ['md', 'Markdown'],
                ['agent', 'AI Agent'],
              ].map(([id, label]) => (
                <button
                  key={id}
                  type="button"
                  role="tab"
                  aria-selected={tab === id}
                  className={`cli-tab${tab === id ? ' active' : ''}`}
                  onClick={() => {
                    resetCopy()
                    setTab(id)
                  }}
                >
                  {label}
                </button>
              ))}
            </div>
            <button type="button" className="copy-mini" disabled={!hasSelection} onClick={handleCopy}>
              {copyLabel}
            </button>
          </div>
          <pre className="cli-preview">
            {!hasSelection && (
              <span className="comment"># Select at least one metric above to generate indexit commands.</span>
            )}
            {hasSelection && tab === 'cli' && (
              <>
                <span className="comment"># Receive on Mac over local Wi-Fi, then inspect with indexit</span>{'\n'}
                <span className="prompt">$</span> indexit apple health receive <span className="flag">--listen</span> 192.168.1.20:17844 <span className="flag">--pair</span>{'\n'}
                <span className="prompt">$</span> indexit apple health export <span className="flag">--synced --metric</span> {firstMetric}{fromArg} <span className="flag">-f</span> markdown
              </>
            )}
            {hasSelection && tab === 'jsonl' && (
              <>
                <span className="comment"># Pipe open JSONL straight into fx or jq on your Mac</span>{'\n'}
                <span className="prompt">$</span> indexit apple health list <span className="flag">--synced --metric</span> {firstMetric} <span className="flag">--limit</span> 2 | fx{'\n'}
                {`{"metric":"${firstMetric}","period":"${periodId}","records":${recs},"local_only":true}`}
              </>
            )}
            {hasSelection && tab === 'md' && (
              <>
                <span className="comment"># Plain Markdown ready for notes or decades of local storage</span>{'\n'}
                ## Apple Health · {firstMetric} ({periodId}){'\n'}
                - Synced locally from iPhone via Octopus (pinned TLS){'\n'}
                - Visible records: {recs.toLocaleString('en-US')} · Sleep nights: {nights}
              </>
            )}
            {hasSelection && tab === 'agent' && (
              <>
                <span className="comment"># Local coding agent reading octopus/llms.txt + indexit skill</span>{'\n'}
                <span className="flag">agent&gt;</span> Summarize my {periodId} {firstMetric} trend alongside my Apple Notes.{'\n'}
                <span className="prompt">tool&gt;</span> indexit apple health export --synced --metric {firstMetric}{fromArg} -f markdown
              </>
            )}
          </pre>
        </div>
      </div>
    </div>
  )
}
