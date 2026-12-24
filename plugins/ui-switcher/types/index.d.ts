export type UiId = 'bars' | 'ocean' | 'plain'
export type Meter = { kind: string; percent: number; resetsAt: string | null }
export type BarId = 'context' | 'week' | 'hours' | 'cache' | 'cost'
/** A running agent, drawn as a worker: its words are ready to show. */
export type Worker = { face: string; tool: string; title: string; task: string; from: string; shift: string }
/** `cache` is the percent of its life left, `cacheMinutes` the same in minutes; 0 when cold. */
export type Levels = { context: number; hours: number; week: number; cache: number; cacheMinutes: number; usd: number; crew: Worker[] }
/** What the bars show, what they showed before, and whether the liquid is pouring from one to the other. */
export type Gauges = { was: Levels; now: Levels; isPouring: boolean }
/** What the person closed: nothing at or under `level` returns before `until`, within one limit period. */
export type Closed = { level: number; until: number; cycle: string }
export type Popup = { kind: string; percent: number; level: number; cycle: string; text: string }
/** The ocean: `stage` grows with context, `mood` darkens with the limits, `busy` with running work. */
export type Scene = { stage: number; mood: number; busy: number; event: 'none' | 'done' | 'error'; season: string; visit?: number }

declare module 'claude-code' {
  interface PluginState {
    'ui-switcher': {
      ui: UiId
      isPicking: boolean
      gauges: Gauges | null
      scene: Scene
      popup: Popup | null
      closedContext: Closed | null
    }
  }
}
