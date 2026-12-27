const still = matchMedia('(prefers-reduced-motion: reduce)')
const $ = (selector) => document.querySelector(selector)

/* The host sends files whole, and Safari only streams video in pieces. So load each clip first, then play. */
const files = new Map()
const load = (path) => {
  if (!files.has(path)) {
    files.set(
      path,
      fetch(path)
        .then((r) => {
          if (!r.ok) throw new Error(r.status)
          return r.blob()
        })
        .then((file) => URL.createObjectURL(file))
        .catch(() => {
          files.delete(path)
          return path
        }),
    )
  }
  return files.get(path)
}

/* Film. */
const player = $('#player')
const play = $('#play')
if (player && play) {
  play.setAttribute('role', 'button')
  play.addEventListener('pointerenter', () => load(player.dataset.src), { once: true })
  play.addEventListener('keydown', (e) => {
    if (e.key === ' ') {
      e.preventDefault()
      play.click()
    }
  })
  play.addEventListener('click', async (e) => {
    e.preventDefault()
    if (play.classList.contains('loading')) return
    play.classList.add('loading')
    play.querySelector('span').textContent = 'Loading…'
    // Loading during the click lets Safari play with sound once the file arrives.
    player.load()
    player.src = await load(player.dataset.src)
    player.controls = true
    play.hidden = true
    player.focus()
    player.play().catch(() => {}) // The controls are there.
  })
  player.addEventListener('ended', () => {
    player.controls = false
    player.load()
    play.hidden = false
    play.classList.remove('loading')
    play.querySelector('span').textContent = 'Play again'
  })
}

/* The puzzle. White's legal moves are listed here, so the page needs no chess engine. */
const board = $('#board')
if (board) {
  const steps = [
    {
      from: 'g4', to: 'f6', name: 'Nxf6+', tip: 'Look at the knight on g4',
      legal: { g4: 'e5 f6 h6', a3: 'a4', c3: 'a4 b5 d5 e4 e2 d1 a2', d3: 'c4 b5 e4 f5 g6 h7 e2 d2 d1 c2', e3: 'e4 f4', b2: 'b3 b4', f2: 'f3', g2: 'g3', h2: 'h3 h4', a1: 'a2', b1: 'a2 c2', f1: 'e1 d1 c1', g1: 'h1' },
    },
    {
      from: 'd3', to: 'h7', name: 'Qxh7#', tip: 'Look at the queen on d3',
      legal: { a3: 'a4', c3: 'a4 b5 d5 e4 e2 d1 a2', d3: 'c4 b5 e4 f5 g6 h7 e2 d2 d1 c2', e3: 'e4 f4', b2: 'b3 b4', f2: 'f3', g2: 'g3 g4', h2: 'h3 h4', a1: 'a2', b1: 'a2 c2', f1: 'e1 d1 c1', g1: 'h1' },
    },
  ]
  const squares = [...board.children]
  const start = squares.map((s) => [s.innerHTML, s.getAttribute('aria-label'), s.className])
  const at = (name) => squares.find((s) => s.dataset.square === name)
  const status = $('#status')
  const hint = $('#hint')
  const again = $('#again')
  let step = 0, chosen, busy = false, hints = 0, run = 0
  const wait = (ms) => new Promise((done) => setTimeout(done, ms))
  const say = (title, detail, mood = '') => {
    status.querySelector('b').textContent = title
    status.querySelector('span').textContent = detail
    status.className = 'status'
    status.offsetWidth // Restart the animation.
    if (mood) status.classList.add(mood)
  }
  const clear = (...names) => { for (const s of squares) s.classList.remove(...names) }
  const choose = (square) => {
    clear('chosen', 'can', 'tip')
    chosen = square
    if (!square) return
    square.classList.add('chosen')
    for (const to of steps[step].legal[square.dataset.square].split(' ')) at(to).classList.add('can')
  }
  async function slide(from, to) {
    const a = at(from), b = at(to), piece = a.querySelector('img')
    const [p, q] = [a.getBoundingClientRect(), b.getBoundingClientRect()]
    if (!still.matches) {
      a.style.zIndex = 3
      const move = piece.animate([{ transform: 'none' }, { transform: `translate(${(q.left - p.left) / 2}px, ${(q.top - p.top) / 2}px) scale(1.3)` }, { transform: `translate(${q.left - p.left}px, ${q.top - p.top}px)` }], { duration: 240, easing: 'cubic-bezier(.4,0,.3,1)' })
      await move.finished.catch(() => {})
      a.style.zIndex = ''
    }
    return () => {
      b.replaceChildren(piece)
      b.setAttribute('aria-label', to + a.getAttribute('aria-label').slice(2))
      a.setAttribute('aria-label', from + ', empty')
      clear('last')
      a.classList.add('last')
      b.classList.add('last')
    }
  }
  async function attempt(from, to) {
    const { name, ...right } = steps[step], mine = run
    choose()
    busy = true
    if (from !== right.from || to !== right.to) {
      await slide(from, to)
      if (mine !== run) return
      busy = false
      return say('Try again', 'Find a stronger move', 'no')
    }
    const land = await slide(from, to)
    if (mine !== run) return
    land()
    hints = 0
    if (step === 0) {
      at('g8').classList.add('check')
      say('Correct', name + ', and Black has to take', 'yes')
      await wait(800)
      if (mine !== run) return
      const reply = await slide('g7', 'f6')
      if (mine !== run) return
      reply()
      clear('check')
      step = 1
      busy = false
      return say('White to move', 'Now finish it')
    }
    // Gold spreads out from the queen, as it does in the app.
    const end = squares.indexOf(at('h7'))
    squares.forEach((s, i) => {
      s.style.animationDelay = Math.hypot((i % 8) - (end % 8), (i >> 3) - (end >> 3)) * 60 + 'ms'
      s.classList.add('wave')
    })
    at('g8').classList.add('mated')
    board.classList.add('won', 'locked')
    hint.hidden = true
    again.hidden = false
    say('Checkmate', name + '. One solved, 29,999 to go', 'yes')
  }
  function pick(square) {
    if (busy || !square) return
    const name = square.dataset.square
    if (square === chosen) return choose()
    if (chosen && square.classList.contains('can')) return attempt(chosen.dataset.square, name)
    choose(steps[step].legal[name] ? square : undefined)
  }
  board.addEventListener('click', (e) => pick(e.target.closest('[data-square]')))
  board.addEventListener('keydown', (e) => {
    const by = { ArrowLeft: -1, ArrowRight: 1, ArrowUp: -8, ArrowDown: 8 }[e.key]
    if (e.key === 'Escape') return choose()
    if (!by) return
    e.preventDefault()
    const now = squares.indexOf(document.activeElement), next = now + by
    if (now < 0 || !squares[next] || (Math.abs(by) === 1 && now >> 3 !== next >> 3)) return
    squares[now].tabIndex = -1
    squares[next].tabIndex = 0
    squares[next].focus()
  })
  hint.addEventListener('click', () => {
    if (busy) return
    const { from, to, tip, name } = steps[step]
    choose()
    at(from).classList.add('tip')
    if (hints++) at(to).classList.add('tip')
    say('White to move', hints > 1 ? 'Try ' + name : tip)
  })
  again.addEventListener('click', () => {
    run++
    step = hints = 0
    busy = false
    choose()
    squares.forEach((s, i) => {
      s.innerHTML = start[i][0]
      s.setAttribute('aria-label', start[i][1])
      s.className = start[i][2]
      s.style.animationDelay = ''
    })
    board.classList.remove('won', 'locked')
    hint.hidden = false
    again.hidden = true
    hint.focus()
    say('White to move', 'Black’s bishop just took on f4')
  })
}

/* Streaks. Only the fire on screen plays. */
const fire = $('#fire')
if (fire) {
  const clips = [...fire.children]
  const buttons = document.querySelectorAll('.states button')
  const pause = $('#pause')
  let paused = still.matches, near = false
  const lit = (clip) => !clip.hidden && near && !paused
  const update = () => {
    for (const clip of clips) {
      if (!lit(clip)) clip.pause()
      else if (clip.src) clip.play().catch(() => {})
      else
        load(clip.dataset.src).then((src) => {
          clip.src ||= src
          if (lit(clip)) clip.play().catch(() => {})
        })
    }
    pause.textContent = paused ? 'Play the fire' : 'Pause the fire'
  }
  for (const button of buttons) {
    button.addEventListener('click', () => {
      for (const b of buttons) b.setAttribute('aria-pressed', String(b === button))
      for (const clip of clips) clip.hidden = clip.dataset.streak !== button.dataset.streak
      update()
    })
  }
  pause.addEventListener('click', () => {
    paused = !paused
    update()
  })
  new IntersectionObserver(([entry]) => {
    near = entry.isIntersecting
    update()
  }).observe(fire)
  update()
}
