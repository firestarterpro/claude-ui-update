import { expect, test } from 'claude-code/testing'

import { drawBars, fullness, pourValues, risesOf } from './bars'
import { crewOf } from './crew'
import { draw as drawOcean } from './ocean/scene'
import { SEASONS, artWarning, seasonOn } from './ocean/seasons'
import { popupFor } from './popups'

const NOW = Date.parse('2026-12-22T12:00:00Z')
const RESET = '2026-12-23T09:30:00Z'
const HOUR = 3_600_000
const week = (percent: number) => ({ kind: 'seven_day', percent, resetsAt: RESET })
const cycle = String(Math.round(Date.parse(RESET) / HOUR))
const back = (scene: string) => ({ plugin: 'ui-switcher', component: 'Backdrop', requestId: scene, surface: 'desktop', props: { scene, plugin: 'ui-switcher', glass: false } }) as never
const BAND = { plugin: 'ui-switcher', component: 'AbovePrompt', requestId: 'y', surface: 'desktop', props: { hasSurvey: false, isCollapsed: false, isWorking: false, maxRows: 10 } } as never

type On = Parameters<Extract<Parameters<typeof test>[1], (...args: never[]) => unknown>>[1]

type Look = { backdrop?: { scene?: string; glass?: { opacity: number } }; style?: Record<string, { backgroundColor?: string }> }

const zero = { context: 0, hours: 0, week: 0, cache: 0, cacheMinutes: 0, usd: 0, crew: [] }

function engine(on: On, store: Record<string, unknown>, weekly: number, isOldApp = false) {
  const looks: Look[] = []
  const live = { context: 19, usd: 0.87, isHeld: false, release: [] as (() => void)[], looks }
  on('theme.set', (_, e) => {
    if (isOldApp && 'style' in e) throw new Error('style is not known')
    looks.push(e as never)
    return { value: { isDrawn: true, requestId: 'x' } }
  })
  on('store.get', (_, e) => ({ value: store[e.key] }) as never)
  on('store.set', (_, e) => {
    store[e.key] = e.value
    return { value: undefined } as never
  })
  on('command.register', () => ({ value: { command: 'ui' } }))
  on('session.usage', () => ({ value: { startedAt: 0, context: { window: 200_000, percent: live.context }, cost: { usd: live.usd }, promptCache: { isWarm: true, expiresAt: NOW + 57.5 * 60_000, ttl: '1h' }, rateLimits: [{ kind: 'seven_day', percentUsed: weekly, resetsAt: RESET }] } }))
  on('agent.list', () => ({ value: [] }))
  on('clock.after', () => {
    if (!live.isHeld) return { value: undefined } as never
    return new Promise(done => live.release.push(() => done({ value: undefined } as never))) as never
  })
  on('clock.now', () => ({ value: NOW }))
  on('clock.every', () => ({ value: undefined }))
  on('session.start', (_, e) => ({ cwd: e.cwd }))
  return Object.assign(looks, { live })
}

const svgOf = (found: unknown) => String((found as { props?: { source?: string } } | undefined)?.props?.source)

test('pop-ups: silent under 50, back when worse or when time is up, fresh after a reset', () => {
  expect(popupFor(week(49), null, NOW)).toBe(null)
  expect(popupFor(week(73), null, NOW)?.text).toBe('🔵 Your weekly limit is at 73%. Resets in 21h 30m.')
  const closed = { level: 80, until: NOW + 2 * HOUR, cycle }
  expect(popupFor(week(84), closed, NOW)).toBe(null)
  expect(popupFor(week(90), closed, NOW)?.level).toBe(90)
  expect(popupFor(week(84), closed, NOW + 2 * HOUR)?.level).toBe(80)
  expect(popupFor({ ...week(55), resetsAt: '2026-12-30T09:30:00Z' }, closed, NOW)?.level).toBe(50)
})

test('bars and ocean draw at every level and season, within the size limit', () => {
  for (const n of [0, 19, 80, 95, 100]) {
    const svg = drawBars(zero, { context: n, hours: n, week: n, cache: n, cacheMinutes: n, usd: n, crew: [] })
    expect(/NaN|undefined|Infinity/.test(svg)).toBe(false)
    expect(svg.length).toBeLessThan(55_000)
  }
  for (const [visit, id] of ['none', ...SEASONS.map(s => s[2])].entries()) {
    const svg = drawOcean({ stage: 6, mood: 2, busy: 2, event: 'done', season: id, visit: visit % 6 }, NOW)
    expect(/NaN|undefined/.test(svg)).toBe(false)
    expect(svg.length).toBeLessThan(80_000)
  }
})

test('season calendar and art warning', () => {
  expect(seasonOn(Date.parse('2026-12-22T12:00:00'))).toBe('christmas')
  expect(artWarning(Date.parse('2027-04-08T12:00:00'))).toBe(null)
  expect(artWarning(Date.parse('2027-04-10T12:00:00'))?.includes('ends in 20 days')).toBe(true)
})

test('bars by default; /ui ocean and the picker switch, and the choice is saved', async ($, on) => {
  const store: Record<string, unknown> = {}
  const looks = engine(on, store, 30)
  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  expect(looks.at(-1)?.backdrop?.scene).toBe('bars')
  const bars = await $.ui.mount(back('bars'))
  const svg = svgOf(await bars.find({ type: 'Svg' }))
  for (const word of ['CONTEXT 19%', 'WEEK 30%', 'CACHE 58M', 'COST $0.87', '0 AGENTS']) expect(svg.includes(word)).toBe(true)

  await $.command.run({ command: 'ui', args: 'ocean' } as never)
  expect(looks.at(-1)?.backdrop?.scene).toBe('ocean')
  expect(store.ui).toBe('ocean')
  const ocean = await $.ui.mount(back('ocean'))
  expect(svgOf(await ocean.find({ type: 'Svg' })).includes('<svg')).toBe(true)

  const band = await $.ui.mount(BAND)
  expect(await band.find({ type: 'Text', text: /Pick a UI/ })).toBe(undefined)
  await $.command.run({ command: 'ui', args: '' } as never)
  expect((await band.find({ type: 'Text', text: /Pick a UI/ })) !== undefined).toBe(true)
  await $.ui.press({ plugin: 'ui-switcher', key: 'ui-plain' } as never)
  expect(looks.at(-1)?.backdrop).toBe(undefined)
  expect(store.ui).toBe('plain')
  expect(await band.find({ type: 'Text', text: /Pick a UI/ })).toBe(undefined)
})

test('a chat picks up a switch made elsewhere, and a closed pop-up stays closed', async ($, on) => {
  const store: Record<string, unknown> = { ui: 'ocean' }
  const looks = engine(on, store, 84)
  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  expect(looks.at(-1)?.backdrop?.scene).toBe('ocean')
  const band = await $.ui.mount(BAND)
  expect((await band.find({ type: 'Text', text: /weekly limit is at 84%/ })) !== undefined).toBe(true)
  await $.ui.press({ plugin: 'ui-switcher', key: 'close' } as never)
  expect(await band.find({ type: 'Text', text: /weekly limit/ })).toBe(undefined)
  expect((store['closed-seven_day'] as { level: number }).level).toBe(80)
})

test('messages, replies and tool rows get boxes', async ($, on) => {
  const looks = engine(on, {}, 30)
  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  for (const part of ['UserMessage', 'AssistantMessage', 'ToolUse']) expect(/^#[0-9a-f]{8}$/.test(looks.at(-1)?.style?.[part]?.backgroundColor ?? '')).toBe(true)
  expect(looks.at(-1)?.backdrop?.glass?.opacity).toBe(0.2)
})

test('an app that refuses boxes still gets the bars', async ($, on) => {
  const looks = engine(on, {}, 30, true)
  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  expect(looks.length).toBe(1)
  expect(looks[0]?.style).toBe(undefined)
  expect(looks[0]?.backdrop?.scene).toBe('bars')
  expect(looks[0]?.backdrop?.glass?.opacity).toBe(0.5)
})

test('cost fills a $5 tank by quarters, and only a rise pours', () => {
  const at = (usd: number) => fullness('cost', { ...zero, usd })
  expect([at(0.2), at(0.25), at(4.99), at(5), at(5.25)]).toEqual([0, 5, 95, 100, 5])
  const none = { context: 0, week: 0, hours: 0, cache: 0, cost: 0 }
  expect(risesOf({ ...zero, context: 50, usd: 1.3 }, { ...zero, context: 40, usd: 1.45 })).toEqual(none)
  expect(risesOf({ ...zero, usd: 4.9 }, { ...zero, usd: 5.3 }).cost).toBe(5)
  // Every packed number must fit the range liquid.ts declares.
  for (const n of [1, 7, 33, 100]) for (const v of Object.values(pourValues(zero, { ...zero, context: n, week: n, hours: n, cache: n, usd: 5 }))) expect(v >= 0 && v <= 1023).toBe(true)
})

test('agents become workers with their own animal and job, and unsafe words are dropped', () => {
  const agent = (id: string, type: string, extra: object = {}) => ({ id, type, description: 'Read url(x) <image> href & more', status: 'running', kind: 'local_agent', taskStatus: 'running', label: '', startTime: NOW - 4 * 60_000, cwd: '/', model: 'claude-haiku-5-5', ...extra }) as never
  const crew = crewOf([agent('a', 'Explore'), agent('b', 'Explore', { parentId: 'a' }), agent('c', 'odd', { status: 'completed' })], NOW)
  expect(crew.length).toBe(2)
  expect(crew[0]?.face).toBe('🦉')
  expect(crew[0]?.face === crew[1]?.face || crew[0]?.tool === crew[1]?.tool).toBe(false)
  expect([crew[0]?.from, crew[1]?.from, crew[0]?.shift]).toEqual(['Main chat', 'Explore', 'Haiku · 4m on shift'])
  expect(/[()<>&]|href/.test(crew[0]?.task ?? '')).toBe(false)
  expect(crewOf([agent('a', 'Explore')], NOW)[0]?.tool).toBe(crew[0]?.tool)
})

test('a rise clears the boxes, pours over the old level, then shows the new number; a fall does not pour', async ($, on) => {
  const looks = engine(on, {}, 30)
  const { live } = looks
  on('session.measure', () => ({ changed: [] }) as never)
  await $.session.start({ cwd: '/', surface: 'desktop', isInteractive: true })
  live.isHeld = true
  const bars = await $.ui.mount(back('bars'))
  const measure = () => $.session.measure({} as never)
  const settle = async () => {
    live.release.shift()?.()
    for (let i = 0; i < 40; i++) await bars.find({ type: 'Svg' })
  }
  expect(await bars.find({ type: 'Shader' })).toBe(undefined)

  live.context = 27
  await measure()
  const shader = (await bars.find({ type: 'Shader' })) as unknown as { props: { values: Record<string, number> } }
  expect(shader.props.values.context).toBe(27)
  expect(svgOf(await bars.find({ type: 'Svg' })).includes('19%')).toBe(true)
  expect(looks.at(-1)?.style?.AssistantMessage?.backgroundColor).toBe('#05080fcc')

  await settle()
  expect(await bars.find({ type: 'Shader' })).toBe(undefined)
  const after = svgOf(await bars.find({ type: 'Svg' }))
  expect(after.includes('27%') && after.includes('+8')).toBe(true)
  await settle()
  expect(looks.at(-1)?.style?.AssistantMessage?.backgroundColor).toBe('#05080ff5')

  live.context = 5
  await measure()
  expect(await bars.find({ type: 'Shader' })).toBe(undefined)
  expect(svgOf(await bars.find({ type: 'Svg' })).includes('5%')).toBe(true)
})
