// Build the site into dist/ with Node alone. Run node site/build.mjs from anywhere.
import { createHash } from 'node:crypto'
import { cpSync, mkdirSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

process.chdir(fileURLToPath(new URL('.', import.meta.url)))
const site = 'https://rook.goodbran.com'
const repo = 'https://github.com/GoodBran/rook'
const brand = '<a class="brand" href="/"><img src="/images/mark.svg" width="44" height="44" alt="">Rook</a>'
const source = (name) => readFileSync('src/' + name + '.html', 'utf8')
const shell = source('layout')
const pages = [
  ['index', 'Rook · Chess puzzles for iPhone', 'Solve 30,000 chess puzzles on your iPhone, keep a streak burning and check any move with Stockfish. Everything works offline.'],
  ['support', 'Support · Rook for iPhone', 'How streaks, ratings and analysis work in Rook, and how to move your progress to another iPhone.'],
  ['privacy', 'Privacy · Rook for iPhone', 'Rook collects no data. Your progress stays on your iPhone.'],
  ['404', 'Page not found · Rook', 'Return to Rook for iPhone.'],
]

// The puzzle on the page. White is to move after 14... Bxf4, and FEN rows run from the eighth rank down.
const men = 'r1bq1rk1/5ppp/p1n1pn2/1p1p4/3P1bN1/P1NQP3/1P3PPP/RB3RK1'
const names = { p: 'pawn', n: 'knight', b: 'bishop', r: 'rook', q: 'queen', k: 'king' }
const squares = men
  .split('/')
  .flatMap((row, r) =>
    [...row.replace(/\d/g, (n) => '.'.repeat(n))].map((man, c) => {
      const square = 'abcdefgh'[c] + (8 - r)
      const color = man === man.toUpperCase() ? 'w' : 'b'
      const piece = man === '.' ? '' : `<img src="/pieces/${color + man.toLowerCase()}.svg" width="45" height="45" alt="">`
      const label = man === '.' ? 'empty' : (color === 'w' ? 'White ' : 'Black ') + names[man.toLowerCase()]
      const classes = [(r + c) % 2 ? 'dark' : 'light', ...(square === 'd6' || square === 'f4' ? ['last'] : [])].join(' ')
      return `<button class="${classes}" data-square="${square}" aria-label="${square}, ${label}" tabindex="${square === 'g4' ? 0 : -1}">${piece}</button>`
    }),
  )
  .join('')

// Only ship the assets listed here, so local captures stay out of the site.
rmSync('dist', { force: true, recursive: true })
mkdirSync('dist')
const looks = ['play', 'stats', 'analysis'].flatMap((name) => [name + '.webp', name + '-dark.webp'])
const fires = [1, 10, 25, 50].flatMap((n) => [`fire-${n}.mp4`, `fire-${n}.webp`])
const files = [
  '_headers', 'style.css', 'site.js', 'fonts/nunito.woff2', 'fonts/OFL.txt', 'film/rook.mp4', 'film/poster.webp',
  ...['mark.svg', 'icon.png', 'share.png', ...looks, ...fires].map((name) => 'images/' + name),
  ...['p', 'n', 'b', 'r', 'q', 'k'].flatMap((p) => [`pieces/w${p}.svg`, `pieces/b${p}.svg`]),
]
for (const path of files) cpSync('public/' + path, 'dist/' + path)
// A new address for each change, so a cached copy never mixes with a new page.
const hash = createHash('sha256')
for (const path of ['style.css', 'site.js', 'film/rook.mp4']) hash.update(readFileSync('public/' + path))
const stamp = hash.digest('hex').slice(0, 10)
for (const [name, title, description] of pages) {
  const home = name === 'index'
  const error = name === '404'
  const path = home || error ? '/' : '/' + name + '/'
  const canonical = error ? '<meta name="robots" content="noindex">' : `<link rel="canonical" href="${site + path}">`
  const fields = { site, repo, brand, squares, stamp, title, path, description, canonical, footer: home ? 'closing' : 'plain' }
  const body = error ? '<h1>Page not found</h1><p><a href="/">Return to Rook</a></p>' : source(name)
  const html = shell
    .replace('{{content}}', () => (home ? body : '<article class="guide">' + body + '</article>'))
    .replace('{{closing}}', () => (home ? source('closing') : ''))
    .replace(/\{\{(\w+)\}\}/g, (_, key) => {
      if (!Object.hasOwn(fields, key)) throw new Error('Unknown variable ' + key)
      return fields[key]
    })
  mkdirSync('dist' + path, { recursive: true })
  writeFileSync('dist' + path + (error ? '404.html' : 'index.html'), html)
}
