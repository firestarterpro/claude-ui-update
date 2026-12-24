import { atom, read, update } from 'claude-code'
import type { EngineInterface, Register, ThemeSetArgs } from 'claude-code'

import type { Closed, Gauges, Levels, Meter, Popup, Scene, UiId } from '../types'
import { drawBars, money, pourValues, risesOf } from './bars'
import { crewOf } from './crew'
import { draw as drawOcean } from './ocean/scene'
import { artWarning, seasonOn } from './ocean/seasons'
import { CLOSE_FOR, QUIET_FOR, popupFor } from './popups'
import { BOX_POURING, BOX_SOLID, SOUND, UIS, isUi, lookOf } from './uis'

const NO_LEVELS: Levels = { context: 0, hours: 0, week: 0, cache: 0, cacheMinutes: 0, usd: 0, crew: [] }
/** A little longer than the pour in liquid.ts, which has settled by 3.8 seconds. */
const POUR_FOR = 4_000
/** How long the boxes stay clear once the numbers are back. */
const READ_FOR = 2_000
const WEEK = 7 * 86_400_000

const ui = atom({ plugin: 'ui-switcher', key: 'ui' } as const, 'bars' as UiId)
const isPicking = atom({ plugin: 'ui-switcher', key: 'isPicking' } as const, false)
const gauges = atom({ plugin: 'ui-switcher', key: 'gauges' } as const, null as Gauges | null)
const scene = atom({ plugin: 'ui-switcher', key: 'scene' } as const, { stage: 0, mood: 0, busy: 0, event: 'none', season: 'none' } as Scene)
const popup = atom({ plugin: 'ui-switcher', key: 'popup' } as const, null as Popup | null)
const closedContext = atom({ plugin: 'ui-switcher', key: 'closedContext' } as const, null as Closed | null)

type Extras = Pick<Levels, 'cache' | 'cacheMinutes' | 'usd' | 'crew'>

let demo: { meters: Meter[]; extras: Extras } | null = null
let isWorking = false
let mix = 0
// What this session last drew, so a switch made in another chat is noticed here.
let sent: UiId | null = null
// How much of the look the app took, and how solid the boxes are now.
let hasBoxes = false
let hasSound = false
let solid = BOX_SOLID
let isPouring = false

const look = (id: UiId, boxes: number): ThemeSetArgs => (hasSound ? { ...lookOf(id, hasBoxes, boxes), sound: SOUND } : lookOf(id, hasBoxes, boxes))

/** Clear boxes while a bar pours, solid ones after. */
async function setSolid($: EngineInterface, next: number) {
  if (!hasBoxes || sent !== 'bars' || solid === next) return
  solid = next
  try {
    await $.theme.set(look('bars', next))
  } catch (error) {
    $.ui.log(String(error))
  }
}

/** Shows new levels: a bar that rose is poured, one at a time in sequence, and anything else just changes. */
async function show($: EngineInterface, now: Levels) {
  // A rise that comes during a pour waits, and is poured next.
  if (isPouring) return
  const had = await read($, gauges)
  const was = had?.now ?? now
  if (had !== null && JSON.stringify(was) === JSON.stringify(now)) return
  if (isPouring) return
  if (!Object.values(risesOf(was, now)).some(rise => rise > 0)) {
    await update($, gauges, () => ({ was, now, isPouring: false }))
    return
  }
  isPouring = true
  // Before the liquid starts, so the change of look cannot interrupt it.
  await setSolid($, BOX_POURING)
  await update($, gauges, () => ({ was, now, isPouring: true }))
  $.clock.after(POUR_FOR, async () => {
    await update($, gauges, () => ({ was, now, isPouring: false }))
    isPouring = false
    $.clock.after(READ_FOR, async () => {
      if (!isPouring) await setSolid($, BOX_SOLID)
      await refresh($)
    })
  })
}

/** The choice is saved once for every chat; each chat picks it up on its next refresh. */
async function applyUi($: EngineInterface): Promise<UiId> {
  const saved = await $.store.get('ui')
  const id: UiId = isUi(saved) ? saved : 'bars'
  if (sent !== id) {
    // An older app refuses the whole look over one part it does not know, so drop the parts in turn.
    for (const [boxes, sound] of [[true, true], [true, false], [false, true], [false, false]] as const) {
      hasBoxes = boxes
      hasSound = sound
      try {
        await $.theme.set(look(id, BOX_SOLID))
        break
      } catch (error) {
        $.ui.log(String(error))
        if (!boxes && !sound) throw error
      }
    }
    solid = BOX_SOLID
    sent = id
    await update($, ui, () => id)
  }
  return id
}

async function switchTo($: EngineInterface, id: UiId) {
  await $.store.set('ui', id)
  await update($, isPicking, () => false)
  await refresh($)
}

/** Limits are the account's, so what was closed is shared by every chat; context is this chat's own. */
async function closedFor($: EngineInterface, kind: string): Promise<Closed | null> {
  if (kind === 'context') return read($, closedContext)
  return ((await $.store.get(`closed-${kind}`)) as Closed | undefined) ?? null
}

async function refresh($: EngineInterface, event: Scene['event'] | null = null) {
  const id = await applyUi($)
  const usage = await $.session.usage()
  const now = await $.clock.now()
  const meters: Meter[] = demo?.meters ?? [
    { kind: 'context', percent: Math.round(usage.context.percent ?? 0), resetsAt: null },
    ...usage.rateLimits.map(r => ({ kind: r.kind, percent: Math.round(r.percentUsed), resetsAt: r.resetsAt ?? null })),
  ]
  const cacheMinutes = Math.ceil(Math.max(0, (usage.promptCache?.expiresAt ?? 0) - now) / 60_000)
  const extras: Extras = demo?.extras ?? {
    cacheMinutes,
    // By whole minutes, so the bar redraws once a minute and not on every check.
    cache: Math.min(100, Math.round((cacheMinutes / (usage.promptCache?.ttl === '5m' ? 5 : 60)) * 100)),
    crew: crewOf(await $.agent.list(), now),
    usd: Math.round((usage.cost?.usd ?? 0) * 100) / 100,
  }
  const at = (kind: string) => meters.find(m => m.kind === kind)?.percent ?? 0

  // Write only on a real change, and only what the chosen UI shows: a write redraws the picture.
  if (id === 'bars') {
    await show($, { context: at('context'), hours: at('five_hour'), week: at('seven_day'), ...extras })
  } else if (id === 'ocean') {
    const worst = Math.max(0, ...meters.filter(m => m.kind !== 'context').map(m => m.percent))
    const had = await read($, scene)
    const next: Scene = {
      stage: Math.min(6, Math.floor(at('context') / 15)),
      mood: worst >= 80 ? 2 : worst >= 50 ? 1 : 0,
      busy: extras.crew.length > 0 ? 2 : isWorking ? 1 : 0,
      event: event ?? had.event,
      season: seasonOn(now),
      // A new mix of visitors every ten minutes, or at once with /ui mix.
      visit: (Math.floor(now / 600_000) + mix) % 6,
    }
    if (JSON.stringify(had) !== JSON.stringify(next)) await update($, scene, () => next)
  }

  // One pop-up at a time, the most urgent first.
  let due: Popup | null = null
  for (const m of meters) {
    const p = popupFor(m, demo === null ? await closedFor($, m.kind) : null, now)
    if (p !== null && (due === null || p.percent > due.percent)) due = p
  }
  const art = id === 'ocean' ? artWarning(now) : null
  if (due === null && art !== null && now >= ((await closedFor($, 'art'))?.until ?? 0)) due = { kind: 'art', percent: 0, level: 0, cycle: '', text: art }
  if (JSON.stringify(await read($, popup)) !== JSON.stringify(due)) await update($, popup, () => due)
}

async function close($: EngineInterface, p: Popup, isQuiet: boolean) {
  if (demo !== null) {
    demo = null
    return refresh($)
  }
  const now = await $.clock.now()
  const time = p.kind === 'art' ? WEEK : isQuiet ? QUIET_FOR : CLOSE_FOR
  const closed: Closed = { level: isQuiet ? 100 : p.level, until: now + time, cycle: p.cycle }
  if (p.kind === 'context') await update($, closedContext, () => closed)
  else await $.store.set(`closed-${p.kind}`, closed)
  await refresh($)
}

async function playDemo($: EngineInterface) {
  const now = await $.clock.now()
  const inHours = (h: number) => new Date(now + h * 3_600_000).toISOString()
  demo = {
    meters: [
      { kind: 'context', percent: 86, resetsAt: null },
      { kind: 'five_hour', percent: 42, resetsAt: inHours(3) },
      { kind: 'seven_day', percent: 96, resetsAt: inHours(21) },
    ],
    extras: {
      cache: 100,
      cacheMinutes: 60,
      usd: 13.4,
      crew: [
        { face: '🦉', tool: '🪚', title: 'Explore · Carpenter', task: 'Find where bars are drawn', from: 'Main chat', shift: 'Haiku · 4m on shift' },
        { face: '🐻', tool: '⛏️', title: 'general-purpose · Miner', task: 'Build the pour effect', from: 'Main chat', shift: 'Opus · 1m on shift' },
        { face: '🐶', tool: '🧹', title: 'web-fetch · Janitor', task: 'Read the shader docs', from: 'Explore', shift: 'Haiku · just started' },
      ],
    },
  }
  await refresh($)
  $.clock.after(30_000, () => {
    demo = null
    return refresh($)
  })
}

export const register: Register = on => {
  on('session.start', async ($, e, next) => {
    sent = null
    isPouring = false
    // A reload can cut a pour short: show where it was going.
    await update($, gauges, had => (had?.isPouring ? { was: had.now, now: had.now, isPouring: false } : had))
    await $.command.register({ name: 'ui', description: 'Switch the UI: /ui to pick, or /ui bars, /ui ocean, /ui plain. /ui demo previews busy numbers.' })
    await refresh($, 'none')
    $.clock.every(15_000, () => refresh($))
    return next(e)
  })

  on('command.run', { command: 'ui' }, async ($, e) => {
    const word = e.args.trim().toLowerCase()
    if (isUi(word)) {
      await switchTo($, word)
      return { text: `Switched to ${word}. Your other open chats follow within 15 seconds.` }
    }
    if (word === 'demo') {
      await playDemo($)
      return { text: 'Sample numbers for 30 seconds: context 86%, 5-hour 42%, week 96%, cache 60m, 3 agents, $13.40. Bars that rise get poured. Then your real ones return.' }
    }
    if (word === 'mix') {
      mix += 1
      await refresh($)
      return { text: 'New ocean visitors.' }
    }
    if (word !== '') return { text: `No UI called "${word}". Try: ${UIS.map(u => `/ui ${u.id} (${u.about})`).join(', ')}, /ui demo, or /ui mix for new ocean visitors.` }
    await update($, isPicking, () => true)
    return { text: 'Pick a UI above the message box.' }
  })

  on('session.measure', async ($, e, next) => {
    await refresh($)
    return next(e)
  })

  on('turn.start', async ($, e, next) => {
    isWorking = true
    await refresh($, 'none')
    return next(e)
  })

  on('turn.complete', async ($, e, next) => {
    if (e.agentId === undefined) {
      isWorking = false
      await refresh($, e.reason === 'error' ? 'error' : e.reason === 'answer' ? 'done' : 'none')
      $.clock.after(10_000, () => refresh($, 'none'))
    }
    return next(e)
  })

  on('ui.render', { component: 'Backdrop' }, async ($, e, next) => {
    if ((e.surface !== 'desktop' && e.surface !== 'mobile') || e.props.plugin !== 'ui-switcher') return next(e)
    const { Shader, Svg } = $.ui.resolve(e)
    if (e.props.scene === 'ocean') return <Svg source={drawOcean(await read($, scene), await $.clock.now())} alt="A living ocean with a patrolling shark" isInteractive />
    if (e.props.scene !== 'bars') return next(e)
    const g = (await read($, gauges)) ?? { was: NO_LEVELS, now: NO_LEVELS, isPouring: false }
    const { context, week, hours, cacheMinutes, crew, usd } = g.now
    const alt = `Context ${context}%, week ${week}%, 5-hour ${hours}%, cache ${cacheMinutes} minutes, ${crew.length} agents running, cost ${money(usd)}`
    if (!g.isPouring) return <Svg source={drawBars(g.now, g.was)} alt={alt} isInteractive />
    // The liquid runs over the old levels and is taken away once it has settled, so idle bars cost nothing.
    return (
      <Shader module="./liquid.ts" values={pourValues(g.was, g.now)}>
        <Svg source={drawBars(g.was)} alt={alt} isInteractive />
      </Shader>
    )
  })

  on('ui.render', { component: 'AbovePrompt' }, async ($, e, next) => {
    const picking = await read($, isPicking)
    const p = await read($, popup)
    if (e.props.hasSurvey || (!picking && p === null)) return next(e)
    const { Box, Button, Text } = $.ui.resolve(e)
    const current = await read($, ui)

    return (
      <Box flexDirection="column" gap="xs">
        {picking ? (
          <Box justifyContent="space-between" gap="sm" flexWrap="wrap">
            <Text>Pick a UI</Text>
            <Box gap="xs" flexWrap="wrap">
              {UIS.map(u => (
                <Button key={`ui-${u.id}`} label={u.id === current ? `${u.label} ✓` : u.label} onPress={() => switchTo($, u.id)} />
              ))}
              <Button key="ui-close" label="Close" onPress={() => update($, isPicking, () => false)} />
            </Box>
          </Box>
        ) : p === null ? null : (
          <Box justifyContent="space-between" gap="sm" flexWrap="wrap">
            <Text>{p.text}</Text>
            <Box gap="xs">
              {p.kind === 'art' ? null : <Button key="quiet" label="Quiet 4h" onPress={() => close($, p, true)} />}
              <Button key="close" label="Close" onPress={() => close($, p, false)} />
            </Box>
          </Box>
        )}
        {await next(e)}
      </Box>
    )
  })
}
