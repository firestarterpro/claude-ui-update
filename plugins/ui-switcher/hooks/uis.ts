import type { ThemeSetArgs } from 'claude-code'

import type { UiId } from '../types'
import { makeColors } from './make-colors.js'

/** `opacity` is used with text boxes, `bare` in an app too old to draw them. */
type Glass = { blur: number; tint: string; opacity: number; bare: number }

/** How solid the boxes behind the chat text are, 0 to 1. Lower lets more of the picture through. */
export const BOX_SOLID = 0.96
/** The same while a bar pours, so the liquid and the new number show through. Set it to `BOX_SOLID` to keep the boxes still. */
export const BOX_POURING = 0.8

/**
 * Every UI `/ui` can switch to. `glass` is the chat's own layer over the picture:
 * raise `opacity` for a more solid chat, lower it for a clearer picture; `blur` softens the picture.
 * Lines the app gives no box, such as its status lines, have only the glass behind them.
 */
export const UIS: readonly { id: UiId; label: string; about: string; glass: Glass | null }[] = [
  { id: 'bars', label: '📊 Bars', about: 'neon cups for context, limits, cache and cost, and your agents at work', glass: { blur: 0, tint: '#000000', opacity: 0.2, bare: 0.5 } },
  { id: 'ocean', label: '🦈 Ocean', about: 'a living ocean that fills up as the chat does', glass: { blur: 0, tint: '#061826', opacity: 0.45, bare: 0.45 } },
  { id: 'plain', label: '⬛ Plain', about: 'navy colors, no picture', glass: null },
]

export const isUi = (value: unknown): value is UiId => UIS.some(u => u.id === value)

const { theme } = makeColors({
  label: 'Navy',
  roles: { accent: '#4fc3d9', danger: '#ff6b5e', success: '#5fd39a', warning: '#f2c25a', pro: '#b79cff' },
  dark: {
    gray: {
      anchors: { 'surface-0': '#07192a', 'surface-1': '#0c2236', 'surface-2': '#102a41', 'surface-3': '#14304a', 'text-primary': '#eef7fb', 'text-secondary': '#c3d8e2', 'text-muted': '#9ab6c4' },
    },
  },
})

// Pitch black with electric blue and silver, for the bars.
const { theme: black } = makeColors({
  label: 'Blue and silver',
  roles: { accent: '#2e8bff', danger: '#ff6b5e', success: '#5fd39a', warning: '#f2c25a', pro: '#8f9bff' },
  dark: {
    gray: {
      anchors: { 'surface-0': '#000000', 'surface-1': '#0a0d14', 'surface-2': '#10151f', 'surface-3': '#182030', 'text-primary': '#f4f8ff', 'text-secondary': '#c8d3e3', 'text-muted': '#97a6bb' },
    },
  },
})

export const SOUND: ThemeSetArgs['sound'] = {
  cues: {
    done: { layers: [{ wave: 'bell', notes: ['E5', 'G5', 'C6'], step: 0.14, gain: 0.25, release: 0.6 }], reverb: 0.3 },
    ask: { layers: [{ wave: 'bell', notes: ['A5', 'E5'], step: 0.18, gain: 0.3, release: 0.7 }], reverb: 0.3 },
  },
}

/** A solid, rounded box behind each message, each reply and each tool row. */
export function boxes(solid: number, isBlack: boolean): NonNullable<ThemeSetArgs['style']> {
  const alpha = Math.round(solid * 255).toString(16).padStart(2, '0')
  if (isBlack) {
    return {
      UserMessage: { color: '#ffffff', backgroundColor: `#0b2f8a${alpha}`, borderColor: '#2e8bff', borderWidth: 1, radius: 16, paddingX: 16, paddingY: 10 },
      AssistantMessage: { color: '#f4f8ff', backgroundColor: `#05080f${alpha}`, borderColor: '#33415c', borderWidth: 1, radius: 16, paddingX: 16, paddingY: 12 },
      ToolUse: { color: '#c8d3e3', backgroundColor: `#000000${alpha}`, borderColor: '#1f2a40', borderWidth: 1, radius: 10, paddingX: 10, paddingY: 4 },
    }
  }
  return {
    UserMessage: { color: '#ffffff', backgroundColor: `#14466b${alpha}`, borderColor: '#4fc3d9', borderWidth: 1, radius: 16, paddingX: 16, paddingY: 10 },
    AssistantMessage: { color: '#eef7fb', backgroundColor: `#0a2136${alpha}`, borderColor: '#2b5270', borderWidth: 1, radius: 16, paddingX: 16, paddingY: 12 },
    ToolUse: { color: '#c3d8e2', backgroundColor: `#07192a${alpha}`, borderColor: '#1d3d57', borderWidth: 1, radius: 10, paddingX: 10, paddingY: 4 },
  }
}

export function lookOf(id: UiId, hasBoxes = true, solid = BOX_SOLID): ThemeSetArgs {
  const glass = UIS.find(u => u.id === id)?.glass ?? null
  const plain: ThemeSetArgs = { colors: id === 'bars' ? black : theme, overrideColorScheme: 'dark' }
  if (glass === null) return plain
  const { bare, opacity, ...rest } = glass
  const backdrop = { scene: id, glass: { ...rest, opacity: hasBoxes ? opacity : bare } }
  return hasBoxes ? { ...plain, backdrop, style: boxes(solid, id === 'bars') } : { ...plain, backdrop }
}
