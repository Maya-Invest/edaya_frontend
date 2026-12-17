import { expect, test } from 'bun:test'
import { applyLiveChecks, validateRouteChecks, graph, inventory, readPlan, sortGraph, template, validateProof } from './tracker.mjs'

test('route groups, dual entries, optional IDs and independent list pages', () => {
  const { pages, result } = inventory([
    '+layout.svelte', '+page.svelte', '(app)/+layout.svelte',
    '(app)/catalog/[[id]]/+page.svelte', '(app)/catalog/[[id]]/+page.ts',
    '(app)/other/+page.svelte', '(app)/other/[[id]]/+page.ts',
    '(app)/other/[[id]]/(tabs)/work/+page.svelte',
  ])
  expect(pages.size).toBe(5)
  expect([...result.keys()].sort()).toEqual(['/', '/catalog', '/catalog/[id]', '/other', '/other/[id]', '/other/[id]/work'])
  expect(result.get('/catalog').entries.length).toBe(2)
  expect(result.get('/other').entries).toEqual(['(app)/other/+page.svelte'])
  expect(result.get('/other/[id]/work').layouts.length).toBe(2)
})

test('reject omitted routes, obsolete URLs and unclassified entry types', () => {
  const inv = inventory(['(app)/+layout.svelte', '(app)/new/+page.svelte'])
  const shell = ['# Shell', 'S001 | (app) | - | Shell | Check access']
  expect(() => readPlan(inv, shell)).toThrow('Missing milestones for /new')
  expect(() => readPlan(inv, [...shell, 'R001 | /old | S001 | Old | Check'])).toThrow('Unknown or duplicate URL')
  expect(() => inventory(['new/+page.server.ts'])).toThrow('Classify new Svelte entry')
})

test('reject duplicate IDs, duplicate URLs, broken edges and cycles', () => {
  const row = (id, ...needs) => ({ id, url: '/' + id, needs })
  expect(() => sortGraph([row('A'), row('A')])).toThrow('Duplicate milestone ID')
  expect(() => sortGraph([row('A'), { ...row('B'), url: '/A' }])).toThrow('Duplicate milestone address')
  expect(() => sortGraph([row('A', 'B')])).toThrow('unknown B')
  expect(() => sortGraph([row('A', 'B', 'B'), row('B')])).toThrow('Duplicate dependency')
  expect(() => sortGraph([row('A', 'B'), row('B', 'A')])).toThrow('cycle')
  expect(() => sortGraph([row('A', 'A')])).toThrow('cycle')
  expect(sortGraph([row('A', 'B'), row('C'), row('B')]).map(r => r.id)).toEqual(['C', 'B', 'A'])
})

const ctx = graph()
test('each real edge is ordered, bidirectional and covered by the dependency closure', () => {
  for (const row of ctx.rows) {
    for (const id of row.needs) {
      const parent = ctx.byId.get(id)
      expect(parent.order).toBeLessThan(row.order)
      expect(parent.unlocks).toContain(row.id)
      expect(row.all).toContain(id)
      for (const ancestor of parent.all) expect(row.all).toContain(ancestor)
    }
  }
  expect(ctx.byId.get('R015').all).toContain('R031')
  expect(ctx.byId.get('R015').all).toContain('R005')
  expect(ctx.byId.get('R015').all).not.toContain('R075')
})

test('scenario ownership follows concrete address, attention to aliases and shared auth cases', () => {
  const has = (id, scenario) => ctx.byId.get(id).qa.some(q => q.id === scenario)
  expect(has('R001D', 'web.scenario.0017')).toBe(true)
  expect(has('R001', 'web.scenario.0017')).toBe(false)
  expect(has('S001', 'web.scenario.0195')).toBe(true)
  expect(has('R069', 'web.scenario.0191')).toBe(true)
  expect(ctx.byId.get('R127').qa.filter(q => q.id.startsWith('auth.')).length).toBe(2)
  expect(ctx.byId.get('R069').modals.flatMap(m => m.actions)).toContain('generate-timetable')
  expect(ctx.byId.get('R085').journeys).toContain('J10')
})

test('require each prior stage, verified dependencies, QA results and modal checks', () => {
  const row = ctx.byId.get('R110')
  const parents = new Map(row.needs.map(id => [id, { progress: 3 }]))
  const record = template(row)
  const check = () => validateProof(row, record, parents)
  check()
  record.confirmedThrough = 1
  expect(check).toThrow('assess.svelteBaseline')
  for (const key of ['assess', 'fixes', 'placement', 'build', 'compare']) {
    for (const name of Object.keys(record[key])) record[key][name] = 'Test reference'
  }
  record.confirmedThrough = 3
  check()
  record.confirmedThrough = 4
  expect(check).toThrow('still needs')
  for (const parent of parents.values()) parent.progress = 5
  check()
  record.confirmedThrough = 5
  expect(check).toThrow('scenarios.')
  for (const name of Object.keys(record.scenarios)) record.scenarios[name] = 'Test result'
  expect(check).toThrow('modalActions.')
  for (const name of Object.keys(record.modalActions)) record.modalActions[name] = 'Test result'
  check()
  record.blocker = 'Missing Rust operation'
  expect(check).toThrow('Unresolved blocker')
  record.contract = 'earlier version'
  expect(check).toThrow('Reconcile')
})

test('a journey requires the whole path and independent evidence', () => {
  const journey = ctx.journeys[0]
  const record = template(journey)
  const parents = new Map(journey.needs.map(id => [id, { progress: 4 }]))
  record.confirmed = true
  const check = () => validateProof(journey, record, parents)
  expect(check).toThrow('still needs')
  for (const parent of parents.values()) parent.progress = 5
  expect(check).toThrow('Missing evidence')
  record.result = 'Paired journey, recorded outcome'
  check()
})

function validation() {
  const route = { id: 'R1', url: '/fee', progress: 5, seededChecks: ['save', 'retry'] }
  const journey = { id: 'J1', needs: ['R1'], progress: 5, seededChecks: [] }
  const result = { worker: '14980', action: 'Saved', readback: 'One record', evidence: 'tool/live/recovery.mjs' }
  const checks = ['save', 'retry'].map(key => ({ key, ids: 'R1', task: key, result: { ...result } }))
  const apply = () => applyLiveChecks({ rows: [route], journeys: [journey] }, checks)
  return { route, journey, checks, apply }
}

test('one unfinished live action reopens the route and its journey without losing the original review', () => {
  const { route, journey, checks, apply } = validation()
  const proof = checks[1].result
  delete checks[1].result
  apply()
  expect(route.progress).toBe(5)
  expect(route.reopened).toBe(true)
  expect(journey.reopened).toBe(true)
  expect(journey.waiting).toEqual(['R1'])
  checks[1].result = proof
  apply()
  expect(route.reopened).toBe(false)
  expect(journey.reopened).toBe(false)
  expect(journey.waiting).toEqual([])
})

test('live validation requires both sides of the mapping and unique, known targets', () => {
  const { checks, apply } = validation()
  checks[1].ids = 'R2'
  expect(apply).toThrow('Unknown live target')
  checks[1].ids = 'R1 R1'
  expect(apply).toThrow('Duplicate live target')
  checks[1].key = 'save'
  expect(apply).toThrow('Duplicate live check')
  checks.pop()
  expect(apply).toThrow('Reconcile seededChecks')
})

test('reject incomplete live records, preview workers and missing or unsafe script references', () => {
  const { checks, apply } = validation()
  const result = checks[0].result
  for (const field of Object.keys(result)) {
    checks[0].result = { ...result, [field]: 'pending' }
    expect(apply).toThrow('Missing evidence')
  }
  checks[0].result = { ...result, worker: '14981' }
  expect(apply).toThrow('disposable worker')
  for (const evidence of ['tool/live/../tracker.mjs', 'tool/live/unknown.mjs', 'tool/live/']) {
    checks[0].result = { ...result, evidence }
    expect(apply).toThrow('Missing validation script')
  }
})

test('a complete migration record alone cannot close a route', () => {
  const { apply, route, checks } = validation()
  route.seededChecks = []
  checks.length = 0
  expect(apply).toThrow('Missing seeded validation')
})

test('the browser manifest must exercise the assigned route and name an expected result', () => {
  const row = { id: 'R1', url: '/school/[id]', checks: [
    { result: { evidence: 'tool/live/routes.mjs' } },
  ] }
  const catalog = { rows: [row], byId: new Map([['R1', row]]) }
  const check = data => validateRouteChecks(catalog, data)
  expect(() => check({})).toThrow('Missing route case')
  expect(() => check({ R2: [] })).toThrow('Unknown route case')
  expect(() => check({ R1: ['/other/23', '/school/23', 'Name'] })).toThrow('Wrong route case')
  expect(() => check({ R1: ['/school/23', '//host', 'Name'] })).toThrow('local path')
  expect(() => check({ R1: ['/school/23', '/school/23', ''] })).toThrow('Missing evidence')
  check({ R1: ['/school/23?tab=1', '/school/23', 'Name'] })
})
