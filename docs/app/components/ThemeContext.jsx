'use client'

import { createContext, useContext, useEffect, useLayoutEffect, useState } from 'react'

const STORAGE_KEY = 'octopus-theme'
const ThemeContext = createContext({ mode: 'system', resolved: 'light', cycle: () => {} })

function readStoredMode() {
  try {
    const val = localStorage.getItem(STORAGE_KEY)
    return val === 'light' || val === 'dark' ? val : 'system'
  } catch {
    return 'system'
  }
}

const useSafeLayoutEffect = typeof window !== 'undefined' ? useLayoutEffect : useEffect

export function ThemeProvider({ children }) {
  const [mode, setMode] = useState('system')
  const [systemDark, setSystemDark] = useState(false)
  const [initialized, setInitialized] = useState(false)

  useEffect(() => {
    const mq = window.matchMedia('(prefers-color-scheme: dark)')
    setSystemDark(mq.matches)
    setMode(readStoredMode())
    setInitialized(true)
    const onChange = event => setSystemDark(event.matches)
    mq.addEventListener('change', onChange)
    return () => mq.removeEventListener('change', onChange)
  }, [])

  const resolved = mode === 'system' ? (systemDark ? 'dark' : 'light') : mode

  useSafeLayoutEffect(() => {
    if (!initialized) return
    const root = document.documentElement
    if (mode === 'system') {
      root.removeAttribute('data-theme')
      try { localStorage.removeItem(STORAGE_KEY) } catch {}
    } else {
      root.dataset.theme = mode
      try { localStorage.setItem(STORAGE_KEY, mode) } catch {}
    }
  }, [mode, initialized])

  const cycle = () => {
    setMode(prev => (prev === 'system' ? (systemDark ? 'light' : 'dark') : prev === 'dark' ? 'light' : 'system'))
  }

  return (
    <ThemeContext.Provider value={{ mode, resolved, cycle }}>
      {children}
    </ThemeContext.Provider>
  )
}

export function useTheme() {
  return useContext(ThemeContext)
}
