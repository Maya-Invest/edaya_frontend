import type { Transport } from '@maya-invest/edaya-api-client'
import { ApiError } from '@maya-invest/edaya-api-client'

/** Cookie-based account transport, independent of school/platform admission. */
export function createAccountTransport(baseUrl: string, send: (url: string, init?: RequestInit) => Promise<Response> = fetch): Transport {
  return {
    async request<T>(method: string, path: string, options?: { body?: unknown }): Promise<T> {
      const invitationClaim = method === 'POST' && ['/public/invitation-claims/verify', '/public/invitation-claims/complete'].includes(path)
      if (!path.startsWith('/auth/edaya/') && !invitationClaim)
        throw new Error('Account endpoint required')
      const response = await send(`${baseUrl.replace(/\/$/, '')}${path}`, {
        method,
        credentials: 'include',
        headers: { 'Content-Type': 'application/json' },
        ...(options?.body !== undefined ? { body: JSON.stringify(options.body) } : {}),
      })
      const body = await response.json().catch(() => {
        throw new ApiError(response.ok ? 502 : response.status, { code: 'unexpected_response' })
      })
      if (!response.ok)
        throw new ApiError(response.status, body)
      return body as T
    },
  }
}
