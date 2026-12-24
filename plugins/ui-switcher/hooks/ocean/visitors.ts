// Visitors drawn by Meta AI, facing right, centred on 0,0.
// Neighbouring arms share one moving group, since every moving part costs CPU.
const part = (cls: string, x: number, y: number, delay: number, art: string) =>
  `<g class="${cls}" style="transform-origin:${x}px ${y}px;--d:-${delay}s">${art}</g>`

type Tint = { id: string; light: string; deep: string; line: string; frill: string; pale: string; mark: string }

const jelly = (t: Tint) => `<defs><linearGradient id="${t.id}-bell" x2="0" y2="1"><stop offset="0" stop-color="${t.light}"/><stop offset="1" stop-color="${t.deep}"/></linearGradient>
<g id="${t.id}"><g fill="none" stroke="${t.line}" stroke-width="4" stroke-linecap="round">
${part('tentacle', -18, 4, 0.4, '<path d="M-28 2q-5 14 0 28q4 14 0 28" opacity=".75"/><path d="M-18 4q5 14 0 28q-4 14 0 30M-8 4q-5 16 0 32q4 14 0 30" opacity=".8"/>')}
${part('tentacle', 18, 4, 2.1, '<path d="M28 2q5 14 0 28q-4 14 0 28" opacity=".75"/><path d="M18 4q-5 14 0 28q4 14 0 30M8 4q5 16 0 32q-4 14 0 30" opacity=".8"/>')}
${part('tentacle', 0, 4, 3.6, `<path d="M-7 3c-8 10 3 15-3 25s1 16-4 24c8-1 13-9 11-19s-7-18-4-30zM7 3c8 10-3 15 3 25s-1 16 4 24c-8-1-13-9-11-19s7-18 4-30z" fill="${t.frill}" stroke-width="1" opacity=".9"/><path d="M-4 4c-5 12 5 17 0 29s-2 15 2 23c6-7 6-16 3-25s-4-17-5-27z" fill="${t.pale}" stroke-width="1" opacity=".95"/>`)}
</g>
<path d="M-34 4C-34-18-20-34 0-34C20-34 34-18 34 4C28-2 22 8 16 3C10-2 5 8 0 3C-5-2-10 8-16 3C-22-2-28 8-34 4Z" fill="url(#${t.id}-bell)" opacity=".92"/>
<path d="M-25-12q5-16 28-18-18 4-25 22-3 1-3-4z" fill="#fff" opacity=".55"/>
<path d="M-16-16q8-8 16 0 8-8 16 0-8 5-16 1-8 4-16-1zm2 10q7 6 14 0 7 6 14 0-7 4-14 1-7 3-14-1z" fill="${t.mark}" opacity=".45"/>
</g></defs>`

export const JELLIES =
  jelly({ id: 'jellyfish', light: '#ffddee', deep: '#ee77aa', line: '#f0a0bf', frill: '#f9c3d7', pale: '#fff0f6', mark: '#d94f8b' }) +
  jelly({ id: 'jellyfish-blue', light: '#ddefff', deep: '#6fa8e6', line: '#a0cbf0', frill: '#c3def9', pale: '#f0f7ff', mark: '#3f78c9' })

export const SQUID = `<defs><linearGradient id="squid-body" x2="0" y2="1"><stop offset="0" stop-color="#ee88aa"/><stop offset="1" stop-color="#994455"/></linearGradient></defs>
${part('tentacle', -26, -5, 0.6, '<path d="M-25-11q-20-13-39-11 11 6 38 16-2-2 1-5zM-27-3q-21-4-39 1 11 5 39 4-2-2 0-5z" fill="#b8546e"/><path d="M-26-7q-21-9-40-6 11 6 39 11-2-2 1-5z" fill="#c96a82"/><path d="M-26-1C-40 0-50-3-58-7" fill="none" stroke="#d98a9c" stroke-width="3" stroke-linecap="round"/><path d="M-58-7q-5-3-8 1 3 5 9 3 2-1-1-4z" fill="#a84a63"/>')}
${part('tentacle', -26, 5, 2.4, '<path d="M-27 1q-20 2-37 12 12 1 37-7-2-2 0-5z" fill="#c96a82"/><path d="M-26 6q-18 7-34 19 12-1 35-14-2-2-1-5z" fill="#b8546e"/><path d="M-25 4C-38 8-48 8-57 6" fill="none" stroke="#d98a9c" stroke-width="3" stroke-linecap="round"/><path d="M-57 6q-5-1-8 4 5 3 10-2 1-1-2-2z" fill="#a84a63"/>')}
<path d="M34-11q16-17 40-8-15 10-35 13-4-1-5-5zm0 22q16 17 40 8-15-10-35-13-4 1-5 5z" fill="#d98a9c" opacity=".85"/>
<path d="M-28-12q14-7 30 4 4 12-10 21-19 4-21-13 0-8 1-12zM-12-14q42-12 86 14-42 26-86 14-6-14 0-28z" fill="url(#squid-body)"/>
<path d="M-8-13q38-8 76 10-38-8-76-10zm2 26q36 6 70-8-34 7-70 8z" fill="#fff" opacity=".28"/>
<path d="M-11-14C-6-7-6 7-11 14" fill="none" stroke="#7e3049" stroke-width="2" opacity=".55"/>
<path d="M-20 13q-6 6-14 6 4-6 12-8zM-26-8q7-5 15 0-8-2-15 0z" fill="#8f3a54"/>
<path d="M8-8h.1M32 6h.1" stroke="#7e3049" stroke-width="3.6" stroke-linecap="round" opacity=".5"/>
<circle cx="-19" cy="-3" r="6.5" fill="#f4d58a"/><circle cx="-19" cy="-3" r="4.6" fill="#26313a"/><circle cx="-20.5" cy="-5" r="1.5" fill="#fff"/>`

export const SEAHORSE = `<defs><linearGradient id="seahorse-body"><stop offset="0" stop-color="#c96a35"/><stop offset=".55" stop-color="#eda64f"/><stop offset="1" stop-color="#f7c873"/></linearGradient></defs>
${part('fin', -13, 3, 0, '<path d="M-13-3C-19-8-22-7-22-2C-20 3-22 8-20 14C-16 12-13 8-12 3C-12 0-12-2-13-3Z" fill="#f2b04e" opacity=".75"/><path d="M-13 2L-21-3M-13 4L-21 4M-13 6L-19 12" fill="none" stroke="#b85c2c" stroke-width="1.2" opacity=".6"/>')}
<path d="M2-25C-5-31-9-30-10-25C-8-19-3-16 3-17C5-20 4-23 2-25Z" fill="#f2b04e" opacity=".8"/>
<path d="M27-36L42-34L42-29L27-27C22-20 20-12 22-3C25 9 25 24 20 37C17 47 17 58 22 67C26 74 34 73 35 65C36 58 29 53 23 56C27 60 25 66 19 65C12 64 8 55 9 45C10 34 4 25-3 17C-11 8-15-3-13-15C-12-25-6-34 3-38L1-44L8-40L10-46L15-40L20-45L21-38C24-37 26-37 27-36Z" fill="url(#seahorse-body)"/>
<path d="M18-20C22-8 23 8 19 24C16 35 15 47 18 58C13 46 12 32 14 18C15 4 16-9 18-20Z" fill="#ffe0a3" opacity=".65"/>
<path d="M-11-18C-3-13 8-12 19-16M-13-4C-4 1 9 1 22-3M-10 11C0 16 12 16 23 11M-3 25C6 29 15 28 21 24M7 39C12 42 17 42 20 39M10 52C14 55 19 55 23 52" fill="none" stroke="#a65327" stroke-width="1.6" opacity=".5"/>
<path d="M-13-14l-7-3 5 8zm0 13l-8-1 6 7zm5 15l-8 2 8 5zM3-38l-6-5 1 8z" fill="#c96a35"/>
<path d="M27-36l2 9M33-35l1 7M38-34l0 6" stroke="#a65327" stroke-width="1.3" opacity=".55"/>
<circle cx="42" cy="-31.5" r="1.6" fill="#8a431f"/><circle cx="16" cy="-32" r="4.6" fill="#f7c873"/><circle cx="16.5" cy="-32" r="3" fill="#26313a"/><circle cx="15.5" cy="-33.2" r="1" fill="#fff"/>
<path d="M8-24c4 3 9 3 13 0-4 5-9 5-13 0z" fill="#c96a35" opacity=".65"/>`

export const PUFFER = `<defs><linearGradient id="pufferfish-body" x2="0" y2="1"><stop offset="0" stop-color="#a9b95c"/><stop offset="1" stop-color="#f4e6ae"/></linearGradient></defs>
<g class="tail" style="transform-origin:-31px 0px;--t:.8s"><path d="M-30-6C-36-13-41-15-42-11C-40-4-40 4-42 11C-40 15-35 13-30 6C-32 2-32-2-30-6Z" fill="#c9b95e"/><path d="M-32 0L-41-9M-32 0L-41 0M-32 0L-41 9" stroke="#8f8438" stroke-width="1.3" opacity=".6"/></g>
<path d="M-24-24l-4-8 10 3zM-12-32l-2-6 9 4zM2-35l0-3 7 5zM14-30l4-6 2 9zM-31-12l-7-4 5 11zM-33 6l-6 2 8 5zM-22 27l-4 8 11-4zM-8 34l-1 4 9-3zM7 34l3 4 4-7zM20 26l6 6-2-12z" fill="#fff2c9"/>
<path d="M-24-22C-22-34-14-38-2-34C-10-30-18-26-24-22ZM-24 22C-22 34-14 38-2 34C-10 30-18 26-24 22Z" fill="#b7a94f" opacity=".85"/>
<path d="M-32 0C-32-22-16-36 4-36C22-36 32-20 32-4C32 3 28 7 24 10C26 24 14 36-2 36C-20 36-32 20-32 0Z" fill="url(#pufferfish-body)"/>
<path d="M-26 14C-14 27 8 30 22 18C14 31-4 36-17 29C-24 25-28 20-26 14ZM-24-18C-12-30 8-33 20-24C6-27-12-25-24-18Z" fill="#fff" opacity=".5"/>
<path d="M-18-14h.1M8-12h.1M-22 4h.1M-4-24h.1M-8 12h.1M14 16h.1" stroke="#6f7d35" stroke-width="5" stroke-linecap="round" opacity=".5"/>
<path d="M-14-20l-3-5 7 2zM-2-14l-2-6 7 3zM-20-2l-6-3 7-2zM-12 20l-5 4 8 0zM4 24l-3 5 8-2z" fill="#fff2c9" opacity=".9"/>
<path d="M3 5C-4 12-11 18-18 20C-13 11-5 5 3 5Z" fill="#e8d98a" opacity=".85"/><path d="M1 7L-14 17M2 9L-10 19" stroke="#a99a45" stroke-width="1.2" opacity=".6"/>
<path d="M12-18C8-9 8 3 12 12" fill="none" stroke="#7c8a3d" stroke-width="1.8" opacity=".55"/>
<circle cx="19" cy="-15" r="6" fill="#f7e7a8"/><circle cx="20" cy="-15" r="4" fill="#26313a"/><circle cx="18.5" cy="-16.8" r="1.4" fill="#fff"/>
<path d="M12-22q7-4 14 2-7-2-14-2z" fill="#7c8a3d"/><path d="M25-1q5-4 7 1 0 5-7 3 2-2 0-4z" fill="#e8a37c"/><path d="M26 1h6" stroke="#9c5a38" stroke-width="1.4"/>`

/** The rock stays put; only the eel leans in and out behind it. */
export const EEL = `<defs><linearGradient id="moray-eel-body"><stop offset="0" stop-color="#5d6f3d"/><stop offset="1" stop-color="#b3ba7d"/></linearGradient></defs>
<path d="M-8 40L-4 22L12 16L24 24L40 18L58 26L58 40Z" fill="#6b6257"/>
${part('lurk', 28, 40, 0, `<path d="M15 40C11 20 15 0 27-15C35-25 46-31 55-29L58-24L46-17L57-11C50-4 43 1 41 12C40 21 41 31 43 40Z" fill="url(#moray-eel-body)"/>
<path d="M27-15C20-2 18 14 21 30C17 15 19-1 27-15Z" fill="#42512c" opacity=".65"/>
<path d="M40 8C42 18 43 29 43 40L34 40C36 28 38 17 40 8Z" fill="#d8dcab" opacity=".55"/>
<path d="M27-15C18-6 13 6 13 20L8 18C10 4 17-8 27-15Z" fill="#a9b56f" opacity=".8"/>
<path d="M29-6h.1M24 8h.1M34-20h.1" stroke="#42512c" stroke-width="5" stroke-linecap="round" opacity=".45"/>
<path d="M46-17L58-24L57-11C53-13 49-15 46-17Z" fill="#6e2f35"/><path d="M49-19l2 4 2-5 2 4 2-5M50-13l2-3 2 3 2-3" fill="#fff8e6"/>
<path d="M38-27C45-31 52-31 58-27" fill="none" stroke="#42512c" stroke-width="1.6" opacity=".55"/>
<circle cx="42" cy="-24" r="3.4" fill="#e8c766"/><circle cx="42.5" cy="-24" r="2" fill="#26313a"/><circle cx="41.5" cy="-25.2" r=".7" fill="#fff"/>
<path d="M53-29q1-4 5-5-1 4-4 6z" fill="#87985a"/><circle cx="50" cy="-28" r="1.2" fill="#42512c"/><ellipse cx="31" cy="2" rx="2.2" ry="3.2" fill="#33401f" opacity=".7"/>`)}
<path d="M-8 40L-6 27L8 20L20 27L32 21L46 27L58 24L58 40Z" fill="#5d564d"/>
<path d="M-6 27L8 20L14 30L4 40L-8 40ZM32 21L46 27L42 40L28 40Z" fill="#776d60" opacity=".85"/>
<path d="M8 20L20 27L16 34L6 30ZM46 27L58 24L58 34L48 36Z" fill="#a29888" opacity=".8"/>
<path d="M2 32l8-4M24 31l7-5M45 33l7-3" stroke="#403a33" stroke-width="1.4" opacity=".55"/>
<path d="M14 27q4-4 9 0-4 3-9 0z" fill="#6f8f5a" opacity=".8"/>`
