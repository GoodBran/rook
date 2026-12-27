import assert from 'node:assert/strict'
import test from 'node:test'
import type { Puzzle, Result } from '../core/game'
import { start } from '../core/game'
import { practicePuzzle, record, repair, stats, type LogItem, type Logged } from '../ios/Shared/stats'

const deck: Puzzle[] = Array.from({ length: 300 }, (_, i) => [
  'p' + i,
  '',
  '',
  900 + ((i * 37) % 1500),
  i % 3 ? 'endgame fork' : 'middlegame pin',
])
const byId = new Map(deck.map((p) => [p[0], p]))
const player = (log: LogItem[]): Logged => ({ ...start(deck), serial: 400, log })
const played = (count: number, result: (p: Puzzle) => Result) =>
  player(deck.slice(0, count).map((p, i): LogItem => [p[0], i + 1, result(p)]))

test('rating settles near the level the player can solve', () => {
  const s = stats(
    played(250, (p) => (p[3] < 1700 ? 'solved' : 'assisted')),
    byId,
  )
  assert.ok(Math.abs(s.rating - 1700) < 120, String(s.rating))
  assert.equal(s.count, 250)
  assert.equal(s.curve.at(-1)!.value, s.rating)
  assert.ok(s.curve.length <= 241)
})

test('a tactic is judged against puzzle difficulty and needs enough results', () => {
  const s = stats(
    played(150, (p) => (p[3] < (p[4].includes('fork') ? 1900 : 1400) ? 'solved' : 'skipped')),
    byId,
  )
  assert.deepEqual(
    s.tactics.map((t) => t.name),
    ['Forks', 'Pins & skewers'],
  )
  assert.ok(s.tactics[0].difference > 0 && s.tactics[1].difference < 0)
  assert.equal(s.learning.length, 7)
  assert.equal(
    stats(
      played(9, () => 'solved'),
      byId,
    ).tactics.length,
    0,
  )
})

test('recent results seed the log once, in order', () => {
  const recent = [3, 2, 1].map((number) => ({ id: 'p' + number, number, result: 'solved' as const }))
  const seeded: Logged = repair<Logged>({ ...start(deck), serial: 4, recent }, byId)
  assert.deepEqual(
    seeded.log!.map((e) => e[1]),
    [1, 2, 3],
  )
  assert.equal(repair(seeded, byId).log!.length, 3)
  const next: Logged = {
    ...seeded,
    recent: [{ id: 'p4', number: 4, result: 'assisted' as const }, ...recent],
  }
  const round = { ...next.round, id: 'p4', number: 4, ms: 12_400 }
  assert.deepEqual(record(next, round, 1000).log!.at(-1), ['p4', 4, 'assisted', 1000, 12])
})

test('practice picks an unseen puzzle of that tactic near the player', () => {
  const s = played(100, (p) => (p[3] < 1600 ? 'solved' : 'skipped'))
  s.seen = deck.slice(0, 100).map((p) => p[0])
  const p = byId.get(practicePuzzle(s, byId, 'Pins & skewers')!.id)!
  assert.ok(p[4].includes('pin') && !s.seen.includes(p[0]))
  assert.ok(Math.abs(p[3] - 1600) < 350)
  assert.equal(practicePuzzle(s, byId, 'Nonsense'), undefined)
})
