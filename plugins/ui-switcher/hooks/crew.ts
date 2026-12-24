import type { AgentInfo } from 'claude-code'

import type { Worker } from '../types'

// An animal for each type of agent. A second one of the same type, or a type not listed, takes a spare.
const FACES: Record<string, string> = { Explore: '🦉', Plan: '🦫', 'general-purpose': '🐻', claude: '🐙', fork: '🦎', 'web-fetch': '🐶', 'claude-code-guide': '🦜', 'statusline-setup': '🐹', teammate: '🐺' }
const SPARES = ['🦝', '🐸', '🐼', '🦊', '🐯', '🐨', '🐷', '🐮', '🐵', '🦁', '🐰', '🐔']
const JOBS: readonly (readonly [tool: string, name: string])[] = [['🔨', 'Roofer'], ['⛏️', 'Miner'], ['🧹', 'Janitor'], ['🪚', 'Carpenter'], ['🔧', 'Mechanic'], ['🪣', 'Window washer'], ['🧱', 'Bricklayer'], ['🪓', 'Lumberjack'], ['🚜', 'Farmhand'], ['🪠', 'Plumber'], ['🔩', 'Welder'], ['📦', 'Mover']]

type Badge = { face: string; job: readonly [string, string] }
const badges = new Map<string, Badge>()

const hash = (text: string) => [...text].reduce((h, c) => (h * 31 + c.charCodeAt(0)) >>> 0, 7)
/** The entry the hash lands on, or the next one nobody has. */
function pick<T>(list: readonly T[], start: number, isTaken: (item: T) => boolean): T {
  const turned = list.map((_, i) => list[(start + i) % list.length] as T)
  return turned.find(item => !isTaken(item)) ?? (turned[0] as T)
}

/** A model wrote some of these words, and the app refuses a drawing that holds link or script text. */
function clean(text: string, most: number): string {
  const plain = text.replace(/[^\p{L}\p{N} .,'’#+-]/gu, ' ').replace(/href|base64/gi, '').replace(/\s+/g, ' ').trim()
  return plain.length > most ? `${plain.slice(0, most - 1).trim()}…` : plain
}

function modelName(id: string | undefined): string {
  const family = /opus|sonnet|haiku|fable/i.exec(id ?? '')?.[0]
  return family === undefined ? '' : family[0]?.toUpperCase() + family.slice(1).toLowerCase()
}

/** The running agents as workers. Each keeps its animal and its random job for as long as it runs. */
export function crewOf(agents: readonly AgentInfo[], now: number): Worker[] {
  const running = agents.filter(a => a.status === 'running')
  for (const id of badges.keys()) if (!running.some(a => a.id === id)) badges.delete(id)
  return running.map(a => {
    let badge = badges.get(a.id)
    if (badge === undefined) {
      const worn = [...badges.values()]
      const own = FACES[a.type]
      const isWorn = (face: string) => worn.some(b => b.face === face)
      badge = { face: own !== undefined && !isWorn(own) ? own : pick(SPARES, hash(a.id), isWorn), job: pick(JOBS, hash(`${a.id} job`), job => worn.some(b => b.job === job)) }
      badges.set(a.id, badge)
    }
    const boss = agents.find(b => b.id === a.parentId)
    const minutes = Math.max(0, Math.floor((now - a.startTime) / 60_000))
    return {
      face: badge.face,
      tool: badge.job[0],
      title: `${clean(a.name ?? a.type, 16)} · ${badge.job[1]}`,
      task: clean(a.description, 27),
      from: clean(a.spawnedBy !== undefined ? `${a.spawnedBy} mod` : a.parentId === undefined ? 'Main chat' : (boss?.name ?? boss?.type ?? 'Another agent'), 20),
      shift: [modelName(a.model), minutes < 1 ? 'just started' : `${minutes}m on shift`].filter(Boolean).join(' · '),
    }
  })
}
