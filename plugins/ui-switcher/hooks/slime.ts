// Dripping letters. A drawing here can hold no font file, so each letter is a few thick round strokes
// on a grid 10 wide and 14 tall, melted together, with drips hanging from its lowest points.
type Glyph = readonly [path: string, drips: readonly number[], width?: number]
const GLYPHS: Record<string, Glyph> = {
  A: ['M1 13L5 1L9 13M2.6 9H7.4', [1, 9]],
  C: ['M9 3Q8 1 5 1Q1 1 1 7Q1 13 5 13Q8 13 9 11', [5, 3.5]],
  D: ['M1 1V13H4Q9 13 9 7Q9 1 4 1Z', [2, 5]],
  E: ['M9 1H1V13H9M1 7H7', [3, 7.5]],
  G: ['M9 3Q8 1 5 1Q1 1 1 7Q1 13 5 13Q9 13 9 8H6', [5, 6.5]],
  H: ['M1 1V13M9 1V13M1 7H9', [1, 9]],
  K: ['M1 1V13M9 1L1 8M4 6L9 13', [1, 9]],
  L: ['M1 1V13H9', [3, 7.5]],
  M: ['M1 13V1L5 8L9 1V13', [1, 9]],
  N: ['M1 13V1L9 13V1', [1, 9]],
  O: ['M5 1Q9 1 9 7Q9 13 5 13Q1 13 1 7Q1 1 5 1Z', [4, 6]],
  R: ['M1 13V1H5Q9 1 9 4.2Q9 7.5 5 7.5H1M5 7.5L9 13', [1, 9]],
  S: ['M9 3Q8 1 5 1Q1 1 1 4Q1 7 5 7Q9 7 9 10Q9 13 5 13Q1 13 1 11', [4, 6]],
  T: ['M1 1H9M5 1V13', [5]],
  U: ['M1 1V9Q1 13 5 13Q9 13 9 9V1', [4, 6]],
  W: ['M0 1L2.5 13L5 5L7.5 13L10 1', [2.5, 7.5]],
  X: ['M1 1L9 13M9 1L1 13', [1, 9]],
  '0': ['M5 1Q9 1 9 7Q9 13 5 13Q1 13 1 7Q1 1 5 1Z', [4, 6]],
  '1': ['M2 4L5 1V13M2 13H8', [5, 3]],
  '2': ['M1 4Q1 1 5 1Q9 1 9 4Q9 7 1 13H9', [3, 7]],
  '3': ['M1 2Q3 1 5 1Q9 1 9 4Q9 7 4.5 7Q9 7 9 10Q9 13 5 13Q2 13 1 11.5', [5]],
  '4': ['M7 13V1L1 9H9.5', [7]],
  '5': ['M9 1H2L1.5 6.5Q3 5.5 5 5.5Q9 5.5 9 9.2Q9 13 5 13Q2 13 1 11.5', [4, 6]],
  '6': ['M8 1Q1 3 1 9Q1 13 5 13Q9 13 9 9.3Q9 6 5 6Q2 6 1 9', [4, 6]],
  '7': ['M1 1H9L4 13', [4]],
  '8': ['M5 7Q1 7 1 4Q1 1 5 1Q9 1 9 4Q9 7 5 7Q1 7 1 10Q1 13 5 13Q9 13 9 10Q9 7 5 7', [4, 6]],
  '9': ['M2 13Q9 11 9 5Q9 1 5 1Q1 1 1 4.7Q1 8 5 8Q8 8 9 5', [2]],
  '%': ['M9 1L1 13M.6 3a1.7 1.7 0 1 0 3.4 0a1.7 1.7 0 1 0 -3.4 0M6 11a1.7 1.7 0 1 0 3.4 0a1.7 1.7 0 1 0 -3.4 0', [1, 7.7]],
  $: ['M9 3.5Q8 2 5 2Q1 2 1 4.5Q1 7 5 7Q9 7 9 9.5Q9 12 5 12Q1 12 1 10.5M5 0V14', [5]],
  '+': ['M1 7H9M5 3V11', []],
  '-': ['M1 7H5', [], 6],
  ' ': ['', [], 4],
  '.': ['M1 12.6V13', [], 2],
}
const STROKE = 3.4
const GAP = 4.2
export const LINE = 24

const n1 = (v: number) => Number(v.toFixed(1))
const widthOf = (text: string) => [...text].reduce((w, c) => w + (GLYPHS[c]?.[2] ?? 10) + GAP, -GAP)

/** One line of slime as path data, centered on 0. Which letters drip, and how far, stays the same for a text. */
function line(text: string, scale: number, y: number, isDry: boolean): { letters: string; drips: string } {
  let x = -widthOf(text) / 2
  let letters = ''
  let hanging = ''
  ;[...text].forEach((c, i) => {
    const [path, drips, width = 10] = GLYPHS[c] ?? ['', [], 10]
    letters += `<path d="${path}" transform="translate(${n1(x * scale)} ${n1(y)}) scale(${scale})"/>`
    const seed = (c.charCodeAt(0) * 7 + i * 13) % 10
    const at = drips[seed % Math.max(1, drips.length)]
    if (!isDry && at !== undefined && seed < 7) {
      const long = 2.5 + (seed % 4) * 1.1
      hanging += `<path class="drip" d="M${n1((x + at) * scale)} ${n1(y + 13 * scale)}v${n1(long * scale)}"/><circle cx="${n1((x + at) * scale)}" cy="${n1(y + (13 + long) * scale)}" r="${n1(1.25 * scale)}"/>`
    }
    x += width + GAP
  })
  return { letters, drips: hanging }
}

type Lines = readonly { text: string; scale: number; isDry?: boolean; className?: string }[]
type Slime = { defs: string; at: (box: { x: string; y: string; width: string; height: string }, anchor?: string) => string }

/** Lines of slime in one color. `defs` goes into the drawing once; `at` shows it, as large as its box allows. */
export function slime(id: string, lines: Lines, color: string): Slime {
  const wide = Math.max(...lines.map(l => widthOf(l.text) * l.scale)) + 6
  let y = 3
  let letters = ''
  let drips = ''
  for (const l of lines) {
    const drawn = line(l.text, l.scale, y, l.isDry === true)
    const group = `<g${l.className === undefined ? '' : ` class="${l.className}"`}>`
    letters += `${group}${drawn.letters}</g>`
    drips += `${group}${drawn.drips}</g>`
    y += LINE * l.scale
  }
  return {
    defs: `<g id="l${id}"><title>${lines.map(l => l.text).join(' ')}</title>${letters}</g><g id="s${id}"><use href="#l${id}"/>${drips}</g>`,
    at: (box, anchor = 'xMidYMin') =>
      `<svg x="${box.x}" y="${box.y}" width="${box.width}" height="${box.height}" viewBox="${n1(-wide / 2)} 0 ${n1(wide)} ${n1(y)}" preserveAspectRatio="${anchor} meet" class="slime">` +
      `<use href="#s${id}" class="edge"/><use href="#s${id}" filter="url(#melt)" style="color:${color}"/><use href="#l${id}" class="shine"/></svg>`,
  }
}

export const SLIME_CSS = `.slime>use{fill:none;stroke:currentColor;stroke-width:${STROKE}px;stroke-linecap:round;stroke-linejoin:round}
.slime circle{fill:currentColor;stroke-width:var(--grow,0px)}
.slime .drip{stroke-width:calc(1.9px + var(--grow,0px))}
.slime .edge{color:#000;stroke-width:${STROKE + 2.4}px;--grow:2.4px}
.slime .shine{color:#fff;stroke-width:.7px;opacity:.45;transform:translate(-.7px,-.8px)}`
export const SLIME_DEFS = `<filter id="melt" x="-10%" y="-10%" width="120%" height="125%"><feGaussianBlur stdDeviation=".85"/><feColorMatrix values="1 0 0 0 0 0 1 0 0 0 0 0 1 0 0 0 0 0 16 -6.2"/></filter>`
