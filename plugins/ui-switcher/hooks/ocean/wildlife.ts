// Small life that is there at any context level. Drawn facing right, centred on 0,0.
import { fish } from './fish'
import type { Kind } from './fish'
import { EEL, JELLIES, PUFFER, SEAHORSE, SQUID } from './visitors'

type Anim = (name: string, secs: number, offset?: number, ease?: string) => string
type Swim = (art: string, y: number, secs: number, offset: number, scale?: number, rest?: number) => string

const COLORS = ['#9fd0dd', '#86bfd3', '#b8dde4', '#e8c766', '#7fb0cf']

/** A loose school: each fish has its own lane, timing and wobble. */
export function school(count: number, y: number, secs: number, offset: number, anim: Anim): string {
  let out = ''
  for (let i = 0; i < count; i++) {
    const lag = ((i * 37) % 29) / 5
    const lane = y + ((i * 53) % 130) - 65
    const size = Number((0.75 + ((i * 7) % 5) * 0.12).toFixed(2))
    out += `<g transform="translate(0 ${lane})"><g transform="translate(${700 + ((i * 61) % 260)} 0)" style="${anim('patrol', secs, offset + lag)}"><g style="${anim(i % 2 ? 'dart' : 'drift', 3.5 + ((i * 11) % 9) * 0.6, i * 1.7, 'ease-in-out')}">${fish('sardine', COLORS[(i * 3) % 5] ?? '#9fd0dd', size, i)}</g></g></g>`
  }
  return out
}

/** Fish on their own errands, each at its own pace and depth. */
function loners(anim: Anim, pace: number): string {
  const list: [Kind, string, number, number, number, number][] = [
    ['reef-fish', '#f0b24a', 300, 71, 11, 1],
    ['tang', '#3f7fe0', 520, 49, 30, 1.25],
    ['reef-fish', '#a9b8f5', 640, 88, 60, 0.8],
    ['tang', '#f2d14b', 140, 57, 48, 0.95],
    ['sardine', '#e8745c', 585, 43, 22, 1.6],
  ]
  return list.map(([id, fill, y, secs, off, size], i) =>
    `<g transform="translate(0 ${y})"><g transform="translate(${260 + i * 260} 0)" style="${anim('patrol', secs * pace, off)}"><g style="${anim('drift', 6 + i, i * 2, 'ease-in-out')}">${fish(id, fill, size, i + 2)}</g></g></g>`).join('')
}

function seabed(anim: Anim): string {
  let arms = ''
  for (let i = 0; i < 9; i++) arms += `<g style="transform-origin:${i * 9 - 36}px 0px;${anim('sway', 3 + (i % 4) * 0.7, i, 'ease-in-out')}"><path d="M${i * 9 - 36} 4 q${(i - 4) * 2} -20 ${(i - 4) * 4} -36" stroke="${i % 2 ? '#d58ac0' : '#b86aa8'}" stroke-width="8" stroke-linecap="round" fill="none"/></g>`
  const clown = (off: number) => `<g style="${anim('peek', 7, off, 'ease-in-out')}"><g transform="translate(0 -46)">${fish('clownfish', '#f58220', 1, off + 1)}</g></g>`
  const crab = `<path d="M-20 4 l-14 10 M-16 8 l-9 12 M20 4 l14 10 M16 8 l9 12 M-20 -4 l-14 -10 M20 -4 l14 -10" stroke="#b9503c" stroke-width="4" stroke-linecap="round"/><ellipse rx="23" ry="14" fill="#d2654c"/><circle cx="-37" cy="-17" r="7" fill="#d2654c"/><circle cx="37" cy="-17" r="7" fill="#d2654c"/><path d="M-7 -12 v-8 M7 -12 v-8" stroke="#b9503c" stroke-width="3"/><circle cx="-7" cy="-21" r="3" fill="#07121a"/><circle cx="7" cy="-21" r="3" fill="#07121a"/>`
  return `<g transform="translate(420 846)">${arms}${clown(0)}${clown(3.4)}</g>
<g transform="translate(1090 846)"><g style="${anim('scuttle', 26, 5, 'ease-in-out')}"><g transform="scale(.8)">${crab}</g></g></g>
<path transform="translate(525 874) rotate(12)" d="M0 -17 L5 -5 L17 -5 L7 3 L11 16 L0 8 L-11 16 L-7 3 L-17 -5 L-5 -5 Z" fill="#e59a5a" stroke="#e59a5a" stroke-width="5" stroke-linejoin="round"/>`
}

const VISITORS: ((anim: Anim, swim: Swim) => string)[] = [
  anim => JELLIES + ([[210, 290, 'jellyfish', 1.35], [345, 430, 'jellyfish-blue', 1], [1390, 260, 'jellyfish-blue', 1.2]] as const).map(([x, y, id, size], i) => `<g transform="translate(${x} ${y})"><g style="${anim('jet', 11 + i * 3, i * 4, 'ease-in-out')}"><use href="#${id}" transform="scale(${size})"/></g></g>`).join(''),
  anim => `<g transform="translate(1110 670)"><g style="${anim('jet', 14, 2, 'ease-in-out')}"><g transform="scale(1.15)">${SEAHORSE}</g></g></g>`,
  (_, swim) => swim(SQUID, 370, 37, 9, 1.2, 500),
  () => `<g transform="translate(222 826) scale(1.35)">${EEL}</g>`,
  (_, swim) => swim(PUFFER, 480, 83, 25, 1.1, 1080),
  (_, swim) => [0, 1, 2].map(i => swim(fish('reef-fish', ['#f5e08a', '#f2f2f2', '#f0a050'][i] ?? '#fff', 1.1, i), 250 + i * 55, 66, 14 + i * 1.6, 1 - i * 0.12, 980 - i * 80)).join(''),
]

/** Always-there life, plus three visitors that change with `visit`. */
export function wildlife(visit: number, anim: Anim, swim: Swim, pace: number): string {
  const n = VISITORS.length
  const picks = [visit % n, (visit + 2) % n, (visit + 3) % n]
  return seabed(anim) + loners(anim, pace) + picks.map(i => VISITORS[i]?.(anim, swim) ?? '').join('')
}
