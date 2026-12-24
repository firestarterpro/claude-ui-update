import { abs, clamp, cos, exp, floor, fract, length, max, min, mix, picture, pow, px, shader, shapes, sin, size, smoothstep, sqrt, step, table, time, values, vec2, vec3, vec4 } from 'claude-code/shader'

// One pour, from the moment this starts: a stream falls from the top of the window into each cup that
// rose, splashes and settles. It lies over the drawing of the old levels and ends looking like the drawing
// of the new ones. The cups' places and strength repeat `layout.ts`, their shape `cups` in `bars.ts`.
const FOOT = 104
const STRENGTH = 0.55
const TAPER = 0.11

const HIT = 0.45 // the stream reaches the liquid
const STOP = 1.75 // the spout closes
const END = 2.1 // the last of it lands

// The new levels, and how far each bar rose: two steps of 0 to 15 to a number, as `packRises` writes them.
const v = values({ context: [0, 100], week: [0, 100], hours: [0, 100], cache: [0, 100], cost: [0, 100], riseA: [0, 1023], riseB: [0, 1023], riseC: [0, 1023] })

const riseOf = (n: number) => (n < 5.5 ? n : n < 6.5 ? 7 : n < 7.5 ? 10 : n < 8.5 ? 14 : n < 9.5 ? 20 : n < 10.5 ? 28 : n < 11.5 ? 38 : n < 12.5 ? 50 : n < 13.5 ? 65 : n < 14.5 ? 80 : 100)
const high = (n: number) => floor(floor(n / 4) / 16)
const low = (n: number) => floor(n / 4) - high(n) * 16

const hash = (n: number) => {
  const a = fract(n * 0.1031 + 0.137)
  return fract(a * (a + 33.33) * (a + 7.13) * 3.7)
}
const noise = (x: number) => {
  const i = floor(x)
  const f = fract(x)
  return mix(hash(i), hash(i + 1), f * f * (3 - 2 * f)) * 2 - 1
}
// The cups' places, as `LAYOUTS` and `placeOf` have them: context, cache, cost, limits, by the window's width.
const byWidth = (wide: number, mid: number, slim: number, phone: number) => (size.x > 1500 ? wide : size.x > 860 ? mid : size.x > 640 ? slim : phone)
const cupW = (i: number) => size.x * (i < 0.5 ? byWidth(0.15, 0.15, 0.115, 0.22) : i < 1.5 ? byWidth(0.095, 0.1, 0.085, 0.15) : i < 2.5 ? byWidth(0.145, 0.14, 0.11, 0.21) : byWidth(0.21, 0.215, 0.17, 0.32))
const gapW = (i: number) => (i / 3) * (size.x * byWidth(0.4, 0.395, 0.52, 0.1) - byWidth(584, 316, 314, 20))
const cupX = (i: number) => byWidth(300, 300, 300, 10) + gapW(i) + (i > 0.5 ? cupW(0) : 0) + (i > 1.5 ? cupW(1) : 0) + (i > 2.5 ? cupW(2) : 0)
const tallOf = (y: number) => y * byWidth(0.55, 0.34, 0.4, 0.4)

// Half a cup's width at a height, 0 at the rim to 1 at the foot, where the whole width is 1.
const halfAt = (y: number) => 0.5 - TAPER * y

const pour = picture(p => {
  const x = p.point.x
  const y = size.y - p.point.y
  const foot = size.y - FOOT

  // The cup this point is in. The limits' one has a wall down its middle, with the week on the left.
  const cup = x < cupX(1) - 6 ? 0 : x < cupX(2) - 6 ? 1 : x < cupX(3) - 6 ? 2 : 3
  const x0 = cupX(cup)
  const w = cupW(cup)
  const m = (x - x0) / w - 0.5 // across the cup
  let part = 0 // the side of the wall: -1, 1, or 0 where there is none
  let level = 0
  let rise = 0
  let danger = 0
  let light = vec3(0)
  let deep = vec3(0)
  if (cup < 0.5) {
    level = v.context; rise = high(v.riseA); danger = level
    light = vec3(0.122, 0.561, 1); deep = vec3(0.039, 0.247, 0.839)
  } else if (cup < 1.5) {
    level = v.cache; rise = low(v.riseB); danger = 100 - level
    light = vec3(0.902, 0.933, 0.984); deep = vec3(0.42, 0.49, 0.6)
  } else if (cup < 2.5) {
    level = v.cost; rise = high(v.riseC)
    light = vec3(0.553, 0.984, 0.89); deep = vec3(0.071, 0.522, 0.486)
  } else if (m < 0) {
    part = -1; level = v.week; rise = low(v.riseA); danger = level
    light = vec3(0.239, 0.388, 1); deep = vec3(0.043, 0.11, 0.525)
  } else {
    part = 1; level = v.hours; rise = high(v.riseB); danger = level
    light = vec3(0.498, 0.831, 1); deep = vec3(0.086, 0.451, 0.788)
  }
  if (danger >= 95) {
    light = vec3(1, 0.478, 0.361); deep = vec3(0.639, 0.071, 0.11)
  } else if (danger >= 80) {
    light = vec3(1, 0.812, 0.361); deep = vec3(0.722, 0.384, 0.039)
  }
  if (rise < 0.5) return vec4(0)

  const t = time
  const h = tallOf(size.y)
  const top = foot - h
  const room = w * (1 - 0.5 * abs(part)) // what the liquid has across
  const u = ((m - 0.225 * part) * w) / room // from the stream
  const fy = (y - top) / h
  const side = halfAt(clamp(fy, 0, 1))
  const rest = foot - h * clamp(level - riseOf(rise) * (1 - smoothstep(HIT, END + 0.15, t)), 0, 100) * 0.01
  const live = smoothstep(HIT, HIT + 0.2, t) * exp(-max(t - END, 0) * 2.4) * (1 - smoothstep(3.2, 3.8, t))
  const calm = 1 - live
  // 0 in the middle of the liquid, 1 at the glass or the wall.
  const span = clamp(abs(m - 0.5 * part * side) / (side * (1 - 0.5 * abs(part))), 0, 1)
  const dome = sqrt(1 - span * span)

  // Inside the glass, with its two round corners at the foot.
  const cx = max(0, (abs(m) - side + 0.045) / 0.045)
  const cy = max(0, (fy - 0.975) / 0.025)
  const isInside = rise > 0.5 && y > top && y < foot && abs(m) * w < side * w - 1 && abs(m) * w > 2.5 * abs(part) - 0.5 && (cy < 0.001 || cx * cx + cy * cy < 1)

  // The surface: rings from the stream, a slow slosh, a dent where it lands.
  const swell = clamp(room * 0.045, 4, 12) * live
  const dent = t < END ? exp(-u * u * 160) : 0
  const surface = rest - h * 0.016 * dome * calm + swell * (sin(abs(u) * 26 - t * 14) * exp(-abs(u) * 2.2) * 0.6 + sin(u * 3.14) * cos(t * 6.5) * 0.55 + noise(u * 9 + t * 4) * 0.25 + dent * 1.3)
  const depth = y - surface

  let color = vec3(0)
  let a = 0
  if (isInside) {
    const g = clamp((y - rest) / max(1, foot - rest), 0, 1)
    let wet = vec3(mix(light, deep, g))
    wet = vec3(wet + light * noise(x * 0.05 + noise(y * 0.03 + t * 2) * 2 + t) * noise(y * 0.045 - t * 2.5) * 0.22 * live * (1 - g))
    wet = vec3(wet * mix(1, 0.86 + 0.26 * dome, live) + 0.55 * exp(-max(depth, 0) * 0.35) * live)
    wet = vec3(wet + 0.5 * live * exp((-u * u * 70) / (1 + max(depth, 0) * 0.02) - max(depth, 0) / 90) * (0.6 + 0.4 * noise(y * 0.12 - t * 16 + x * 0.1)))
    // The lighter disc of the still surface.
    const disc = length(vec2(span / 0.84, (y - rest) / (h * 0.01)))
    wet = vec3(mix(wet, vec3(1), 0.35 * calm * smoothstep(1.04, 0.96, disc)))
    color = vec3(wet * smoothstep(-0.8, 0.8, depth) + light * 0.35 * exp(-abs(depth) * 0.045) * live * step(depth, 0))
    // Stripes, the glint and the quarter marks, as in the still cup.
    const isStripe = step(0.8, fy) * step(fy, 0.82) + step(0.835, fy) * step(fy, 0.875) + step(0.89, fy) * step(fy, 0.91)
    color = vec3(mix(color, vec3(1), 0.24 * isStripe))
    const lean = m / side
    color = vec3(mix(color, vec3(1), 0.16 * step(-0.82, lean) * step(lean, -0.74) * step(0.05, fy) * step(fy, 0.95)))
    const quarter = fract((1 - fy) * 4 + 0.5) - 0.5
    color = vec3(mix(color, vec3(1), 0.6 * step(abs(quarter) * h * 0.25, 1) * step(0.84, lean) * step(lean, 0.95) * step(0.1, fy) * step(fy, 0.9)))
    // It fades in over the old drawing, which takes the old lettering away.
    a = smoothstep(0, 0.25, t)
  }

  // The stream speeds up and thins as it falls.
  const pull = (2 * max(20, rest)) / (HIT * HIT)
  const late = max(0, t - STOP)
  const fall = clamp(y / max(20, rest), 0, 1)
  const head = 0.5 * pull * t * t
  let thick = clamp(room * 0.075, 5, 18) * mix(1, 0.55, sqrt(fall)) * (1 + 0.16 * sin(y * 0.05 - t * 26) * fall + 0.12 * noise(y * 0.09 - t * 34))
  thick = thick * smoothstep(0, 26, head - y + 6)
  if (t > STOP) thick = thick * smoothstep(-4, 40, y - 0.5 * pull * late * late)
  if (thick > 0.5 && y < surface + 3) {
    const q = (u - noise(y * 0.012 - t * 5) * 0.022 * fall) * room / thick
    const bend = sqrt(max(0, 1 - q * q))
    const shine = 0.75 * pow(max(0, 1 - abs(q + 0.42) * 2.6), 2) + 0.35 * pow(1 - bend, 3)
    const water = vec3(mix(deep, light, 0.45 + 0.5 * bend) + shine + light * 0.18 * noise(y * 0.07 - t * 30 + q * 2))
    const on = 0.94 * smoothstep(1, 0.86, abs(q))
    color = vec3(mix(color, water, on))
    a = max(a, on)
  }

  return vec4(vec3(clamp(color, 0, 1) * STRENGTH * a), a)
})

// Splash drops, thrown up and pulled back down, and bubbles rising under the stream: 18 to a cup.
// Each row, in the order of `BARS` here: context, week, hours, cache, cost: its cup, and its side of the wall.
const PLACES = table([[0, 0], [3, -1], [3, 1], [1, 0], [2, 0]])
const TINTS = table([[0.122, 0.561, 1], [0.239, 0.388, 1], [0.498, 0.831, 1], [0.902, 0.933, 0.984], [0.553, 0.984, 0.89]])
const EACH = 18
const DROPS = 10

const spray = shapes(
  { count: 1, instances: 5 * EACH, cover: 0.03, draw: 'points' },
  (_, n) => {
    const bar = floor(n / EACH + 0.001)
    const k = n - bar * EACH
    const place = PLACES.at(bar)
    const level = bar < 0.5 ? v.context : bar < 1.5 ? v.week : bar < 2.5 ? v.hours : bar < 3.5 ? v.cache : v.cost
    const rise = bar < 0.5 ? high(v.riseA) : bar < 1.5 ? low(v.riseA) : bar < 2.5 ? high(v.riseB) : bar < 3.5 ? low(v.riseB) : high(v.riseC)
    const t = time
    const x0 = cupX(place.x)
    const w = cupW(place.x)
    const room = w * (1 - 0.5 * abs(place.y))
    const foot = size.y - FOOT
    const top = foot - tallOf(size.y)
    const now = level - riseOf(rise) * (1 - smoothstep(HIT, END + 0.15, t))
    const rest = foot - (foot - top) * clamp(now, 0, 100) * 0.01
    const middle = x0 + w * (0.5 + 0.225 * place.y)
    const s = n * 3.1 + 1
    const isDrop = k < DROPS - 0.5
    const life = isDrop ? 0.55 + 0.35 * hash(s) : 0.7 + 0.7 * hash(s)
    const q = max(0, t - HIT) / life + hash(s + 1)
    const age = fract(q) * life
    const id = s + floor(q) * 5.3
    const born = t - age
    const side = hash(id) - 0.5
    const x = isDrop ? middle + side * room * 1.2 * age : middle + side * room * 0.4 + sin(t * 8 + s) * 3
    const y = isDrop ? rest - (70 + 110 * hash(id + 2)) * age + 260 * age * age : rest + 12 + 100 * (0.4 + hash(s + 2)) * (1 - fract(q))
    const r = isDrop ? 1.4 + 2.6 * hash(id + 4) : 2 + 3 * hash(s + 3)
    const isOut = rise > 0.5 && born >= HIT && born <= END && y > top - 60 && y < foot - 12 && abs(x - x0 - w * 0.5) < w * halfAt(clamp((y - top) / (foot - top), 0, 1)) - 6 && (x - x0 - w * 0.5) * place.y > 6 * abs(place.y) - 1 && (!isDrop || y < rest + 2)
    return {
      at: vec2((x / size.x) * 2 - 1, 1 - (y / size.y) * 2),
      size: clamp((2 * r + 2) / px, 1, 64),
      a: vec4(TINTS.at(bar), isDrop ? 1 : 0),
      b: r,
      hide: !isOut,
    }
  },
  spot => {
    const d = length(vec2(spot.coord - 0.5)) * (2 * spot.b.x + 2)
    const drop = smoothstep(spot.b.x + 0.7, spot.b.x - 0.7, d)
    const bubble = 0.6 * smoothstep(1.3, 0.2, abs(d - spot.b.x + 0.5))
    const a = mix(bubble, drop, spot.a.w)
    return vec4(vec3(mix(spot.a.rgb, vec3(1), 0.5) * a * STRENGTH), a)
  },
)

export default shader({ fps: 30, passes: [pour, spray] })
