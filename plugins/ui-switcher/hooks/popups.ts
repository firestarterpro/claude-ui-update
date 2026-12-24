import type { Closed, Meter, Popup } from '../types'

const HOUR = 3_600_000
const STEPS = [50, 80, 90, 95]
const NAMES: Record<string, string> = { context: 'This chat', five_hour: 'Your 5-hour limit', seven_day: 'Your weekly limit', spend_limit: 'Your spend limit' }

export const CLOSE_FOR = 2 * HOUR
export const QUIET_FOR = 4 * HOUR

export function timeLeft(ms: number): string {
  const m = Math.max(0, Math.round(ms / 60_000))
  if (m >= 1440) return `${Math.floor(m / 1440)}d ${Math.floor((m % 1440) / 60)}h`
  return m >= 60 ? `${Math.floor(m / 60)}h ${m % 60}m` : `${m}m`
}

/** The pop-up a meter calls for now, or null: under 50%, or closed and not yet due again. */
export function popupFor(m: Meter, closed: Closed | null, now: number): Popup | null {
  const level = STEPS.filter(s => m.percent >= s).pop()
  if (level === undefined) return null
  // Rounded to the hour, since the reported reset time wobbles by seconds.
  const cycle = m.resetsAt === null ? '' : String(Math.round(Date.parse(m.resetsAt) / HOUR))
  if (closed !== null && closed.cycle === cycle) {
    const isWorse = level > closed.level
    // 50% is said once; from 80% it returns when the time is up.
    const isDueAgain = level >= 80 && now >= closed.until
    if (!isWorse && !isDueAgain) return null
  }
  const advice = m.kind === 'context' ? (level >= 95 ? 'Start a new chat now.' : level >= 80 ? 'Wrap up soon or start a new chat.' : 'Half full, no rush.') : m.resetsAt === null ? '' : `Resets in ${timeLeft(Date.parse(m.resetsAt) - now)}.`
  return { kind: m.kind, percent: m.percent, level, cycle, text: `${level >= 95 ? '🔴' : level >= 80 ? '🟡' : '🔵'} ${NAMES[m.kind] ?? m.kind} is at ${m.percent}%. ${advice}`.trim() }
}
