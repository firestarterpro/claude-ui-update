// Fish drawn by Meta AI, facing right, centred on 0,0. Used as <use href="#sardine" fill="...">.
// Parts with no fill take the fish's color; fins are that color with a dark wash over it.
const fin = (d: string, wash: number) => `<path d="${d}"/><path d="${d}" fill="#000" opacity="${wash}"/>`

export const FISH_DEFS = `
<g id="sardine">
<g class="tail" style="transform-origin:-16px 0px">${fin('M-15-2L-26-9c4 5 4 13 0 18l11-7c-2-2-2-2 0-4z', 0.24)}</g>
${fin('M-4-7l5-2 3 3c-3 1-6 1-8-1zm2 14l5 2 3-3c-3-1-6-1-8 1z', 0.22)}
<path d="M-16 0c6-6 18-8 26-5 5 2 8 4 8 5s-4 5-10 7c-8 2-18-1-24-7z"/>
<path d="M-14-1c8-5 20-6 28-2-8-1-20 0-28 2z" fill="#000" opacity=".18"/>
<path d="M-13 2c9 4 20 4 28-1-5 5-15 7-22 5-3-1-5-2-6-4zM5 3c-3 3-5 4-7 4 2-3 5-5 7-4z" fill="#fff" opacity=".42"/>
<path d="M8-5c-2 3-2 7 0 10M-12 0h18M15 2c1 0 2-1 3-2" fill="none" stroke="#000" opacity=".25"/>
<circle cx="12.5" cy="-2" r="1.7" fill="#07121a"/><circle cx="13" cy="-2.6" r=".55" fill="#fff"/>
</g>
<g id="reef-fish">
${fin('M-5-22q-13-16-25-16q10 7 18 28q1-5 7-12zm0 44q-13 16-25 16q10-7 18-28q1 5 7 12z', 0.24)}
<g class="tail" style="transform-origin:-14px 0px">${fin('M-13-4L-29-11c3 7 3 15 0 22l16-7c-2-3-2-5 0-8z', 0.24)}</g>
<path d="M-14 0c0-16 10-24 20-22 9 2 15 10 17 19 1 7-3 18-12 23-11 6-25-4-25-20z"/>
<path d="M-9-17q4 17 0 34-4-17 0-34zM4-21q4 20 0 41-4-20 0-41z" fill="#000" opacity=".4"/>
<path d="M-13-8q14-10 32-3-18-3-32 3zm23 11q-10 12-23 17 9-11 23-17z" fill="#fff" opacity=".38"/>
<path d="M13-14c-3 7-3 19 0 27M19 2c2 0 3-1 4-3" fill="none" stroke="#000" opacity=".28"/>
<circle cx="16" cy="-8" r="2.1" fill="#07121a"/><circle cx="16.7" cy="-8.7" r=".7" fill="#fff"/>
</g>
<g id="tang">
<g class="tail" style="transform-origin:-16px 0px">${fin('M-15-3L-28-18c4 10 4 26 0 36l13-15c-2-2-2-4 0-6z', 0.24)}</g>
<path d="M-16 0c1-11 11-18 22-17 10 1 17 9 18 16 0 6-6 15-16 18C-4 20-16 12-16 0z"/>
<path d="M-14-4c6-10 19-14 29-9-10-1-22 2-29 9zm0 10c7 9 20 12 30 6-11 2-23 0-30-6zm2-8c10-5 21-4 28 2-8 1-19 1-28-2z" fill="#000" opacity=".2"/>
<path d="M-10-9c12-4 24 0 30 7-8-4-20-5-30-7zm1 19c11 4 22 1 28-5-8 3-19 4-28 5zM7 2q-7 8-14 9 4-6 14-9zM-16 0l4-2-1 4z" fill="#fff" opacity=".45"/>
<path d="M12-11c-3 6-3 15 0 21M20 3c2 0 3-1 4-3" fill="none" stroke="#000" opacity=".28"/>
<circle cx="16" cy="-5" r="2" fill="#07121a"/><circle cx="16.7" cy="-5.7" r=".65" fill="#fff"/>
</g>
<g id="clownfish">
<g class="tail" style="transform-origin:-14px 0px"><path d="M-13-5c-5-4-9-5-11-3 2 5 2 11 0 16 3 2 7 1 11-3-2-3-2-7 0-10z" fill="#f58220" stroke="#222"/></g>
<path d="M-8-9q11-4 19 1-10-2-19-1zm1 18q10 4 18-2-9 3-18 2z" fill="#e56b12"/>
<path d="M-14 0c0-7 8-11 17-10 8 1 15 5 15 10s-7 10-16 11C-7 11-14 7-14 0z" fill="#f58220"/>
<path d="M7-10q2 10 0 20l4-1q2-9 0-18zM-3-10q2 10 0 20h5q2-10 0-20zM-14-5q2 5 0 10l4 2q1-7 0-14z" fill="#fff" stroke="#222"/>
<path d="M6 3C3 7 0 9-3 9 0 5 3 2 6 3z" fill="#ffb066"/>
<circle cx="14.5" cy="-3" r="1.8" fill="#07121a"/><circle cx="15.1" cy="-3.6" r=".6" fill="#fff"/>
<path d="M15 3q2 0 3-2-1 2-3 2z" fill="#07121a" opacity=".55"/>
</g>`

export type Kind = 'sardine' | 'reef-fish' | 'tang' | 'clownfish'

/** One fish. `beat` seeds its own tail timing; leave it out for a fish too small to need a tail beat. */
export function fish(kind: Kind, fill: string, size = 1, beat?: number): string {
  const tail = beat === undefined ? '--a:none' : `--t:${(0.55 + (beat % 5) * 0.09).toFixed(2)}s;--d:-${((beat * 0.37) % 1).toFixed(2)}s`
  return `<use href="#${kind}" transform="scale(${size})" fill="${fill}" style="${tail}"/>`
}
