import type { BarId, Levels, Worker } from '../types'
import { BARS, CUPS, FOOT, LAYOUTS, STRENGTH, TANK, TAPER, WORDS, placeOf } from './layout'
import type { CupId } from './layout'
import { SLIME_CSS, SLIME_DEFS, slime } from './slime'

const AMBER = ['#ffcf5c', '#b8620a'] as const
const RED = ['#ff7a5c', '#a3121c'] as const
const STEP = 0.25
const SHOWN = 5

const n1 = (v: number) => Number(v.toFixed(2))

export function money(usd: number): string {
  return usd < 100 ? `$${usd.toFixed(2)}` : `$${Math.round(usd)}`
}

/** How full a bar is, 0 to 100. Cost moves by quarters and fills its tank again every $5. */
export function fullness(id: BarId, l: Levels): number {
  if (id !== 'cost') return Math.min(100, Math.max(0, l[id]))
  const spent = Math.floor(l.usd / STEP + 1e-6) * STEP
  return spent === 0 ? 0 : (((spent - STEP) % TANK) + STEP) * (100 / TANK)
}

/** How far each bar must pour, 0 where it did not rise. A new cost tank pours from empty. */
export function risesOf(was: Levels, now: Levels): Record<BarId, number> {
  const rise = (id: BarId) => {
    const d = fullness(id, now) - fullness(id, was)
    if (id === 'cost' && Math.floor(now.usd / STEP + 1e-6) > Math.floor(was.usd / STEP + 1e-6)) return d > 0 ? d : fullness(id, now)
    return Math.max(0, d)
  }
  return { context: rise('context'), week: rise('week'), hours: rise('hours'), cache: rise('cache'), cost: rise('cost') }
}

// `riseOf` in liquid.ts reads these back. The app rounds the numbers it passes on, so each keeps slack around it.
const RISES = [0, 1, 2, 3, 4, 5, 7, 10, 14, 20, 28, 38, 50, 65, 80, 100]
const stepOf = (rise: number) => (rise <= 0 ? 0 : Math.max(1, RISES.findIndex(r => r >= Math.min(100, rise) - 1e-6)))
const pair = (a: number, b: number) => (stepOf(a) * 16 + stepOf(b)) * 4 + 2

/** What the pour is told: the new levels, and how far each bar rose. */
export function pourValues(was: Levels, now: Levels): Record<string, number> {
  const r = risesOf(was, now)
  return {
    context: fullness('context', now), week: fullness('week', now), hours: fullness('hours', now), cache: fullness('cache', now), cost: fullness('cost', now),
    riseA: pair(r.context, r.week), riseB: pair(r.hours, r.cache), riseC: pair(r.cost, 0),
  }
}

function toneOf(id: BarId, l: Levels, own: readonly [string, string]): readonly [string, string] {
  const danger = id === 'cost' ? 0 : id === 'cache' ? (l.cacheMinutes > 0 ? 100 - l.cache : 0) : l[id]
  return danger >= 95 ? RED : danger >= 80 ? AMBER : own
}

function valueOf(id: BarId, l: Levels): string {
  if (id === 'cost') return money(l.usd)
  if (id === 'cache') return l.cacheMinutes > 0 ? `${l.cacheMinutes}M` : 'COLD'
  return `${l[id]}%`
}

function gainOf(id: BarId, was: Levels, now: Levels): string {
  if (id === 'cost') return `+${money(now.usd - was.usd)}`
  return id === 'cache' ? `+${now.cacheMinutes - was.cacheMinutes}M` : `+${now[id] - was[id]}`
}

const escape = (text: string) => text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')

/** The workers, in the top right corner. */
function workers(crew: readonly Worker[], width: number, header: ReturnType<typeof slime>): string {
  const cards = crew.slice(0, SHOWN).map((w, i) => {
    const y = 76 + i * 108
    return (
      `<rect x="1" y="${y}" width="100%" height="98" rx="14" fill="#05080f" stroke="#2e8bff" stroke-opacity=".45"/>` +
      `<g class="bob" style="animation-delay:-${n1(i * 0.7)}s"><text x="12" y="${y + 66}" class="face">${w.face}</text><path d="M15 ${y + 34}q3 -20 22 -20t22 20z" fill="#ffc93c" stroke="#a86c00" stroke-width="1.5"/><path d="M10 ${y + 34}h54" stroke="#ffc93c" stroke-width="5" stroke-linecap="round"/></g>` +
      `<g class="work" style="transform-origin:58px ${y + 76}px;animation-delay:-${n1(i * 0.37)}s"><text x="50" y="${y + 82}" class="tool">${w.tool}</text></g>` +
      `<g class="info"><text x="90" y="${y + 25}" class="job">${escape(w.title)}</text><text x="90" y="${y + 45}">${escape(w.task)}</text><text x="90" y="${y + 64}">From: ${escape(w.from)}</text><text x="90" y="${y + 83}">${escape(w.shift)}</text></g>`
    )
  })
  const more = crew.length > SHOWN ? `<text x="2" y="${76 + SHOWN * 108 + 14}">+${crew.length - SHOWN} more</text>` : ''
  return `<g transform="translate(${-width - 12} 0)"><svg x="100%" y="60" width="${width}" height="100%">${header.at({ x: '2', y: '14', width: '96%', height: '44' }, 'xMinYMid')}${cards.join('')}${more}</svg></g>`
}

// A cup is drawn in a square of 100 that stretches to its place. Half its width at a height, 0 at the rim:
const half = (y: number) => 50 - (TAPER * y) / 100
const band = (top: number, foot: number, from: number, to: number) => `M${n1(50 + half(top) * from)} ${top}H${n1(50 + half(top) * to)}L${n1(50 + half(foot) * to)} ${foot}H${n1(50 + half(foot) * from)}Z`
const BODY = `M0 0L${n1(TAPER - (TAPER * 2.5) / 100)} 97.5A4.5 2.5 0 0 0 ${TAPER + 4.5} 100H${100 - TAPER - 4.5}A4.5 2.5 0 0 0 ${n1(100 - TAPER + (TAPER * 2.5) / 100)} 97.5L100 0`
const TICKS = [25, 50, 75].map(y => `M${n1(50 + half(y) * 0.84)} ${y}H${n1(50 + half(y) * 0.95)}`).join('')
const LINE = 'vector-effect="non-scaling-stroke"'

/** One cup with its liquid, once for every layout. */
function cupOf(cup: CupId, now: Levels, was: Levels): string {
  const parts = BARS.filter(b => b.cup === cup).map(b => {
    const [light, deep] = toneOf(b.id, now, b.colors)
    const full = fullness(b.id, now)
    const before = fullness(b.id, was)
    const y = 100 - full
    // The liquid reaches from the glass, or the wall between two, to the other side.
    const left = b.side === 1 ? 0 : -half(y)
    const right = b.side === -1 ? 0 : half(y)
    const middle = n1(50 + (left + right) / 2)
    const reach = (right - left) / 2
    const drain = before > full ? ` class="drain" style="--from:${n1(full - before)}px"` : ''
    // The liquid runs on below the foot, out of sight, so a drain that starts higher up leaves no gap.
    // Its own side of the cup, edges and glow included.
    const own = `<clipPath id="h${b.id}"><rect x="${b.side === 1 ? 50 : -30}" y="-20" width="${b.side === 0 ? 160 : 80}" height="140"/></clipPath>`
    return {
      defs: `<linearGradient id="g${b.id}" gradientUnits="userSpaceOnUse" x1="0" y1="${n1(y)}" x2="0" y2="100"><stop offset="0" stop-color="${light}"/><stop offset="1" stop-color="${deep}"/></linearGradient>${own}`,
      liquid:
        full > 0
          ? `<g clip-path="url(#h${b.id})"><g${drain}><rect y="${n1(y)}" width="100" height="${n1(full + 100)}" fill="url(#g${b.id})"/><ellipse cx="${middle}" cy="${n1(y)}" rx="${n1(reach)}" ry="1.6" fill="${light}"/><ellipse cx="${middle}" cy="${n1(y)}" rx="${n1(reach * 0.84)}" ry="1" fill="#fff" fill-opacity=".35"/></g></g>`
          : '',
      edge:
        `<g clip-path="url(#h${b.id})" stroke="${light}"><path d="${BODY}" stroke-opacity=".12" stroke-width="16" ${LINE}/><path d="${BODY}" stroke-opacity=".3" stroke-width="7" ${LINE}/><path d="${BODY}" stroke-width="2.5" ${LINE}/>` +
        `<ellipse cx="50" cy="0" rx="50" ry="1.6" stroke-opacity=".22" stroke-width="10" ${LINE}/></g>`,
    }
  })
  const all = (key: 'defs' | 'liquid' | 'edge') => parts.map(p => p[key]).join('')
  const wall = parts.length > 1 ? `<path d="M50 1.6V100" stroke="#fff" stroke-opacity=".18" stroke-width="8" ${LINE}/><path d="M50 1.6V100" stroke="#fff" stroke-opacity=".8" stroke-width="2" ${LINE}/>` : ''
  return (
    `${all('defs')}<g id="cup-${cup}"><path d="${BODY}Z" fill="#000"/><g opacity="${STRENGTH}" clip-path="url(#body)">${all('liquid')}` +
    `<path d="${band(80, 82, -1, 1)}${band(83.5, 87.5, -1, 1)}${band(89, 91, -1, 1)}" fill="#fff" fill-opacity=".24"/><path d="${band(5, 95, -0.82, -0.74)}" fill="#fff" fill-opacity=".16"/></g>` +
    `<g fill="none" stroke-linecap="round"><path d="${TICKS}" stroke="#fff" stroke-opacity=".33" stroke-width="2" ${LINE}/>${all('edge')}${wall}<ellipse cx="50" cy="0" rx="50" ry="1.6" stroke="#fff" stroke-opacity=".85" stroke-width="2" ${LINE}/></g></g>`
  )
}

/** A third of the way to white, so lettering stands out from liquid of its own color. */
const paler = (hex: string) => `#${[1, 3, 5].map(i => Math.round(parseInt(hex.slice(i, i + 2), 16) * 0.66 + 87).toString(16).padStart(2, '0')).join('')}`

/** What the drawing holds once, and the same cups and workers placed for every width of window. */
function scene(now: Levels, was: Levels): { defs: string; css: string; layouts: string } {
  const rises = risesOf(was, now)
  const words = BARS.map(b => {
    const hasPoured = rises[b.id] > 0
    const lines = [{ text: b.name, scale: 1 }, { text: valueOf(b.id, now), scale: 1.2 }, ...(hasPoured ? [{ text: gainOf(b.id, was, now), scale: 0.8, isDry: true, className: 'gain' }] : [])]
    return { ...b, hasPoured, slime: slime(b.id, lines, paler(toneOf(b.id, now, b.colors)[0])) }
  })
  const header = slime('crew', [{ text: `${now.crew.length} AGENT${now.crew.length === 1 ? '' : 'S'}`, scale: 1 }], '#e6eefb')

  // A nested drawing takes its place from attributes alone, which hold a percent or pixels: a shift adds the rest.
  const layouts = LAYOUTS.map(l => {
    const cups = CUPS.map((cup, i) => {
      const { percent, px } = placeOf(l, i)
      const lettering = words
        .filter(b => b.cup === cup)
        .map(b => `<g${b.hasPoured ? ' class="back"' : ''}>${b.slime.at({ x: `${b.mid - b.room / 2}%`, y: '34%', width: `${b.room}%`, height: `${n1(((b.hasPoured ? 21.7 : 15.9) * 55) / l.tall)}%` })}</g>`)
        .join('')
      return `<g transform="translate(${n1(px)} 0)"><svg x="${n1(percent)}%" y="${100 - l.tall}%" width="${l.widths[i]}%" height="${l.tall}%" overflow="visible"><svg viewBox="0 0 100 100" width="100%" height="100%" preserveAspectRatio="none" overflow="visible"><use href="#cup-${cup}"/></svg><g opacity="${WORDS}">${lettering}</g></svg></g>`
    }).join('')
    return `<g class="lay ${l.name}">${workers(now.crew, l.crew, header)}<svg y="-${FOOT}" width="100%" height="100%" overflow="visible">${cups}</svg></g>`
  }).join('')
  const css = LAYOUTS.map((l, i) => {
    const above = LAYOUTS[i - 1]
    return `@media (min-width:${l.from}px)${above === undefined ? '' : ` and (max-width:${above.from - 0.02}px)`}{.${l.name}{display:inline}${l.crew < 200 ? '.info{display:none}' : ''}}`
  }).join('\n')
  return {
    defs: `<clipPath id="body"><path d="${BODY}Z"/></clipPath>${CUPS.map(cup => cupOf(cup, now, was)).join('')}${words.map(w => w.slime.defs).join('')}${header.defs}`,
    css: `.lay{display:none}\n${css}`,
    layouts,
  }
}

/**
 * The still picture. `was` is what it showed before: a bar that rose has just been poured, so its number
 * comes back, and a bar that fell drains down to its level. Nothing else moves but the workers.
 */
export function drawBars(now: Levels, was: Levels = now): string {
  const { defs, css, layouts } = scene(now, was)
  return `<svg xmlns="http://www.w3.org/2000/svg" width="100%" height="100%"><style>
text{font-family:system-ui,sans-serif;font-size:12.5px;fill:#c8d3e3;stroke:#000;stroke-opacity:.6;stroke-width:3px;paint-order:stroke}
.gain{opacity:0;animation:gain 5s ease-in 1}
.drain{animation:drain 1.4s ease-in-out 1}
@keyframes drain{from{transform:translateY(var(--from))}}
.back{animation:back .7s ease-in 1}
@keyframes back{from{opacity:0}}
@keyframes gain{0%,70%{opacity:1}100%{opacity:0}}
.face{font-size:40px;stroke:none}
.tool{font-size:24px;stroke:none}
.job{font-size:13px;font-weight:700;fill:#7fd4ff}
.bob{animation:bob 2.4s steps(6) infinite alternate}
.work{animation:work .9s steps(4) infinite alternate}
@keyframes bob{to{transform:translateY(-3px)}}
@keyframes work{from{transform:rotate(-14deg)}to{transform:rotate(16deg)}}
${css}
${SLIME_CSS}
</style><defs>${SLIME_DEFS}${defs}</defs><rect width="100%" height="100%" fill="#000"/>${layouts}</svg>`
}
