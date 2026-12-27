// What the player's results say about them. Each puzzle is an opponent with a
// Lichess rating, so a miss on a hard puzzle costs little and an easy one a lot.
import type { Entry, Progress, Puzzle, RecordItem, Result, Round } from '../../core/game'

// Result, then when it finished (Unix seconds) and how long it took (seconds).
// Results from before the log existed have neither. Tuples keep the file small.
export type LogItem = [id: string, number: number, result: Result, at?: number, seconds?: number]
export type Logged = Progress & { log?: LogItem[]; mended?: string[] }

const results: Result[] = ['solved', 'assisted', 'skipped', 'revealed']
const limit = 50_000

const families: [name: string, tags: string[]][] = [
  ['Checkmates', ['mateIn1', 'mateIn2', 'mateIn3', 'mateIn4', 'mateIn5', 'backRankMate']],
  ['Forks', ['fork']],
  ['Pins & skewers', ['pin', 'skewer']],
  [
    'Sacrifices & lures',
    ['sacrifice', 'deflection', 'attraction', 'clearance', 'intermezzo', 'capturingDefender'],
  ],
  ['King attacks', ['kingsideAttack', 'queensideAttack', 'exposedKing']],
  ['Defensive play', ['defensiveMove', 'quietMove']],
  ['Discovered attacks', ['discoveredAttack', 'discoveredCheck', 'doubleCheck']],
  ['Loose pieces', ['hangingPiece', 'trappedPiece']],
  ['Passed pawns', ['advancedPawn', 'promotion']],
]

// Drop anything malformed. A damaged log must never block the rest of a file.
export function repair<T extends Logged>(session: T, deck: Map<string, Puzzle>): T {
  const log = (Array.isArray(session.log) ? session.log : [])
    .filter(
      (e) =>
        Array.isArray(e) &&
        deck.has(e[0]) &&
        Number.isSafeInteger(e[1]) &&
        e[1] > 0 &&
        e[1] <= session.serial &&
        results.includes(e[2]) &&
        [e[3], e[4]].every((n) => n == null || (Number.isSafeInteger(n) && n >= 0)),
    )
    .sort((a, b) => a[1] - b[1])
  const mended = (Array.isArray(session.mended) ? session.mended : []).filter((id) => deck.has(id))
  return record({ ...session, log, mended })
}

// The last 100 results seed the log on the first launch. They also fill it in
// after a spell on the web game, which only keeps those 100.
export function record<T extends Logged>(session: T, finished?: Round, at?: number): T {
  const log = session.log ?? []
  const last = log.at(-1)?.[1] ?? 0
  const added = session.recent
    .filter((e) => e.number > last)
    .sort((a, b) => a.number - b.number)
    .map(
      ({ id, number, result }): LogItem =>
        finished?.number === number
          ? [id, number, result, at, Math.round((finished.ms ?? 0) / 1000)]
          : [id, number, result],
    )
  return added.length ? { ...session, log: [...log, ...added].slice(-limit) } : session
}

const chance = (player: number, puzzle: number) => 1 / (1 + 10 ** ((puzzle - player) / 400))

type Game = { rating: number; won: boolean }

// The rating that best explains these results. Two imaginary draws at the
// overall rating stop a handful of puzzles from swinging it.
function performance(games: Game[], overall: number) {
  const wins = games.filter((g) => g.won).length + 1
  let low = 400
  let high = 3000
  while (high - low > 1) {
    const mid = (low + high) / 2
    const expected = games.reduce((sum, g) => sum + chance(mid, g.rating), 2 * chance(mid, overall))
    if (expected < wins) low = mid
    else high = mid
  }
  return Math.round(low)
}

export const enough = 8

export function missed({ log = [], mended = [] }: Logged): RecordItem[] {
  const done = new Set(mended)
  return log
    .filter((e) => e[2] !== 'solved' && !done.has(e[0]))
    .map(([id, number, result]) => ({ id, number, result }))
    .reverse()
}

export function stats(session: Logged, deck: Map<string, Puzzle>) {
  const games = (session.log ?? []).map(([id, , result]) => {
    const [, , , rating, tags] = deck.get(id)!
    return { rating, tags: tags.split(' '), won: result === 'solved' }
  })
  let rating = 1500
  const curve = [rating]
  games.forEach((g, i) => {
    rating += Math.max(16, 80 - i) * (Number(g.won) - chance(rating, g.rating))
    curve.push(rating)
  })
  rating = Math.round(rating)
  const tactics = families.map(([name, tags]) => {
    const own = games.filter((g) => g.tags.some((t) => tags.includes(t)))
    return { name, count: own.length, difference: performance(own, rating) - rating }
  })
  // A phone can't show more points than this, and the last one always stays.
  const stride = Math.ceil(curve.length / 240)
  return {
    rating,
    count: games.length,
    curve: curve
      .map((value, puzzle) => ({ puzzle, value: Math.round(value) }))
      .filter((p) => (curve.length - 1 - p.puzzle) % stride === 0),
    tactics: tactics.filter((t) => t.count >= enough).sort((a, b) => b.difference - a.difference),
    learning: tactics.filter((t) => t.count < enough).map((t) => t.name),
    missed: missed(session).length,
  }
}

// A fresh puzzle of one kind, as close as possible to the player's level at it.
export function practicePuzzle(
  session: Logged,
  deck: Map<string, Puzzle>,
  tactic: string,
): Entry | undefined {
  const tags = families.find(([name]) => name === tactic)?.[1]
  if (!tags) return
  const { rating, tactics } = stats(session, deck)
  const target = rating + (tactics.find((t) => t.name === tactic)?.difference ?? 0)
  const pool = [...deck.values()].filter(
    (p) => p[0] !== session.round.id && p[4].split(' ').some((t) => tags.includes(t)),
  )
  const seen = new Set(session.seen)
  const fresh = pool.filter((p) => !seen.has(p[0]))
  const choices = fresh.length ? fresh : pool
  const near = choices.filter((p) => Math.abs(p[3] - target) <= 150)
  // Deck order is shuffled, so the first match is as good as a random one.
  const next =
    (fresh.length ? near[0] : near[Math.floor(Math.random() * near.length)]) ??
    choices.sort((a, b) => Math.abs(a[3] - target) - Math.abs(b[3] - target))[0]
  return next && { id: next[0], number: session.serial }
}
