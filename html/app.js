// The page at the door of the range and the score on the screen. The server decides everything.
const root = document.getElementById('app')
const hud = document.getElementById('hud')
const count = document.getElementById('count')
const S = { labels: {}, config: {}, data: null, result: null, tab: 'test', gun: null, bet: 0, wins: 1, match: null, weapon: null, top: null, sure: false, busy: false, err: null }
let clockTimer = null, poll = null, countTimer = null, shown = false, paused = false

const t = (key, ...args) => {
  let text = S.labels[key] ?? key
  for (const a of args) text = text.replace('%s', () => a)
  return text
}
const number = n => Number(n || 0).toLocaleString('en-US')
const money = n => '$' + number(n)
const list = v => Array.isArray(v) ? v : []

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null) continue
    if (k === 'class') el.className = v
    else if (k === 'text') el.textContent = v
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v)
    else if (k.includes('-') || k === 'role') el.setAttribute(k, v)
    else el[k] = v
  }
  for (const kid of kids.flat()) if (kid) el.append(kid)
  return el
}
function icon(...paths) {
  const NS = 'http://www.w3.org/2000/svg', el = document.createElementNS(NS, 'svg')
  el.setAttribute('viewBox', '0 0 24 24')
  el.setAttribute('class', 'icon')
  el.setAttribute('aria-hidden', 'true')
  for (const d of paths) {
    const p = document.createElementNS(NS, 'path')
    p.setAttribute('d', d)
    el.append(p)
  }
  return el
}
const CLOSE = ['M6 6l12 12M18 6L6 18']
const CHECK = ['M5 12.5l4.5 4.5L19 7.5']
const LOCK = ['M6 11h12v9H6z', 'M8.5 11V8a3.5 3.5 0 0 1 7 0v3']
const TARGET = ['M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18', 'M12 8a4 4 0 1 0 0 8a4 4 0 1 0 0-8', 'M12 12h.01']

async function post(name, body = {}) {
  try {
    const res = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(body) })
    return (await res.json()) || {}
  } catch {
    return { ok: false, err: 'err_generic' }
  }
}

/* ------------------------------------------------------------ the page */
async function refresh() {
  const res = await post('page')
  if (root.hidden || !res.ok || JSON.stringify(res) === JSON.stringify(S.data)) return
  S.data = res
  draw()
}
async function ask(name, body) {
  if (S.busy) return
  S.busy = true
  S.err = null
  draw()
  const res = await post(name, body)
  S.busy = false
  S.sure = false
  if (root.hidden) return
  if (!res.ok) S.err = t(res.err || 'err_generic', res.arg ?? '')
  else if (name === 'licence') S.result = { kind: 'licence', days: res.arg }
  draw()
  refresh()
}
async function showTop(id) {
  S.top = S.top?.id === id ? null : { id, rows: null }
  draw()
  if (!S.top) return
  const res = await post('top', { id })
  if (S.top?.id !== id) return
  S.top.rows = list(res.rows)
  draw()
}
const fact = (label, value) => h('div', { class: 'fact' }, h('span', { text: label }), h('b', { text: value }))
const btn = (text, onclick, cls = '', disabled = false) => h('button', { class: 'btn ' + cls, text, onclick, disabled: S.busy || disabled })
const choice = (label, key, values, name = String) => h('div', { class: 'field' }, h('span', { text: label }), h('div', { class: 'seg', role: 'group', 'aria-label': label },
  list(values).map(v => h('button', { text: name(v), 'aria-pressed': String(v === S[key]), onclick: () => { S[key] = v; S.top = null; draw() } }))))
const weapon = id => t('weapon_' + id)
const medalDisc = m => h('span', { class: 'disc m' + m, title: t('medal_' + m), 'aria-hidden': 'true', text: m ? String(4 - m) : '–' })
// Somebody else has the place, or this player is busy: nothing can be started.
const blocked = () => S.data.full || S.data.busy

function resultCard(r) {
  const card = (kind, disc, title, ...lines) => h('section', { class: 'card result ' + kind, role: 'status' }, disc, h('div', {}, h('b', { text: title }), lines.filter(Boolean).map(text => h('p', { class: 'help', text }))))
  const good = () => h('span', { class: 'disc done' }, icon(...CHECK)), bad = () => h('span', { class: 'disc' }, icon(...CLOSE))
  if (r.kind === 'licence') return card('good', good(), t('licence_bought', r.days))
  if (r.kind === 'test') {
    const name = t('step_' + S.config.steps[r.step - 1]?.id)
    if (r.done) return card('good', good(), t('result_all'))
    if (r.passed) return card('good', good(), t('result_passed', name), t('result_hits', r.hits, r.need))
    return card('bad', bad(), t('result_failed', name), r.why === 'save' ? t('result_save') : r.why === 'hold' ? t('result_hold') : t('result_hits', r.hits, r.need))
  }
  const goals = list(r.goals), next = goals[r.medal]
  return card(r.medal ? 'good' : '', medalDisc(r.medal), `${t('result_score', number(r.score))} · ${t('medal_' + r.medal)}`,
    r.best ? t('result_best') : null, next ? t('result_next', number(next - r.score), t('medal_' + (r.medal + 1))) : null)
}

function testTab() {
  const l = S.data.licence
  if (!l) return [h('p', { class: 'help', text: t('err_no_licences') })]
  const get = text => S.sure
    ? h('div', { class: 'acts' }, btn(t('licence_sure', money(l.price)), () => ask('licence', { price: l.price }), 'go'), btn(t('close'), () => { S.sure = false; draw() }))
    : h('div', { class: 'acts' }, btn(text, () => { S.sure = true; draw() }, l.left ? '' : 'go'))
  const terms = () => h('p', { class: 'help', text: t('licence_terms', money(l.price), l.days) })
  if (l.blocked) return [h('section', { class: 'card' }, h('p', { text: t('err_licence_blocked', l.blocked) }))]
  if (l.left) return [h('section', { class: 'card' }, h('b', { text: t('licence_valid', l.left) }), h('p', { class: 'help', text: t('licence_renew') }), terms(), get(t('licence_extend')))]
  if (l.tested) return [h('section', { class: 'card open' }, h('p', { text: t('licence_ready') }), terms(), get(t('licence_get')))]
  const done = S.data.steps
  return [h('p', { text: t('licence_none') }),
    h('section', { class: 'card' }, S.config.steps.map((s, i) => {
      const state = i < done ? 'done' : i === done ? 'now' : 'later'
      const again = S.result?.kind === 'test' && !S.result.passed && S.result.step === i + 1
      return h('div', { class: 'row' }, h('span', { class: 'disc ' + state, 'aria-hidden': 'true' }, state === 'done' ? icon(...CHECK) : String(i + 1)),
        h('div', { class: 'what' }, h('b', { text: t('step_' + s.id) }), h('small', { text: t('step_' + s.id + '_text') }), h('small', { text: t('step_need', s.need, s.targets, s.rounds) })),
        h('div', { class: 'end' }, state === 'now' ? btn(t(again ? 'again' : 'start'), () => ask('test'), 'go', blocked()) : h('small', { text: t(state === 'done' ? 'step_done' : 'step_later') })))
    })),
    terms(), h('p', { class: 'help', text: t('test_help') })]
}

function soloTab() {
  const scores = S.data.scores || {}
  return [choice(t('weapon'), 'gun', S.config.weapons, weapon),
    ...S.config.levels.map((level, i) => {
      const n = i + 1, id = S.gun + n, mine = scores[id], open = n === 1 || (scores[S.gun + i]?.medal || 0) > 0, top = S.top?.id === id ? S.top : null
      return h('section', { class: 'card' },
        h('div', { class: 'row' }, open ? medalDisc(mine?.medal || 0) : h('span', { class: 'disc', title: t('locked') }, icon(...LOCK)),
          h('div', { class: 'what' }, h('b', { text: t('level', n) }), h('small', { text: [t('level_targets', level.targets), level.move ? t('level_move') : '', level.hold ? t('level_hold') : ''].filter(Boolean).join(', ') }),
            h('small', { text: !open ? t('locked_help', i) : mine ? `${t('best', number(mine.score))} · ${t('medal_' + mine.medal)}` : t('not_yet') })),
          h('div', { class: 'end' }, btn(open ? t('start') : t('locked'), () => ask('solo', { id }), open ? 'go' : '', !open || blocked()))),
        h('button', { class: 'link', text: t(top ? 'top_hide' : 'top'), 'aria-expanded': String(!!top), onclick: () => showTop(id) }),
        top?.rows ? top.rows.length ? h('div', { class: 'top' }, top.rows.flatMap((r, k) => [h('span', { text: k + 1 + '.' }), h('span', { text: r.name }), h('span', { text: t('medal_' + r.medal) }), h('span', { text: number(r.score) })])) : h('small', { text: t('top_none') }) : null)
    })]
}

const matchText = id => t(`match_${id}_text`, S.config.penalty)
function offer(o) {
  return h('section', { class: 'card open' },
    h('b', { text: o.mine ? t('waiting') : t('looking', o.name) }),
    fact(t('match_type'), t('match_' + o.match)), h('p', { class: 'help', text: matchText(o.match) }), fact(t('weapon'), weapon(o.weapon)), fact(t('wins'), String(o.wins)),
    fact(t('bet'), o.bet ? money(o.bet) : t('no_bet')), o.bet ? fact(t('pot'), money(o.bet * 2)) : null,
    h('div', { class: 'acts' }, o.mine ? btn(t('stop_waiting'), () => ask('leave'))
      : btn(o.bet ? t('play_for', money(o.bet)) : t('play'), () => ask('join', { id: o.id }), 'go', o.bet > S.data.money || S.data.used || S.data.busy)),
    !o.mine && o.bet > S.data.money ? h('p', { class: 'help', text: t('err_money') }) : null,
    !o.mine && S.data.used ? h('p', { class: 'help', text: t('err_in_use') }) : null)
}
function matchTab() {
  const c = S.config, d = S.data
  if (d.match) return [h('p', { text: t('match_on') })]
  if (d.open) return [offer(d.open)]
  const input = h('input', { type: 'number', id: 'bet', min: 0, max: c.maxBet, step: 50, value: S.bet, oninput: e => { S.bet = Math.max(0, Math.min(c.maxBet, Math.floor(Number(e.target.value) || 0))) } })
  return [h('section', { class: 'card' }, h('b', { text: t('new_match') }),
    choice(t('match_type'), 'match', c.matches, id => t('match_' + id)), h('p', { class: 'help', text: matchText(S.match) }),
    choice(t('weapon'), 'weapon', c.weapons, weapon), choice(t('wins'), 'wins', c.wins),
    c.maxBet > 0 ? h('label', { class: 'field' }, h('span', { text: `${t('bet')} (${t('up_to', money(c.maxBet))})` }), input) : null,
    c.maxBet > 0 ? h('p', { class: 'help', text: t('bet_help') }) : null,
    h('div', { class: 'acts' }, btn(t('find'), () => ask('host', { bet: S.bet, wins: S.wins, match: S.match, weapon: S.weapon }), 'go', d.busy)))]
}

const TABS = { test: testTab, solo: soloTab, match: matchTab }
function draw() {
  const d = S.data
  if (!d) return
  const active = [...root.querySelectorAll('button, input')].indexOf(document.activeElement), said = document.activeElement?.textContent
  const scroll = root.querySelector('.body')?.scrollTop || 0
  root.replaceChildren(
    h('header', { class: 'head' }, h('span', { class: 'logo' }, icon(...TARGET)), h('div', {}, h('h1', { text: t('title') }), h('small', { text: d.name })),
      h('button', { class: 'x', title: t('close'), 'aria-label': t('close'), onclick: () => post('close') }, icon(...CLOSE))),
    h('nav', { class: 'tabs', role: 'tablist' }, Object.keys(TABS).map(id => h('button', { role: 'tab', text: t('tab_' + id), 'aria-selected': String(S.tab === id), onclick: () => { S.tab = id; S.err = null; S.sure = false; draw() } }))),
    h('div', { class: 'body' },
      S.err ? h('p', { class: 'err', text: S.err, role: 'alert' }) : null,
      S.result ? resultCard(S.result) : null,
      d.full && !d.match ? h('p', { class: 'help', text: t('err_full') }) : null,
      TABS[S.tab]()))
  root.querySelector('.body').scrollTop = scroll
  const again = active >= 0 && root.querySelectorAll('button, input')[active]
  if (again && again.textContent === said) again.focus({ preventScroll: true })
}

/* ------------------------------------------------------------ the score */
let H = null // what the panel shows during a round
function panel(d) {
  clearInterval(clockTimer)
  hud.className = ['right', 'left', 'top-left'].includes(d.position) ? d.position : 'right'
  const s = d.session, w = d.waiting
  shown = !!(s || w)
  hud.hidden = !shown || paused
  if (!s) { H = null; count.hidden = true }
  if (s) {
    H = { s, command: d.command, scores: list(s.names).map(() => 0), wins: list(s.names).map(() => 0), down: 0, n: 0, of: 0, round: 1, left: null, gain: null, say: t('ready') }
    return drawHud()
  }
  if (!w) return hud.replaceChildren()
  const clock = h('span', { class: 'clock' }), till = performance.now() + w.left
  const tick = () => {
    const sec = Math.max(0, Math.ceil((till - performance.now()) / 1000))
    clock.textContent = `${Math.floor(sec / 60)}:${String(sec % 60).padStart(2, '0')}`
  }
  tick()
  clockTimer = setInterval(tick, 500)
  hud.replaceChildren(h('div', { class: 'bar' }, h('h3', { text: t('waiting') }), clock), fact(t('bet'), w.bet ? money(w.bet) : t('no_bet')), h('small', { text: t('wait_help') }),
    d.command ? h('small', { text: t('leave_hint', d.command) }) : '')
}
function drawHud() {
  if (!H) return
  const s = H.s, two = s.kind === 'match'
  const title = two ? (s.bet ? t('playing_for', money(s.bet * 2)) : t('match_' + s.match)) : s.kind === 'test' ? t('step_' + S.steps?.[s.step - 1]) : `${weapon(s.weapon)} · ${t('level', String(s.challenge).slice(-1))}`
  const next = s.kind === 'solo' ? list(s.goals).findIndex(g => H.scores[0] < g) : -1
  const bar = h('div', { class: 'time' }, H.stay ? h('i', {}) : null)
  hud.replaceChildren(
    h('div', { class: 'bar' }, h('h3', { text: title }), two && s.winsTo > 1 ? h('small', { text: t('round', H.round) }) : ''),
    ...(s.kind === 'test' ? [h('div', { class: 'side me' }, h('span', { class: 'who', text: t('targets_hit') }), h('span', { class: 'left', text: `${H.down}/${s.need}` }))]
      : list(s.names).map((name, i) => h('div', { class: 'side' + (i + 1 === s.side ? ' me' : '') },
        h('span', { class: 'who' }, two ? name : t('points'), two && s.winsTo > 1 ? h('small', { text: `${t('wins')} ${H.wins[i]}/${s.winsTo}` }) : null), h('span', { class: 'left', text: number(H.scores[i]) })))),
    next >= 0 ? fact(t('medal_' + (next + 1)), number(s.goals[next])) : '',
    H.left === null ? '' : H.left > 0 ? fact(t('rounds_left'), String(H.left)) : h('b', { class: 'low', text: '! ' + t('empty') }),
    H.n ? h('small', { text: t('wave', H.n, H.of) }) : '', bar,
    H.say ? h('p', { text: H.say }) : h('p', { class: 'gain' + (H.gain < 0 ? ' minus' : ''), text: H.gain ? (H.gain > 0 ? '+' : '−') + Math.abs(H.gain) : '' }),
    h('small', { text: t('controls') }))
  const line = bar.firstChild, left = H.stay ? H.till - performance.now() : 0
  if (line && left > 0) line.animate([{ transform: `scaleX(${left / H.stay})` }, { transform: 'scaleX(0)' }], { duration: left, fill: 'forwards' })
  else if (line) line.remove()
}
const NEWS = {
  round: d => Object.assign(H, { scores: H.scores.map(() => 0), down: 0, n: 0, of: d.waves, round: d.round, stay: 0, gain: null, say: H.keep || t('ready'), keep: null }),
  wave: d => Object.assign(H, { n: d.n, of: d.of, stay: d.stay, till: performance.now() + d.stay, say: null }),
  score: d => {
    H.scores = list(d.scores)
    if (d.side === H.s.side) { H.down = d.down; H.gain = H.s.kind === 'test' ? null : d.points }
  },
  ammo: d => { H.left = d.left },
  between: d => {
    H.wins = list(d.wins)
    H.keep = d.winner ? t('round_won', H.s.names[d.winner - 1]) : t('round_draw')
  }
}

window.addEventListener('message', ({ data }) => {
  if (data.labels) S.labels = data.labels
  if (data.steps) S.steps = data.steps
  if (data.action === 'open') {
    const c = S.config = data.config, r = data.result || null
    const keep = (key, values) => { if (!list(values).includes(S[key])) S[key] = values[0] }
    S.data = data.data
    S.result = r
    S.err = S.top = null
    S.sure = S.busy = false
    S.bet = c.bet
    keep('gun', c.weapons)
    keep('weapon', c.weapons)
    keep('match', c.matches)
    keep('wins', c.wins)
    if (r) S.tab = r.kind
    else if (!root.dataset.used) S.tab = S.data.licence && !S.data.licence.left ? 'test' : 'solo'
    root.dataset.used = '1'
    root.hidden = false
    draw()
    clearInterval(poll)
    poll = setInterval(() => { if (document.activeElement?.id !== 'bet' && !S.busy && !S.sure) refresh() }, 3000)
  } else if (data.action === 'close') {
    root.hidden = true
    clearInterval(poll)
  } else if (data.action === 'panel') panel(data)
  else if (data.action === 'count') {
    clearTimeout(countTimer)
    count.textContent = data.n || t('go')
    count.hidden = !H || paused
    countTimer = setTimeout(() => { count.hidden = true }, 950)
  } else if (data.action === 'hide') { paused = data.hidden === true; hud.hidden = !shown || paused }
  else if (H && NEWS[data.action]) { NEWS[data.action](data); drawHud() }
})
window.addEventListener('keydown', e => { if (e.key === 'Escape' && !root.hidden) post('close') })
