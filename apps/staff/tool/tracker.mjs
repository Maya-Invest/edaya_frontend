// Run with Bun to read the actual Svelte QA, navigation and modal catalogs.
// This only writes documentation below apps/staff/tracker.
import assert from 'node:assert/strict'
import { createHash } from 'node:crypto'
import { existsSync, mkdirSync, readdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join, relative, resolve } from 'node:path'
import { QA_TEMPLATE_MATRIX } from '../../../../edaya_frontend/apps/webapp/scripts/qa-template-matrix.ts'
import { ROUTE_MODAL_CATALOG } from '../../../../edaya_frontend/apps/webapp/src/lib/modal/route-modal-catalog.ts'
import { NAV_MODULE_DEFS } from '../../../../edaya_frontend/apps/webapp/src/lib/navigation/nav-catalog.ts'

const base = resolve(import.meta.dir, '../tracker')
const web = resolve(import.meta.dir, '../../../../edaya_frontend/apps/webapp')
const routes = join(web, 'src/routes')
const read = path => readFileSync(path, 'utf8')
const fields = text => text.split(/\s*\|\s*/).map(s => s.trim())
const lines = name => read(join(base, name)).split(/\r?\n/).map(s => s.trim()).filter(Boolean)
const unique = (list, label) => assert.equal(new Set(list).size, list.length, 'Duplicate ' + label)
const digest = data => createHash('sha256').update(JSON.stringify(data)).digest('hex').slice(0, 16)
const slug = name => name.toLowerCase().replaceAll(' ', '-')
const file = name => slug(name) + '.md'
const code = text => '\x60' + text + '\x60'
const escape = text => text.replaceAll('|', '\\|').replaceAll('\n', ' ')
const stageNames = ['Assess', 'Fix plan', 'Placement', 'Build', 'Compare']
const pilot = new Set('S001 R122 R128 R072 R102 R103 R110 R093 R094 R097 R098 R101 R113 R114 R120'.split(' '))

// A directory can have two entry files. A single optional parameter can also
// represent two independent milestones, unless a dedicated index owns the list.
export function inventory(files) {
  const pages = new Map()
  const support = []
  for (const path of [...files].sort()) {
    if (!/(^|\/)\+/.test(path)) continue
    if (/(^|\/)\+(layout|error)\.(svelte|ts|js)$/.test(path)) {
      support.push(path)
      continue
    }
    if (!/(^|\/)\+page\.(svelte|ts|js)$/.test(path)) {
      assert(!/(^|\/)\+(page|layout|error|server)/.test(path), 'Classify new Svelte entry ' + path)
      continue
    }
    const dir = dirname(path)
    if (!pages.has(dir)) pages.set(dir, [])
    pages.get(dir).push(path)
  }
  const result = new Map()
  for (const [dir, entries] of pages) {
    const parts = dir.split('/').filter(p => p !== '.' && !/^\(.*\)$/.test(p))
    const prefix = '/' + parts.join('/')
    const addresses = [prefix.replace(/\[\[(\w+)\]\]/g, '[$1]')]
    if (/\/\[\[\w+\]\]$/.test(prefix) && !pages.has(dirname(dir))) {
      addresses.push(dirname(prefix))
    }
    const layouts = support.filter(p => dirname(p) === '.' || (dir + '/').startsWith(dirname(p) + '/'))
    for (const url of addresses) {
      assert(!result.has(url), 'Two sources claim ' + url)
      result.set(url, { dir, entries, layouts })
    }
  }
  for (const path of support) {
    assert([...result.values()].some(row => row.layouts.includes(path)), 'Unassigned layout ' + path)
  }
  return { pages, support, result }
}

export function sortGraph(rows) {
  const byId = new Map(rows.map(r => [r.id, r]))
  unique(rows.map(r => r.id), 'milestone ID')
  unique(rows.map(r => r.url), 'milestone address')
  const incoming = new Map(rows.map(r => [r.id, new Set(r.needs)]))
  for (const r of rows) {
    unique(r.needs, 'dependency of ' + r.id)
    for (const dep of r.needs) assert(byId.has(dep), r.id + ' needs unknown ' + dep)
  }
  // Choose the earliest authored row among the currently available ones.
  const sorted = []
  while (incoming.size) {
    const row = rows.find(r => incoming.get(r.id)?.size === 0)
    assert(row, 'Dependency cycle blocks ' + [...incoming.keys()].join(', '))
    incoming.delete(row.id)
    for (const deps of incoming.values()) deps.delete(row.id)
    sorted.push(row)
  }
  return sorted
}

export function readPlan(inv, plan = lines('plan.txt')) {
  let group
  const rows = []
  const sources = new Map(inv.result)
  sources.set('(app)', { dir: '(app)', entries: ['(app)/+layout.svelte'], layouts: inv.support.filter(p => dirname(p) === '.') })
  for (const line of plan) {
    if (line.startsWith('# ')) {
      group = line.slice(2)
      continue
    }
    const [id, url, deps, title, scope, extra] = fields(line)
    assert(extra === undefined && group && /^(R\d{3}D?|S001)$/.test(id) && deps && title && scope, 'Bad plan row ' + line)
    assert(sources.has(url), 'Unknown or duplicate URL ' + url)
    assert.equal(id === 'S001', url === '(app)')
    const source = sources.get(url)
    sources.delete(url)
    const kind = id === 'S001' ? 'Shell' : source.dir === '__design' ? 'Dev' :
      source.entries.some(p => p.endsWith('+page.ts') && /\bredirect\(/.test(read(join(routes, p)))) && id !== 'R129'
        ? 'Redirect' : source.dir.includes('/(tabs)/') ? 'Tab' : 'Page'
    rows.push({ id, url, group, title, scope, kind, ...source, needs: deps === '-' ? [] : deps.split(/\s+/),
      qa: [], modals: [], nav: [], journeys: [] })
  }
  assert.equal(sources.size, 0, 'Missing milestones for ' + [...sources.keys()].join(', '))
  const sorted = sortGraph(rows)
  for (const [i, row] of sorted.entries()) {
    row.order = i + 1
    row.unlocks = sorted.filter(r => r.needs.includes(row.id)).map(r => r.id)
    const all = new Set(row.needs.flatMap(id => [id, ...sorted.find(r => r.id === id).all]))
    row.all = sorted.filter(r => all.has(r.id)).map(r => r.id)
    if (row.dir.startsWith('(app)/')) assert(all.has('S001'), row.id + ' bypasses shell')
    if (row.kind === 'Redirect') assert(row.needs.length, 'Redirect must list target ' + row.id)
  }
  return sorted
}

// The QA matrix uses different placeholder names (dayId, deliveryId, …).
const address = url => url.replace(/\[\w+\]/g, '[]')
function bindCoverage(rows) {
  const registered = JSON.parse(read(join(web, 'tests/integration/features.json')))
  const endpoint = item => item.endpoint.replace(/^https?:\/\/[^/]+/, '')
  const key = item => JSON.stringify([item.module, endpoint(item), item.action])
  const definitions = new Map(registered.map(item => [key(item), item.id]))
  unique(registered.map(key), 'registered scenario')
  unique(QA_TEMPLATE_MATRIX.map(key), 'QA scenario')
  const owner = url => {
    const exact = rows.filter(r => address(r.url) === address(url))
    const matches = exact.length ? exact : rows.filter(r => {
      const prefix = r.url.split('/[...')[0]
      return prefix !== r.url && (url === prefix || url.startsWith(prefix + '/'))
    })
    assert.equal(matches.length, 1, 'QA or navigation needs a unique owner for ' + url)
    return matches[0]
  }
  for (const item of QA_TEMPLATE_MATRIX) {
    const path = endpoint(item)
    const separate = ['Auth', 'Onboarding'].includes(item.module)
    const id = separate ? item.module.toLowerCase() + '.' + digest(key(item)).slice(0, 8) : definitions.get(key(item))
    assert(id, 'Unregistered action ' + key(item))
    definitions.delete(key(item))
    let url = path.split('?')[0]
    if (['(app)', '(multi-comptes)'].includes(url)) url = '(app)'
    // QA shorthand groups token acceptance under the generic invitation page.
    if (url === '/invite' && item.module === 'Auth') url = '/invite/[role]/[token]'
    owner(url).qa.push({ id, path, action: item.action })
  }
  assert.equal(definitions.size, 0, 'Unmapped registered scenarios ' + [...definitions.values()])
  unique(rows.flatMap(r => r.qa.map(q => q.id)), 'QA identifier')
  for (const [section, items] of Object.entries(NAV_MODULE_DEFS)) {
    for (const item of items) {
      const url = item.classSegment ? '/classes/[classId]/' + item.href : item.href
      owner(url).nav.push({ section, key: item.key, permissions: [...new Set(item.permissions)] })
    }
  }
  unique(ROUTE_MODAL_CATALOG.map(m => m.routeFamily), 'modal family')
  for (const entry of ROUTE_MODAL_CATALOG) {
    const matches = rows.filter(r => entry.pathnamePattern.test(r.url.replace(/\[\w+\]/g, 'sample')))
    assert(matches.length, 'No route for modal family ' + entry.routeFamily)
    for (const row of matches) row.modals.push({ family: entry.routeFamily, actions: [...entry.modalNames] })
  }
  return registered.length
}

function readJourneys(byId) {
  const journeys = lines('journeys.txt').map(line => {
    const [id, title, deps, scope] = fields(line)
    const needs = deps.split(' ')
    assert(/^J\d{2}$/.test(id) && title && scope && needs.length > 1, 'Bad journey ' + line)
    unique(needs, 'journey dependency ' + id)
    for (const rid of needs) {
      assert(byId.has(rid), id + ' references unknown ' + rid)
      byId.get(rid).journeys.push(id)
    }
    return { id, title, needs, scope }
  })
  unique(journeys.map(j => j.id), 'journey ID')
  return journeys
}

export function graph() {
  const inv = inventory(readdirSync(routes, { recursive: true }))
  const rows = readPlan(inv)
  const byId = new Map(rows.map(r => [r.id, r]))
  const registered = bindCoverage(rows)
  const journeys = readJourneys(byId)
  return { inv, rows, byId, registered, journeys }
}

const proof = id => 'evidence/' + id + '.json'
const complete = row => row.progress === 5 && !row.reopened
const emptyFields = keys => Object.fromEntries(keys.map(k => [k, '']))
export function template(row) {
  const { id, title, needs, scope, url, qa, nav, modals } = row
  const contract = digest({ id, title, needs, scope, url, qa, nav, modals, entries: row.entries, layouts: row.layouts })
  if (!url) return { id, contract, confirmed: false, result: '' }
  return {
    id, url, contract, confirmedThrough: 0, blocker: '',
    assess: emptyFields(['svelteBaseline', 'grantsStatesAndActions', 'repetition', 'inputsAsLabels', 'fullScreenPopups', 'otherFindings']),
    fixes: emptyFields(['changesAndAcceptanceCriteria']),
    placement: emptyFields(['featureAndFiles', 'controllerAndScopes', 'rustOperationsAndGrants']),
    build: emptyFields(['implementation', 'testResults']),
    compare: emptyFields(['beforeAfter', 'visualImprovement', 'impeccable', 'emil', 'behaviorAndAccessParity', 'otherSourceActions']),
    scenarios: emptyFields(qa.map(q => q.id)),
    modalActions: emptyFields([...new Set(modals.flatMap(m => m.actions))].sort()),
  }
}

function requireText(value, field) {
  assert(typeof value === 'string' && value.trim() && !/^(todo|tbd|pending|n\/a|[-—])$/i.test(value.trim()), 'Missing evidence for ' + field)
}

export function validateProof(row, record, byId) {
  const shape = template(row)
  const { id } = row
  assert(record.id === id && record.url === row.url && record.contract === shape.contract,
    id + ' changed. Reconcile its evidence with --template before confirming.')
  const open = row.needs.filter(dep => !complete(byId.get(dep)))
  if (!row.url) {
    assert.equal(typeof record.confirmed, 'boolean')
    if (record.confirmed) {
      assert(!open.length, id + ' still needs ' + open)
      requireText(record.result, id)
    }
    return
  }
  const n = record.confirmedThrough
  assert(Number.isInteger(n) && n >= 0 && n <= 5, 'Invalid stage ' + id)
  if (n >= 4) assert(!open.length, id + ' still needs ' + open)
  assert(typeof record.blocker === 'string' && !(n === 5 && record.blocker.trim()), 'Unresolved blocker ' + id)
  const steps = ['assess', 'fixes', 'placement', 'build', 'compare', 'scenarios', 'modalActions']
  for (const key of steps.slice(0, n === 5 ? steps.length : n)) {
    for (const field of Object.keys(shape[key])) requireText(record[key]?.[field], [id, key, field].join('.'))
  }
}

function loadProgress({ rows, journeys, byId }) {
  const ids = new Set([...rows, ...journeys].map(r => r.id))
  const dir = join(base, 'evidence')
  if (existsSync(dir)) {
    for (const path of readdirSync(dir)) {
      if (path.endsWith('.json')) assert(ids.has(path.slice(0, -5)), 'Orphan evidence ' + path)
    }
  }
  for (const row of [...rows, ...journeys]) {
    const path = join(base, proof(row.id))
    row.started = existsSync(path)
    const record = row.started ? JSON.parse(read(path)) : template(row)
    validateProof(row, record, byId)
    row.seededChecks = record.seededChecks ?? []
    row.progress = record.confirmedThrough ?? (record.confirmed ? 5 : 0)
    row.blocker = record.blocker?.trim()
    row.waiting = row.needs.filter(id => !complete(byId.get(id)))
  }
}

// Keep historical review completion separate from validation against a real worker.
// A reopened validation must not erase the ordered migration history.
export function applyLiveChecks(ctx, checks) {
  const rows = [...ctx.rows, ...ctx.journeys]
  const lookup = new Map(rows.map(r => [r.id, r]))
  unique(checks.map(c => c.key), 'live check')
  for (const r of rows) r.checks = []
  for (const check of checks) {
    assert(/^[a-z0-9-]+$/.test(check.key), 'Invalid live check key')
    requireText(check.task, check.key + '.task')
    const ids = check.ids.split(' ')
    unique(ids, 'live target')
    for (const id of ids) {
      assert(lookup.has(id), 'Unknown live target ' + id)
      lookup.get(id).checks.push(check)
    }
    if (check.result) {
      for (const field of ['worker', 'action', 'readback', 'evidence']) requireText(check.result[field], check.key + '.' + field)
      assert(/^1498[0234]$/.test(check.result.worker), 'Expected a disposable worker')
      assert(/^tool\/live\/[a-z-]+\.mjs$/.test(check.result.evidence) &&
        existsSync(resolve(base, '..', check.result.evidence)), 'Missing validation script')
    }
  }
  for (const row of rows) {
    assert.deepEqual(row.checks.map(c => c.key).sort(), [...row.seededChecks].sort(),
      'Reconcile seededChecks for ' + row.id)
    if (row.url && row.progress === 5) {
      assert(row.checks.length > 0, 'Missing seeded validation for ' + row.id)
    }
    row.reopened = row.checks.some(c => !c.result)
    if (!row.url) {
      row.waiting = row.needs.filter(id => !complete(lookup.get(id)))
      if (row.waiting.length) row.reopened = true
    }
  }
}

// The shared navigation suite must actually exercise each referenced address.
export function validateRouteChecks(ctx, cases) {
  for (const id of Object.keys(cases)) {
    assert(ctx.byId.get(id)?.url, 'Unknown route case ' + id)
  }
  for (const row of ctx.rows) {
    if (!row.checks.some(c => c.result?.evidence === 'tool/live/routes.mjs')) continue
    const entry = cases[row.id]
    assert(Array.isArray(entry) && entry.length === 3, 'Missing route case ' + row.id)
    const [input, destination, marker] = entry
    for (const value of [input, destination, marker]) requireText(value, row.id)
    assert(input.startsWith('/') && destination.startsWith('/') &&
      !input.startsWith('//') && !destination.startsWith('//'), 'Expected a local path ' + row.id)
    const parts = input.split('?')[0].split('/')
    const pattern = row.url.split('/')
    assert(pattern.every((part, i) => part.startsWith('[...') ||
      (part.startsWith('[') ? !!parts[i] : part === parts[i])) &&
      (parts.length === pattern.length || pattern.at(-1).startsWith('[...')),
      'Wrong route case ' + row.id)
  }
}

function liveReport(ctx, checks) {
  const out = ['# Seeded Rust validation', '', '[Tracker](README.md) · [Review procedure](guide.md)', '',
    checks.filter(c => c.result).length + ' / ' + checks.length + ' checks passed. [Replay the browser tests](../tool/live/README.md).', '',
    'Each check reopens every linked milestone until there is a recorded action and independent result on a disposable Rust worker. A journey also waits for its routes. The prior comparison evidence remains available.', '']
  for (const c of checks) {
    const refs = c.ids.split(' ').map(id => id.startsWith('J') ? '[' + id + '](journeys.md#' + id.toLowerCase() + ')' : link(ctx.byId.get(id)))
    out.push('## ' + c.key, '', refs.join(' · '), '', c.task, '')
    if (!c.result) out.push('**Reopened** ' + (c.note || 'Awaiting seeded validation.'), '')
    else out.push('**Passed on Rust ' + c.result.worker + '** · [Test](../' + c.result.evidence + ')', '', c.result.action, '', c.result.readback, '')
  }
  return out
}

const liveLinks = row => row.checks.map(c => '[' + c.key + '](live.md#' + c.key + ')').join(' · ')
const status = row => row.reopened ? 'Reopened' : complete(row) ? 'Verified' : row.blocker ? 'Blocked' :
  row.waiting.length ? 'Waiting' : row.started ? 'In review' : 'Ready'
const label = r => r.id === 'S001' ? 'App shell' : code(r.url)
const badges = row => stageNames.map((name, i) => (row.progress > i ? '✓ ' : '○ ') + name).join(' · ')
const link = (r, title = r.id) => '[' + title + '](' + file(r.group) + '#' + r.id.toLowerCase() + ')'
const evidence = r => r.started ? '[Evidence](' + proof(r.id) + ')' : 'No evidence yet'
const source = path => {
  const href = relative(base, join(routes, path)).split('/').map(p => encodeURIComponent(p).replaceAll('(', '%28').replaceAll(')', '%29')).join('/')
  return '[' + code(path) + '](' + href + ')'
}
const list = (ctx, ids) => ids.map(id => link(ctx.byId.get(id)) + ' ' + label(ctx.byId.get(id))).join(' · ') || 'None'

function details(ctx, group) {
  const out = ['# ' + group, '', '[Implementation order](README.md) · [Review procedure](guide.md) · [Journeys](journeys.md)', '',
    'Generated from [the plan](plan.txt) and the Svelte sources. Edit evidence separately. Each modal name is a candidate to check for access, target and tab applicability.', '']
  for (const row of ctx.rows.filter(r => r.group === group)) {
    const { id, title, order, kind, scope, needs, unlocks, entries, layouts, qa, nav, modals, journeys } = row
    out.push('## ' + id, '', '### ' + order + '. ' + title + ' · ' + label(row), '',
      '**' + status(row) + '** · ' + kind + (pilot.has(id) && row.progress < 5 ? ' · Pilot exists, recheck coverage' : '') + ' · ' + evidence(row), '',
      badges(row), '', ...(row.checks.length ? ['**Seeded Rust** ' + liveLinks(row), ''] : []), scope, '', '**Requires** ' + list(ctx, needs), '',
      '**Unlocks** ' + list(ctx, unlocks), '')
    if (row.blocker) out.push('**Blocked by** ' + escape(row.blocker), '')
    if (journeys.length) out.push('**Journeys** ' + journeys.map(j => '[' + j + '](journeys.md#' + j.toLowerCase() + ')').join(' · '), '')
    out.push('**Svelte** ' + entries.map(source).join(' · '), '',
      '**Inherited and shared files** ' + layouts.map(source).join(' · '), '')
    for (const item of nav) out.push('**Sidebar** ' + code(item.section + '.' + item.key) + ' · ' +
      (item.permissions.map(code).join(', ') || 'No catalog grant listed. Verify actual admission.'), '')
    for (const m of modals) out.push('**' + m.family + '** ' + m.actions.map(code).join(', '), '')
    if (!qa.length) out.push('No dedicated QA row. Add a direct URL test and record the source behavior in the review.', '')
    else {
      out.push('| Scenario | Svelte target | Source check |', '|---|---|---|')
      for (const q of qa) out.push('| ' + code(q.id) + ' | ' + code(q.path) + ' | ' + escape(q.action) + ' |')
      out.push('')
    }
  }
  return out
}

function journeyPage(ctx) {
  const out = ['# Cross-route journeys', '', '[Implementation order](README.md) · [Review procedure](guide.md)', '',
    'These checks cover interactions between completed routes. Each requires all the listed milestones and its own observed result.', '']
  for (const row of ctx.journeys) out.push('## ' + row.id, '', '**' + row.title + '** · ' + status(row) + ' · ' + evidence(row), '',
    row.scope, '', ...(row.checks.length ? ['**Seeded Rust** ' + liveLinks(row), ''] : []), list(ctx, row.needs), '')
  return out
}

function index(ctx, groups) {
  const { inv, rows, registered, journeys } = ctx
  const count = rows.length - 1
  const audited = rows.filter(row => row.url !== '(app)' && row.checks.length)
  const checks = [...new Set([...rows, ...journeys].flatMap(row => row.checks))]
  const cases = rows.flatMap(r => r.qa).length
  const links = rows.flatMap(r => r.needs).length
  const ready = r => !complete(r) && !r.waiting.length && !r.blocker
  const available = [
    ...rows.filter(ready).map(r => link(r) + ' ' + label(r)),
    ...journeys.filter(ready).map(r => '[' + r.id + '](journeys.md#' + r.id.toLowerCase() + ') ' + r.title),
  ]
  const out = ['# Staff migration tracker', '',
    '[Seeded Rust validation](live.md) · [Review procedure](guide.md) · [Verification notes](verification.md) · [Route plan](plan.txt) · [Cross-route journeys](journeys.md) · [Flutter structure](../spec.md) · [Source review](../../../docs/reference/staff-pre-port.md)', '',
    '**' + rows.filter(r => r.url !== '(app)' && complete(r)).length + ' / ' + count + ' routes verified** · Shell ' + status(ctx.byId.get('S001')).toLowerCase() +
      ' · ' + journeys.filter(complete).length + ' / ' + journeys.length + ' journeys verified', '',
    '**[Seeded Rust checks](live.md)** · ' + checks.filter(c => c.result).length + ' / ' + checks.length +
      ' passed across ' + audited.length + ' reopened routes and the shared shell. Each route links to its live checks and original review.', '',
    inv.pages.size + ' Svelte page directories produce ' + count + ' addresses. ' + (count - inv.pages.size) +
      ' optional endings have separate milestones for the base URL and the URL with a parameter. S001 covers shared behavior across authenticated routes. The plan includes ' +
      links + ' direct dependencies, ' + cases + ' QA checks (' + registered + ' registered and ' + (cases - registered) + ' auth or onboarding) and ' + ROUTE_MODAL_CATALOG.length + ' modal families.', '',
    rows.every(complete) && journeys.every(complete)
      ? 'All five steps are recorded for each route and the shell. Every assigned [seeded workflow](live.md) passed. See the [verification notes](verification.md) for test boundaries.'
      : '**Available now** ' + (available.join(' · ') || 'None'), '',
    '## Work by area', '', 'Each area links to every route assigned to it. Only the explicit prerequisites in the order below block implementation.', '',
    '| Area | Verified | Milestones |', '|---|---:|---|']
  for (const g of groups) {
    const members = rows.filter(r => r.group === g)
    out.push('| [' + g + '](' + file(g) + ') | ' + members.filter(complete).length + ' / ' + members.length + ' | ' + members.map(r => link(r)).join(' ') + ' |')
  }
  out.push('', '## Implementation order', '',
    'Select an ID for its scope, prerequisite URLs, routes it unlocks, Svelte files, navigation grants, modal actions and QA scenarios. A dash in Requires means no prerequisites.', '',
    '| Order | ID | Route | Work | Requires | State | Assess | Fix plan | Placement | Build | Compare |',
    '|---:|---|---|---|---|---|:---:|:---:|:---:|:---:|:---:|')
  for (const r of rows) out.push('| ' + [r.order, link(r), label(r), r.title + (pilot.has(r.id) && r.progress < 5 ? ' · pilot' : ''),
    r.needs.map(d => link(ctx.byId.get(d))).join(' ') || '—', status(r),
    ...stageNames.map((_, i) => i < r.progress ? '✓' : '○')].join(' | ') + ' |')
  return out
}

function main([command = '--check', id]) {
  const ctx = graph()
  const { rows, byId, journeys } = ctx
  const item = byId.get(id) ?? journeys.find(j => j.id === id)
  if (['--start', '--template', '--route'].includes(command)) {
    assert(item, 'Unknown route or journey ' + id)
    const record = JSON.stringify(template(item), null, 2) + '\n'
    if (command === '--template') return process.stdout.write(record)
    if (command === '--route') {
      const show = ids => ids.map(key => key + ' ' + byId.get(key).url).join('\n') || 'None'
      console.log(item.id, item.url ?? item.title, '\n' + item.scope, '\n\nRequires\n' + show(item.needs))
      if (item.url) console.log('\nAll prerequisites in order\n' + show(item.all), '\n\nUnlocks\n' + show(item.unlocks))
      return
    }
    mkdirSync(join(base, 'evidence'), { recursive: true })
    writeFileSync(join(base, proof(id)), record, { flag: 'wx' })
  } else assert(['--write', '--check'].includes(command), 'Expected --check, --write, --start ID, --route ID or --template ID')
  loadProgress(ctx)
  const checks = JSON.parse(read(join(base, 'live.json')))
  applyLiveChecks(ctx, checks)
  validateRouteChecks(ctx, JSON.parse(read(resolve(base, '../tool/live/routes.json'))))
  const groups = [...new Set(rows.map(r => r.group))]
  unique(groups.map(file), 'area file')
  const docs = new Map([['live.md', liveReport(ctx, checks)], ['README.md', index(ctx, groups)], ['journeys.md', journeyPage(ctx)]])
  for (const group of groups) docs.set(file(group), details(ctx, group))
  const stale = []
  for (const [name, body] of docs) {
    const path = join(base, name)
    const output = body.join('\n').trimEnd() + '\n'
    if (existsSync(path) && read(path) === output) continue
    if (command === '--check') stale.push(name)
    else writeFileSync(path, output)
  }
  assert(!stale.length, 'Run --write and review changed tracker pages: ' + stale.join(', '))
  console.log(rows.length - 1, 'routes + shared shell,', rows.flatMap(r => r.needs).length, 'dependencies,',
    rows.flatMap(r => r.qa).length, 'scenarios,', journeys.length, 'journeys')
}

if (import.meta.main) main(process.argv.slice(2))
