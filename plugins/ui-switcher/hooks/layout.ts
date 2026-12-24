import type { BarId } from '../types'

// The picture fills the whole window, under the title bar, the sidebar and the message box.
// `liquid.ts` repeats these numbers, since a shader file can import nothing: change both together.
/** From the bottom of the window to the foot of the cups, clear of the message box. */
export const FOOT = 104
/** How strongly the liquid shows against the black, 0 to 1. The glowing edges stay bright. */
export const STRENGTH = 0.55
/** The same for the lettering on them. */
export const WORDS = 0.7
/** How far a cup narrows on each side toward its foot, in percent of its width. */
export const TAPER = 11
/** Dollars that fill the cost cup once. */
export const TANK = 5

export type CupId = 'context' | 'cache' | 'cost' | 'limits'
/** From left to right. */
export const CUPS: readonly CupId[] = ['context', 'cache', 'cost', 'limits']

/**
 * What the cups hold. The two limits share one cup with a glass wall down its middle, `side` -1 left of it
 * and 1 right of it. The lettering sits around `mid`, `room` wide, both percents of the cup.
 */
export const BARS: readonly { id: BarId; name: string; cup: CupId; side: -1 | 0 | 1; mid: number; room: number; colors: readonly [string, string] }[] = [
  { id: 'context', name: 'CONTEXT', cup: 'context', side: 0, mid: 50, room: 70, colors: ['#1f8fff', '#0a3fd6'] },
  { id: 'cache', name: 'CACHE', cup: 'cache', side: 0, mid: 50, room: 76, colors: ['#e6eefb', '#6b7d99'] },
  { id: 'cost', name: 'COST', cup: 'cost', side: 0, mid: 50, room: 66, colors: ['#8dfbe3', '#12857c'] },
  { id: 'week', name: 'WEEK', cup: 'limits', side: -1, mid: 27.5, room: 28, colors: ['#3d63ff', '#0b1c86'] },
  { id: 'hours', name: '5-HOUR', cup: 'limits', side: 1, mid: 72.5, room: 38, colors: ['#7fd4ff', '#1673c9'] },
]

/**
 * One layout for each range of window widths, `from` its narrowest. The sidebar is a fixed number of pixels
 * wide whatever the window, so the cups start `left` pixels in, clear of it, and end `right` pixels from the
 * other edge. Each is a share of the window wide, and what is left over is shared out between them.
 */
export const LAYOUTS: readonly { name: string; from: number; left: number; right: number; tall: number; widths: readonly [number, number, number, number]; crew: number }[] = [
  { name: 'wide', from: 1501, left: 300, right: 284, tall: 55, widths: [15, 9.5, 14.5, 21], crew: 256 },
  { name: 'mid', from: 861, left: 300, right: 16, tall: 34, widths: [15, 10, 14, 21.5], crew: 256 },
  { name: 'slim', from: 641, left: 300, right: 14, tall: 40, widths: [11.5, 8.5, 11, 17], crew: 84 },
  { name: 'phone', from: 0, left: 10, right: 10, tall: 40, widths: [22, 15, 21, 32], crew: 84 },
]
/** Where a cup starts: a percent of the window's width, and pixels on top. */
export function placeOf(layout: (typeof LAYOUTS)[number], cup: number): { percent: number; px: number } {
  const all = layout.widths.reduce((sum, w) => sum + w, 0)
  const before = layout.widths.slice(0, cup).reduce((sum, w) => sum + w, 0)
  return { percent: before + (cup / 3) * (100 - all), px: layout.left - (cup / 3) * (layout.left + layout.right) }
}
