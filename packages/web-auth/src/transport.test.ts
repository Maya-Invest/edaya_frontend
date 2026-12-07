import { expect, test } from 'bun:test'
import { createAccountClient } from './account-client'
import { createAccountTransport } from './transport'

test('rejects a successful HTML gateway response instead of treating it as a session', async () => {
  const transport = createAccountTransport('', async () => new Response('<html>login</html>'))
  await expect(transport.request('GET', '/auth/edaya/session')).rejects.toMatchObject({ status: 502, body: { code: 'unexpected_response' } })
})

test('normalizes an empty authentication error without throwing from the result wrapper', async () => {
  const transport = createAccountTransport('', async () => Response.json(null, { status: 401 }))
  const { authClient } = createAccountClient(transport, () => {})
  expect(await authClient.getSession()).toEqual({ data: null, error: { status: 401, message: 'Authentication failed' } })
})

test('rejects non-account requests before attaching cookies', async () => {
  const transport = createAccountTransport('', async () => {
    throw new Error('Must not send')
  })
  await expect(transport.request('GET', '/core/platform/me')).rejects.toThrow('Account endpoint required')
})

test('allows only the two cookie-authenticated invitation claim actions outside Account routes', async () => {
  const sent: string[] = []
  const transport = createAccountTransport('https://api.example.test', async (url, init) => {
    expect(init?.credentials).toBe('include')
    expect(new Headers(init?.headers).has('authorization')).toBe(false)
    sent.push(url)
    return Response.json({ accepted: true })
  })
  for (const action of ['verify', 'complete'])
    await transport.request('POST', `/public/invitation-claims/${action}`, { body: {} })
  await expect(transport.request('GET', '/public/invitation-claims/verify')).rejects.toThrow('Account endpoint required')
  await expect(transport.request('POST', '/public/invitation-claims/other')).rejects.toThrow('Account endpoint required')
  await expect(transport.request('POST', '/core/onboarding/register-school')).rejects.toThrow('Account endpoint required')
  expect(sent).toHaveLength(2)
})
