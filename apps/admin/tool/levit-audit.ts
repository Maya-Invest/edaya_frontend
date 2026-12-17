// Local-only. Chromium receives synthetic API responses and an isolated relay.
import { inventory, trackTask } from './levit-inventory'
import { mkdirSync } from 'node:fs'
import assert from 'node:assert/strict'
import { spawn } from 'node:child_process'
import { createInterface } from 'node:readline'
import { resolve } from 'node:path'
import { chromium } from 'playwright'

const root = resolve(import.meta.dir, '../../..')
assert(process.argv[2] && process.argv[3], 'Run sh tool/levit-check.sh')
const build = resolve(process.argv[2])
const origin = 'http://127.0.0.1:14176'
const { EDAYA_LEVIT_TOKEN } = await Bun.file(process.argv[3]).json()
assert.match(EDAYA_LEVIT_TOKEN, /^[0-9a-f]{64}$/)
const relay = spawn(
  'dart',
  [
    'run',
    'levit_mcp:levit_mcp',
    '--port',
    '19211',
    '--allow-web-origin',
    origin,
    '--history-capacity',
    '50000',
  ],
  {
    cwd: root,
    env: { ...process.env, LEVIT_MCP_TOKEN: EDAYA_LEVIT_TOKEN },
    stdio: ['pipe', 'pipe', 'inherit'],
  },
)
const lines = createInterface({ input: relay.stdout })[Symbol.asyncIterator]()
let seq = 0
async function rpc(method: string, params: any) {
  const id = ++seq
  relay.stdin.write(
    JSON.stringify({ jsonrpc: '2.0', id, method, params }) + '\n',
  )
  for (;;) {
    const line = await lines.next()
    if (line.done) throw Error('Relay disconnected')
    if (!line.value.startsWith('{')) continue
    const msg = JSON.parse(line.value)
    if (msg.id !== id) continue
    if (msg.error || msg.result.isError)
      throw Error('MCP request failed: ' + (params.name ?? method))
    return msg.result
  }
}
async function tool(name: string, args: any = {}) {
  const result = await rpc('tools/call', { name, arguments: args })
  return JSON.parse(result.content[0].text)
}
const evidence = resolve(root, '.ci-evidence/admin/levit')
mkdirSync(evidence, { recursive: true })
const report = { ok: false, cycles: 0, checkpoints: 0 }
await Bun.write(resolve(evidence, 'results.json'), JSON.stringify(report))
let browser
try {
  await rpc('initialize', {
    protocolVersion: '2025-03-26',
    capabilities: {},
    clientInfo: { name: 'edaya-audit', version: '1' },
  })
  relay.stdin.write('{"jsonrpc":"2.0","method":"notifications/initialized"}\n')
  browser = await chromium.launch()
  const page = await browser.newPage({ serviceWorkers: 'block' })
  page.setDefaultTimeout(45000)
  let errors = 0,
    signedIn = true
  page.on('pageerror', () => errors++)
  const user = { id: 'u', email: 'audit@edaya.test' }
  await page.addInitScript(() =>
    localStorage.setItem('edaya-admin-locale', 'en'),
  )
  // Hold exactly one real client request until navigation has invalidated its owner.
  let hold:
    { path: string; resume: Promise<void>; started: () => void } | undefined
  function defer(path: string) {
    const started = Promise.withResolvers<void>()
    const resume = Promise.withResolvers<void>()
    hold = { path, started: started.resolve, resume: resume.promise }
    return {
      started: Promise.race([
        started.promise,
        page.waitForTimeout(15000).then(() => {
          throw Error('Expected request ' + path)
        }),
      ]),
      release: resume.resolve,
    }
  }
  await page.route('**/*', async (route) => {
    const url = new URL(route.request().url())
    if (url.origin === origin) {
      const path = resolve(build, '.' + url.pathname)
      if (!path.startsWith(build + '/')) return route.abort()
      return route.fulfill({
        path: route.request().isNavigationRequest()
          ? resolve(build, 'index.html')
          : path,
      })
    }
    if (url.origin !== 'http://127.0.0.1:14987') return route.abort()
    const headers = {
      'Access-Control-Allow-Origin': origin,
      'Access-Control-Allow-Credentials': 'true',
      'Access-Control-Allow-Headers':
        'content-type, accept, authorization, x-actor-kind',
      'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
    }
    if (route.request().method() === 'OPTIONS')
      return route.fulfill({ status: 204, headers })
    if (hold && url.pathname.endsWith(hold.path)) {
      const request = hold
      hold = undefined
      request.started()
      await request.resume
    }
    if (url.pathname.endsWith('/sign-out')) signedIn = false
    if (url.pathname.endsWith('/totp/verify')) signedIn = true
    if (!signedIn && url.pathname.endsWith('/session'))
      return route.fulfill({ headers, status: 401, json: {} })
    const responses: Record<string, unknown> = {
      '/auth/edaya/methods': { methods: [{ kind: 'email', available: true }] },
      '/auth/edaya/terms': { enforced: false, document: null },
      '/auth/edaya/otp/start': { challenge: 'private-otp-marker' },
      '/auth/edaya/otp/verify': {
        state: 'totp_required',
        challenge: 'private-totp-marker',
      },
      '/auth/edaya/totp/verify': { user },
      '/auth/edaya/security': { totpEnabled: true, totpRequired: true },
      '/auth/edaya/session': {
        session: { id: 's', userId: 'u' },
        user: { id: 'u', email: 'audit@edaya.test' },
      },
      '/auth/edaya/access-token': {
        accessToken: 'synthetic.audit.token',
        tokenType: 'Bearer',
        expiresAt: new Date(Date.now() + 300000).toISOString(),
      },
      '/core/platform/me': {
        kind: 'platform',
        actorId: 'audit',
        email: 'audit@edaya.test',
        permissions: [
          'PLATFORM_USER_READ',
          'PLATFORM_USER_MANAGE',
          'PLATFORM_SCHOOL_READ',
          'S2S_CLIENT_READ',
          'PLATFORM_SETTINGS_READ',
          'PLATFORM_SETTINGS_MANAGE',
          'PLATFORM_SUPPORT_READ',
          'PLATFORM_OPERATIONS_READ',
          'PLATFORM_NOTIFICATION_LOG_READ',
          'PLATFORM_AUDIT_READ',
        ],
      },
      '/core/platform/notification-deliveries/list': {
        items: [
          { id: 'delivery', title: 'Example', status: 'failed', channels: [] },
        ],
      },
      '/core/platform/metrics/deliveries': {
        daily: [],
        from: '2026-11-01',
        to: '2026-11-08',
      },
      '/core/platform-users': [
        { id: 'a', email: 'audit@edaya.test', isActive: true, permissions: [] },
      ],
    }
    return route.fulfill({
      headers,
      json: responses[url.pathname] ?? { items: [] },
    })
  })
  await page.goto(origin + '/users')
  await page.getByText('Add operator', { exact: true }).first().waitFor()
  const sessions = async () =>
    (await tool('list_sessions')).sessions.filter(
      (s: any) => s.appId === 'edaya-admin-web' && s.connected,
    )
  const [session] = await sessions()
  assert(session, 'Inspection relay is not connected')
  const sessionId = session.sessionId
  const inspect = (name: string, args = {}) =>
    tool(name, { sessionId, ...args })
  let sinceSeq = 0,
    transitions = 0
  const pending = new Set<string>()
  async function settled() {
    for (let attempt = 0; attempt < 20; attempt++) {
      await page.waitForTimeout(240)
      const [live] = await sessions()
      assert(
        live?.sessionId === sessionId &&
          !live.droppedHistoryEvents &&
          !live.droppedVariables &&
          !live.errorCount,
        'Invalid or incomplete session',
      )
      const events = await inspect('query_timeline', {
        category: 'custom',
        limit: 200,
        sinceSeq,
      })
      assert.equal(events.totalMatched, events.returned)
      for (const event of events.events) {
        sinceSeq = Math.max(sinceSeq, event.seq)
        if (event.namespace !== 'levit.tasks') continue
        transitions++
        trackTask(pending, event.attributes)
      }
      const tasks = await inspect('inspect_task_tree')
      if (pending.size || tasks.activeIsolates?.length) continue
      const tree = await inspect('inspect_scope_tree')
      const graph = await inspect('inspect_reactive_graph', { limit: 500 })
      const diagnostics = await inspect('diagnose_runtime')
      const [after] = await sessions()
      if (live.eventCount !== after?.eventCount) continue
      assert.equal(errors, 0, 'Unhandled browser error')
      assert(diagnostics.healthy, 'Runtime reported anomalies')
      assert(
        !JSON.stringify(graph).match(/audit@edaya|private-.*-marker/),
        'Unredacted private value',
      )
      report.checkpoints++
      return inventory(tree, graph)
    }
    throw Error('Telemetry did not settle')
  }
  const button = (name: string) =>
    page.getByRole('button', { name, exact: true }).first()
  const click = async (name: string) => {
    await button(name)
      .or(page.getByRole('link', { name, exact: true }))
      .first()
      .click({ timeout: 30000 })
    await page.waitForTimeout(210)
  }
  const fill = async (name: string, text: string) => {
    await page.getByRole('textbox', { name, exact: true }).last().click()
    await page.waitForTimeout(180)
    await page.keyboard.press('ControlOrMeta+a')
    await page.keyboard.insertText(text)
    await page.waitForTimeout(160)
  }
  const baseline = await settled()

  assert(transitions > 0, 'Missing task telemetry')
  assert(baseline.registrations.includes('OperatorsController'))
  console.log('PASS connected, scoped operator baseline', baseline)
  const same = async () => assert.deepEqual(await settled(), baseline)
  const screens = new Map()
  let anonymous
  for (let i = 0; i < 10; i++) {
    await button('Add operator').click()
    await button('Close').waitFor()
    const editor = await settled()
    assert(editor.registrations.includes('EditorController'))
    await button('Close').click()
    await button('Close').waitFor({ state: 'hidden' })
    await same()
    await button('View').click()
    await button('Close').waitFor()
    await page.goBack()
    await button('Close').waitFor({ state: 'hidden' })
    await page.goForward()
    await button('Close').waitFor()
    await page.keyboard.press('Escape')
    await button('Close').waitFor({ state: 'hidden' })
    await same()
    for (const [name, controller] of [
      ['Overview', 'Overview'],
      ['Schools & Organizations', 'Tenants'],
      ['Settings', 'Settings'],
      ['Support', 'Support'],
      ['School Activities', 'Operations'],
      ['Admin Activity', 'Activity'],
      ['My account', 'Account'],
      ['Integrations', 'Integrations'],
    ]) {
      await click(name)
      if (i === 0) console.log('inspecting', name)
      const view = await settled()
      assert(view.registrations.includes(controller + 'Controller'), name)
      assert(!view.registrations.includes('OperatorsController'))
      if (name === 'School Activities') {
        const detail = defer('/notification-deliveries/inspect')
        await button('Inspect').click()
        await detail.started
        await page.goBack()
        await page.waitForURL(origin + '/operations')
        detail.release()
        assert.deepEqual(await settled(), view)
        assert.equal(await button('Close').count(), 0)
      }
      if (i === 0) screens.set(controller, view)
      else assert.deepEqual(view, screens.get(controller))
    }
    const lookup = defer('/schools/lookup')
    await fill('School', 'first')
    await lookup.started
    await page.keyboard.insertText(' second')
    await click('Operators')
    lookup.release()
    await button('Add operator').waitFor()
    await same()
    const search = defer('/platform-users')
    await fill('Search operators', 'audit')
    await page.keyboard.press('Enter')
    await page.waitForURL(/q=audit/)
    await search.started
    await page.goBack()
    search.release()
    await page.waitForURL(origin + '/users')
    await same()
    const refresh = defer('/platform-users')
    await button('Refresh').click()
    await refresh.started
    await button('Sign out').click()
    refresh.release()
    await page.getByRole('textbox', { name: 'Email address' }).waitFor()
    const login = await settled()
    assert(login.registrations.includes('AdminLoginController'))
    assert(!login.registrations.includes('AdminWorkspaceController'))
    anonymous ??= login
    assert.deepEqual(login, anonymous)
    await fill('Email address', 'audit@edaya.test')
    await button('Continue').click()
    await fill('Verification code', '123456')
    await button('Continue').click()
    await button('Use a recovery code').waitFor()
    await fill('Verification code', '654321')
    await button('Continue').click()
    await click('Operators')
    await button('Add operator').waitFor()
    await same()
    report.cycles++
    console.log('PASS lifecycle cycle', report.cycles)
  }
  await page.evaluate(() =>
    window.dispatchEvent(new Event('edaya-inspect-unmount')),
  )
  const closed = await settled()
  assert.equal(closed.registrations.length, 0)
  assert.equal(closed.variables.length, 0)
  assert(closed.scopes <= 1)
  Object.assign(report, {
    taskTransitions: transitions,
    remainingTasks: pending.size,
    remainingRegistrations: closed.registrations.length,
    remainingVariables: closed.variables.length,
    remainingScopesIncludingRoot: closed.scopes,
  })
  report.ok = true
  console.log('PASS teardown', report)
} finally {
  await browser?.close()
  relay.stdin.end()
  relay.kill()
  await Bun.write(
    resolve(evidence, 'results.json'),
    JSON.stringify(report, null, 2),
  )
}
