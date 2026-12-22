import assert from 'node:assert/strict'
import { randomUUID } from 'node:crypto'
import { run } from './workspace.mjs'
import { openStaff } from './staff.mjs'
import { schoolBearerFromPage } from '../../../../../edaya_frontend_legacy/apps/webapp/tests/integration/support/playwright-identity.ts'

async function support({ api, origin, request, page, goto, click, button, label, received }) {
  const path = 'school-administration/support/'
  const task = await request(path + 'create', {
    requestId: randomUUID(),
    subject: 'QA summary',
    description: 'Inspect a school summary on the disposable demo.',
  })
  // The fixture administrator and school owner use separate browser contexts.
  const operator = await openStaff(14980, { email: 'fixture-admin@edaya.test' })
  let grant
  try {
    const token = await schoolBearerFromPage(operator.page, origin, api, api)
    assert.ok(token)
    const headers = { origin, authorization: 'Bearer ' + token, 'X-Actor-Kind': 'platform' }
    const op = async (key, data) => {
      const response = await operator.page.request.fetch(api + '/core/platform/' + key, {
        method: data ? 'POST' : 'GET',
        headers,
        data,
        maxRedirects: 0,
      })
      if (!response.ok())
        throw Error(
          'platform ' +
            key +
            ' HTTP ' +
            response.status() +
            ' ' +
            (await response.json().catch(() => ({}))).code,
        )
      return response.json()
    }
    await op('me')
    grant = await op('support/request-access', {
      caseId: task.id,
      requestId: randomUUID(),
      minutes: 5,
      actions: ['school.summary'],
    })
  } finally {
    await operator.close()
  }
  const check = async (status) => {
    const row = (await request(path + 'grants', {})).items.find((r) => r.id === grant.id)
    assert.equal(row.status, status)
    assert.equal(row.caseId, task.id)
    assert.deepEqual(row.actions, ['school.summary'])
  }
  await check('requested')
  await goto('/support')
  await click('Review and approve')
  await received(path + 'decide-access', () => click('Approve'))
  await check('approved')
  await goto('/school/administration?tab=support')
  await page.waitForURL((url) => url.pathname === '/support' && url.searchParams.has('schoolId'))
  await label(/Approved/).waitFor()
  await click('Revoke')
  await label(/Revoke access now/).waitFor()
  await received(path + 'decide-access', () =>
    page.getByRole('button', { name: 'Revoke', exact: true }).last().click(),
  )
  await check('revoked')
  await goto('/support')
  await label(/Revoked/).waitFor()
  assert.equal(await button('Review and approve').count(), 0)
}
await run({ support })
