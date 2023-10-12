'use client'

import { useState } from 'react'
import { asset } from '../../lib/site.mjs'

// Scale the timeline horizontally while keeping labels and markers at their natural size.
const TRACK_X = 18
const TRACK_WIDTH = 78
const trackPosition = pct => `${TRACK_X + (pct / 100) * TRACK_WIDTH}%`

// Single source of truth for both SVG stage blocks and slider cursor/readout
const SEGMENTS = [
  { start: 0, end: 16, name: 'Core Sleep', y: 112, color: '#5D87E8', hr: '61 bpm', rr: '14.1 /m', hrv: '52 ms', t: '36.5 °C', note: 'Settling into Core sleep — steady heart and breath.' },
  { start: 16, end: 32, name: 'Deep Sleep', y: 154, color: '#1B7F79', hr: '53 bpm', rr: '13.1 /m', hrv: '71 ms', t: '36.4 °C', note: 'Deep restorative window — lowest heart rate, highest HRV.' },
  { start: 32, end: 47, name: 'Core Sleep', y: 112, color: '#5D87E8', hr: '58 bpm', rr: '13.8 /m', hrv: '59 ms', t: '36.4 °C', note: 'Smooth mid-night transition back into Core sleep.' },
  { start: 47, end: 61, name: 'REM Sleep', y: 70, color: '#EE6C4D', hr: '65 bpm', rr: '15.0 /m', hrv: '47 ms', t: '36.3 °C', note: 'REM dreaming phase — brain active, heart rate rises slightly.' },
  { start: 61, end: 69, name: 'Awake', y: 28, color: '#A855F7', hr: '71 bpm', rr: '16.2 /m', hrv: '41 ms', t: '36.3 °C', note: 'Brief awakening captured accurately from Apple Health.' },
  { start: 69, end: 86, name: 'Core Sleep', y: 112, color: '#5D87E8', hr: '59 bpm', rr: '13.9 /m', hrv: '63 ms', t: '36.4 °C', note: 'Early morning Core cycle — Octopus shows absolute wrist temp.' },
  { start: 86, end: 100, name: 'REM Sleep', y: 70, color: '#EE6C4D', hr: '64 bpm', rr: '14.8 /m', hrv: '55 ms', t: '36.5 °C', note: 'Final REM episode before waking — previewable right on iPhone.' },
]

function formatNightTime(pct) {
  const totalMinutes = (23 * 60 + 30 + Math.round((pct / 100) * 420)) % (24 * 60)
  const h = String(Math.floor(totalMinutes / 60)).padStart(2, '0')
  const m = String(totalMinutes % 60).padStart(2, '0')
  return `${h}:${m}`
}

export function NightExplorer() {
  const [value, setValue] = useState(24)
  const stage = SEGMENTS.find(s => value >= s.start && (value < s.end || (s.end === 100 && value === 100))) || SEGMENTS[0]
  const cursorX = trackPosition(value)
  const timeLabel = formatNightTime(value)

  return (
    <div className="night-card reveal">
      <div className="explore-mascot-box">
        <img
          src={asset('/art/octopus-explore.webp')}
          width={186}
          height={186}
          alt="Octopus peering through a magnifying glass at teal bar columns"
        />
        <strong className="explore-stage-name">{stage.name}</strong>
        <p className="explore-stage-note">{stage.note}</p>
      </div>

      <div>
        <svg className="stage-svg" role="img" aria-label="Example night sleep stages timeline">
          <g stroke="var(--line-strong)" strokeDasharray="4 4" opacity="0.6">
            <line x1="16%" y1="28" x2="98%" y2="28" />
            <line x1="16%" y1="70" x2="98%" y2="70" />
            <line x1="16%" y1="112" x2="98%" y2="112" />
            <line x1="16%" y1="154" x2="98%" y2="154" />
          </g>
          <g fill="var(--muted)" fontFamily="var(--mono)" fontSize="11">
            <text x="0" y="32">Awake</text>
            <text x="0" y="74">REM</text>
            <text x="0" y="116">Core</text>
            <text x="0" y="158">Deep</text>
          </g>
          {SEGMENTS.map(seg => (
            <rect
              key={`${seg.start}-${seg.end}`}
              x={trackPosition(seg.start)}
              y={seg.y - 12}
              width={`${((seg.end - seg.start) / 100) * TRACK_WIDTH}%`}
              height={24}
              rx="8"
              fill={seg.color}
            />
          ))}
          <line x1={cursorX} y1="8" x2={cursorX} y2="176" stroke="var(--coral)" strokeWidth="2.5" />
          <circle cx={cursorX} cy={stage.y} r="7" fill="var(--coral)" stroke="#FFF" strokeWidth="2.5" />
        </svg>
        <div className="scrubber-row">
          <span>23:30</span>
          <input
            type="range"
            min="0"
            max="100"
            value={value}
            onChange={e => setValue(Number(e.target.value))}
            aria-label="Scrub through example sleep night"
            aria-valuetext={`${stage.name} at ${timeLabel}, heart rate ${stage.hr}, HRV ${stage.hrv}`}
          />
          <span>06:30</span>
        </div>
        <div className="vitals-row">
          <div className="vital-pill warm"><span>Heart rate</span><strong>{stage.hr}</strong></div>
          <div className="vital-pill"><span>Respiratory</span><strong>{stage.rr}</strong></div>
          <div className="vital-pill"><span>HRV · RMSSD</span><strong>{stage.hrv}</strong></div>
          <div className="vital-pill warm"><span>Wrist temp (abs)</span><strong>{stage.t}</strong></div>
        </div>
      </div>
    </div>
  )
}
