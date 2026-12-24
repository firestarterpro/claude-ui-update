import type { Scene } from '../../types'
import { FISH_DEFS, fish } from './fish'
import { SHARK, SHARK_DEFS } from './shark'
import { SEAHORSE } from './visitors'
import { school, wildlife } from './wildlife'

// Creatures are drawn facing right, centred on 0,0.

const FISH = (c: string) => fish('sardine', c)

const TURTLE = `
<g class="flap" style="transform-origin:20px 0px"><path d="M20 4 C40 30 30 62 -6 74 C-2 46 2 28 6 10 Z" fill="#4f7a55"/></g>
<path d="M-45 8 L-70 24 L-44 20 Z" fill="#4f7a55"/>
<ellipse rx="52" ry="30" fill="url(#shell)"/><path d="M-30 -8 L-8 -24 L18 -20 L30 -2 L14 14 L-18 14 Z M-8 -24 L-6 -30 M18 -20 L30 -26 M-30 -8 L-48 -8" stroke="#2c3f27" stroke-width="2.5" fill="none"/>
<path d="M46 -8 C66 -22 86 -12 82 0 C78 10 60 10 48 8 Z" fill="#5f8a62"/><circle cx="72" cy="-7" r="3" fill="#07121a"/>`

const RAY = `
<g class="wing"><path d="M40 0 C20 -18 -5 -22 -20 -62 C-30 -30 -36 -16 -52 -4 C-36 4 -28 14 -20 50 C-2 20 22 12 40 0 Z" fill="url(#skin)"/></g>
<path d="M-50 -3 C-90 0 -120 6 -160 4" stroke="#4d6472" stroke-width="2.5" fill="none"/><circle cx="26" cy="-5" r="2.5" fill="#07121a"/>`

const WHALE = `
<g class="tail" style="transform-origin:-170px 0px"><path d="M-170 -6 C-210 -8 -225 -30 -260 -36 C-245 -12 -240 -6 -228 0 C-242 8 -248 18 -258 34 C-226 28 -205 8 -170 8 Z" fill="#27465c"/></g>
<path d="M-176 -6 C-100 -44 20 -70 140 -52 C200 -40 232 -10 224 10 C200 46 90 58 0 46 C-70 36 -130 16 -176 8 Z" fill="#27465c"/>
<path d="M-60 32 C20 30 120 24 222 12 C196 44 90 58 0 46 Z" fill="#7d9bab"/>
<path d="M50 40 C40 75 10 100 -30 108 C-6 82 6 62 8 40 Z" fill="#1f3a4e"/>
<path d="M224 6 C190 18 160 16 130 8" stroke="#122a3a" stroke-width="3" fill="none"/><circle cx="150" cy="-6" r="4" fill="#05101a"/>`

const PENGUIN = `<ellipse rx="34" ry="14" fill="#16222c"/><ellipse cx="4" cy="5" rx="28" ry="8" fill="#e8eef0"/><circle cx="32" cy="-3" r="11" fill="#16222c"/><path d="M41 -4 L58 -1 L41 2 Z" fill="#e59a3a"/><circle cx="35" cy="-6" r="2" fill="#fff"/><path d="M-4 -8 L-30 -30 L-14 -4 Z M-30 2 L-48 -4 L-46 8 Z" fill="#16222c"/>`

export function draw(s: Scene, now: number): string {
  const pace = [1, 0.72, 0.52][s.busy] ?? 1
  // Negative delay from the wall clock, so a redraw carries on where it was.
  const anim = (name: string, secs: number, offset = 0, ease = 'linear') =>
    `animation:${name} ${secs.toFixed(1)}s ${ease} -${((now / 1000 + offset) % secs).toFixed(2)}s infinite`
  const swim = (art: string, y: number, secs: number, offset: number, scale = 1, rest = 400) =>
    `<g transform="translate(0 ${y})"><g transform="translate(${rest} 0)" style="${anim('patrol', secs * pace, offset)}"><g style="${anim('bob', 7, offset, 'ease-in-out')}"><g transform="scale(${scale})">${art}</g></g></g></g>`

  const water = [
    ['#2a86a8', '#0d4766', '#05202f'],
    ['#5b5f8f', '#233457', '#0a1428'],
    ['#27424f', '#122732', '#050f16'],
  ][s.mood] ?? []

  let bait = ''
  if (s.busy === 2) {
    for (let i = 0; i < 28; i++) {
      const a = i * 2.4
      const r = 18 + (i * 37) % 70
      bait += `<g transform="translate(${(Math.cos(a) * r).toFixed(0)} ${(Math.sin(a) * r * 0.7).toFixed(0)}) rotate(${((a * 57.3 + 90) % 360).toFixed(0)}) scale(.55)">${FISH('#cfe8ee')}</g>`
    }
    bait = `<g transform="translate(1220 250)"><g style="${anim('swirl', 6)}">${bait}</g></g>`
  }

  let life = swim(SHARK, 215, 46, 4, 1, 330) + wildlife(s.visit ?? 0, anim, swim, pace) + school(s.stage >= 1 ? 20 : 11, 430, 62 * pace, 20, anim)
  if (s.stage >= 2) life += swim(`<g transform="translate(-20 52)">${FISH('#7b8d96')}</g><g transform="translate(60 58) scale(.8)">${FISH('#7b8d96')}</g>`, 215, 46, 4, 1, 330)
  if (s.stage >= 3) life += swim(TURTLE, 590, 95, 40, 1, 1180)
  if (s.stage >= 4) life += swim(RAY, 330, 70, 52, 0.95, 1350) + swim(RAY, 395, 70, 49, 0.6, 1210)
  if (s.stage >= 6) life += swim(SHARK, 660, 58, 33, 0.62, 640) + swim(WHALE, 130, 130, 10, 0.9, 1250)
  if (s.stage >= 5) {
    let arms = ''
    for (let i = 0; i < 6; i++) {
      const x = -40 + i * 16
      arms += `<g style="transform-origin:${x}px 0px;${anim('sway', 4 + (i % 3), i, 'ease-in-out')}"><path d="M${x} 0 q ${-22 + i * 9} 34 ${-34 + i * 13} 46 q -8 10 4 12" stroke="#b0614f" stroke-width="10" stroke-linecap="round" fill="none"/></g>`
    }
    life += `<g transform="translate(1330 790)">${arms}<path d="M-46 4 C-60 -70 46 -82 44 -8 C44 8 30 14 0 12 C-28 14 -44 12 -46 4 Z" fill="#c26f5a"/><ellipse cx="-16" cy="-8" rx="7" ry="5" fill="#f2d9a0"/><ellipse cx="18" cy="-8" rx="7" ry="5" fill="#f2d9a0"/><path d="M-20 -8 h8 M14 -8 h8" stroke="#1a0c08" stroke-width="3"/></g>`
  }

  let rays = ''
  if (s.mood === 0) {
    for (let i = 0; i < 5; i++) rays += `<path d="M${180 + i * 300} -20 l90 0 l${-150 + i * 40} 760 l-200 0 Z" fill="url(#ray)" style="${anim('shimmer', 9 + i, i * 2, 'ease-in-out')}"/>`
  }

  let weeds = ''
  const weedX = [40, 80, 125, 170, 1480, 1525, 1565, 300, 1180]
  weedX.forEach((x, i) => {
    const h = 130 + ((i * 53) % 120)
    weeds += `<g style="transform-origin:${x}px 900px;${anim('sway', (5 + (i % 3)) * pace, i, 'ease-in-out')}"><path d="M${x} 900 q -26 ${-h / 3} 0 ${-h / 2} q 24 ${-h / 4} 0 ${-h / 2}" stroke="${i % 2 ? '#1f6b52' : '#2b7f5c'}" stroke-width="13" fill="none" stroke-linecap="round"/></g>`
  })

  // One animation per dot: grouping them makes screen-sized layers, which cost far more GPU.
  let bubbles = ''
  const count = 7 + s.busy * 5
  for (let i = 0; i < count; i++) {
    bubbles += `<g transform="translate(${(i * 211 + 90) % 1600} 0)"><circle cy="${(i * 137) % 860}" r="${3 + (i % 4)}" fill="none" stroke="#bfe6f0" stroke-opacity=".45" style="${anim('rise', (14 + (i % 7) * 2) * pace, i * 3)}"/></g>`
  }

  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 900" preserveAspectRatio="xMidYMid slice">
<style>
@keyframes patrol{0%{transform:translateX(-300px) scaleX(1)}49%{transform:translateX(1900px) scaleX(1)}50%{transform:translateX(1900px) scaleX(-1)}99%{transform:translateX(-300px) scaleX(-1)}100%{transform:translateX(-300px) scaleX(1)}}
@keyframes bob{0%,100%{transform:translateY(-14px)}50%{transform:translateY(16px)}}
@keyframes drift{0%,100%{transform:translate(-16px,-9px) rotate(-4deg)}35%{transform:translate(12px,10px) rotate(5deg)}70%{transform:translate(22px,-4px) rotate(-3deg)}}
@keyframes dart{0%,100%{transform:translate(0,8px) rotate(3deg)}40%{transform:translate(-20px,-6px) rotate(-3deg)}55%{transform:translate(34px,-12px) rotate(-7deg)}80%{transform:translate(18px,12px) rotate(6deg)}}
@keyframes peek{0%,100%{transform:translate(-14px,14px)}50%{transform:translate(16px,-8px)}}
@keyframes scuttle{0%,100%{transform:translateX(-90px)}20%,30%{transform:translateX(-10px)}55%,65%{transform:translateX(100px)}80%{transform:translateX(20px)}}
@keyframes jet{0%,100%{transform:translateY(26px)}40%{transform:translateY(-34px)}}
@keyframes tail{0%,100%{transform:scaleY(1) rotate(-5deg)}50%{transform:scaleY(.86) rotate(6deg)}}
@keyframes flap{0%,100%{transform:rotate(-20deg)}50%{transform:rotate(25deg)}}
@keyframes wing{0%,100%{transform:scaleY(1)}50%{transform:scaleY(.45)}}
@keyframes sway{0%,100%{transform:rotate(-5deg)}50%{transform:rotate(6deg)}}
@keyframes fin{0%,100%{transform:scaleX(1)}50%{transform:scaleX(.55)}}
@keyframes lurk{0%,100%{transform:scaleY(.76) rotate(-4deg)}45%,60%{transform:rotate(3deg)}}
@keyframes swirl{to{transform:rotate(360deg)}}
@keyframes rise{from{transform:translateY(120px)}to{transform:translateY(-900px)}}
@keyframes fall{from{transform:translateY(-760px)}to{transform:translateY(940px)}}
@keyframes shimmer{0%,100%{opacity:.25}50%{opacity:.7}}
@keyframes glow{0%,100%{opacity:.45}50%{opacity:1}}
@keyframes burst{0%{transform:scale(.1);opacity:0}15%{opacity:1}100%{transform:scale(1.4);opacity:0}}
@keyframes glide{0%{transform:translateX(-700px)}100%{transform:translateX(2300px)}}
@keyframes ink{0%{transform:scale(.1);opacity:.9}100%{transform:scale(2.2);opacity:0}}
.tail{animation:var(--a,tail) var(--t,${(1.6 * pace).toFixed(2)}s) ease-in-out var(--d,0s) infinite}
.tentacle{animation:sway 4.6s ease-in-out var(--d,0s) infinite}
.fin{animation:fin .7s ease-in-out infinite}
.lurk{animation:lurk 9s ease-in-out infinite}
.flap{animation:flap ${(3.2 * pace).toFixed(2)}s ease-in-out infinite}
.wing{animation:wing ${(3.6 * pace).toFixed(2)}s ease-in-out infinite}
</style>
<defs>${SHARK_DEFS}${FISH_DEFS}
<linearGradient id="sea" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${water[0]}"/><stop offset=".45" stop-color="${water[1]}"/><stop offset="1" stop-color="${water[2]}"/></linearGradient>
<linearGradient id="ray" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#bfefff" stop-opacity=".28"/><stop offset="1" stop-color="#bfefff" stop-opacity="0"/></linearGradient>
<linearGradient id="skin" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3f5563"/><stop offset=".55" stop-color="#6f8b99"/><stop offset="1" stop-color="#9db4be"/></linearGradient>
<radialGradient id="shell"><stop offset="0" stop-color="#8a9a52"/><stop offset="1" stop-color="#47603a"/></radialGradient>
</defs>
<rect width="1600" height="900" fill="url(#sea)"/>
${rays}
<path d="M0 820 C200 770 360 860 620 840 C900 815 1080 880 1320 820 C1450 790 1540 815 1600 805 L1600 900 L0 900 Z" fill="#0c2530"/>
<path d="M190 872 l40 -62 l30 26 l26 -48 l34 52 l44 -20 l22 52 Z M1230 868 l46 -52 l60 -10 l52 22 l40 40 Z" fill="#15333d"/>
<path d="M250 858 q-4 -40 -26 -52 M250 858 q4 -46 22 -62 M250 830 l-20 -10 M1440 848 q-6 -46 -32 -60 M1440 848 q6 -40 30 -52" stroke="#c4705f" stroke-width="9" stroke-linecap="round" fill="none"/>
${weeds}${life}${bait}${season(s.season, anim, swim)}${bubbles}${event(s)}
</svg>`
}

type Anim = (name: string, secs: number, offset?: number, ease?: string) => string
type Swim = (art: string, y: number, secs: number, offset: number, scale?: number, rest?: number) => string

function season(id: string, anim: Anim, swim: Swim): string {
  let out = ''
  const many = (n: number, f: (i: number) => string) => {
    for (let i = 0; i < n; i++) out += f(i)
  }
  const glows = ['', '', '', '']
  const orb = (x: number, y: number, r: number, c: string, i: number) => {
    glows[i % 4] += `<circle cx="${x}" cy="${y}" r="${r * 2.6}" fill="${c}" opacity=".18"/><circle cx="${x}" cy="${y}" r="${r}" fill="${c}"/>`
    return ''
  }

  if (id === 'christmas') {
    // Sunken wreck strung with glowing sea life, and falling marine snow.
    out += `<path d="M560 870 L640 790 L980 800 L1050 862 Z M760 800 L752 640 L766 640 L776 800 Z" fill="#102c36"/>`
    many(14, i => orb(600 + i * 32, 792 + ((i * 13) % 26) + i, 6, ['#ff5d52', '#46d17a', '#ffd35a'][i % 3] ?? '#fff', i))
    many(9, i => orb(758 - i * 14, 645 + i * 19, 4.5, ['#46d17a', '#ffd35a', '#ff5d52'][i % 3] ?? '#fff', i))
    many(9, i => orb(764 + i * 17, 645 + i * 18, 4.5, ['#ffd35a', '#ff5d52', '#46d17a'][i % 3] ?? '#fff', i + 2))
    many(26, i => `<g transform="translate(${(i * 173) % 1600} 0)"><circle cy="${(i * 97) % 700}" r="${2 + (i % 3)}" fill="#f4fbff" fill-opacity=".75" style="${anim('fall', 18 + (i % 9) * 2, i * 5)}"/></g>`)
  } else if (id === 'newyear') {
    many(4, i => {
      let sparks = ''
      for (let k = 0; k < 16; k++) sparks += `<circle cx="${(Math.cos(k * 0.393) * 90).toFixed(0)}" cy="${(Math.sin(k * 0.393) * 90).toFixed(0)}" r="4" fill="${['#8ff4ff', '#ffe28a', '#ff9ecb', '#b6ff9e'][i]}"/>`
      return `<g transform="translate(${250 + i * 370} ${200 + (i % 2) * 160})"><g opacity=".8" style="${anim('burst', 4.5, i * 1.1, 'ease-out')}">${sparks}</g></g>`
    })
  } else if (id === 'penguins') {
    many(5, i => swim(PENGUIN, 260 + i * 62, 30 + i * 2, i * 1.5, 0.9, 300 + i * 190))
  } else if (id === 'lunar') {
    many(8, i => swim(`<g transform="scale(1.6)">${FISH(i % 2 ? '#e8443a' : '#f0b93c')}</g>`, 300 + i * 48, 50, i * 2.2, 1, 200 + i * 160))
  } else if (id === 'valentine') {
    many(2, i => `<g transform="translate(${740 + i * 110} 690) scale(${i ? -1.2 : 1.2} 1.2)"><g style="${anim('bob', 6, i * 3, 'ease-in-out')}">${SEAHORSE}</g></g>`)
    many(10, i => orb(600 + i * 45, 840 - ((i * 31) % 40), 5, '#ff8fb8', i))
  } else if (id === 'whaleday') {
    out += swim(WHALE, 300, 120, 30, 1.1, 700) + swim(WHALE, 420, 120, 26, 0.45, 520)
  } else if (id === 'stpatrick' || id === 'spring' || id === 'easter' || id === 'earthday') {
    if (id === 'stpatrick') many(7, i => `<g transform="translate(${140 + i * 215} ${180 + ((i * 97) % 300)})"><g style="${anim('bob', 6 + (i % 4), i, 'ease-in-out')}"><path d="M-30 0 C-30 -44 30 -44 30 0 Z" fill="#6cf29a" opacity=".75"/><path d="M-18 0 q-8 30 2 58 M0 0 q8 34 -2 66 M18 0 q-6 30 6 56" stroke="#6cf29a" stroke-width="3" fill="none" opacity=".6"/></g></g>`)
    if (id === 'spring') many(9, i => swim(`<g transform="scale(.3)">${TURTLE}</g>`, 500 + ((i * 71) % 260), 40, i * 1.3, 1, 150 + i * 160))
    if (id === 'easter') many(30, i => orb(360 + i * 30, 852 - ((i * 47) % 50), 7, ['#ffc2d9', '#c9b8ff', '#b8f0d8', '#ffe9a8'][i % 4] ?? '#fff', i))
    if (id === 'earthday') many(40, i => orb((i * 191) % 1600, 812 + ((i * 29) % 60), 5, ['#ff7a66', '#ffb347', '#5fe0b0', '#b98cff'][i % 4] ?? '#fff', i))
  } else if (id === 'aprilfools') {
    many(6, i => swim(`<g transform="scale(2 -2)">${FISH('#f5a35c')}</g>`, 250 + i * 80, 40, i * 3, 1, 180 + i * 240))
  }
  return out + glows.map((g, k) => (g ? `<g style="${anim('glow', 3 + k * 0.7, k * 1.3, 'ease-in-out')}">${g}</g>` : '')).join('')
}

function event(s: Scene): string {
  if (s.event === 'done') {
    // One close pass, out of focus range of the text for only a few seconds.
    return `<g transform="translate(0 340)"><g transform="translate(-700 0)" opacity=".92" style="animation:glide 9s ease-in-out 1 forwards"><g transform="scale(2.3)">${SHARK}</g></g></g>`
  }
  if (s.event === 'error') {
    let puffs = ''
    for (let i = 0; i < 9; i++) puffs += `<circle cx="${((i * 47) % 130) - 65}" cy="${((i * 83) % 110) - 55}" r="${38 + (i % 3) * 16}" fill="#10061c" opacity=".7"/>`
    return `<g transform="translate(1300 700)"><g opacity="0" style="animation:ink 8s ease-out 1 forwards">${puffs}</g></g>`
  }
  return ''
}
