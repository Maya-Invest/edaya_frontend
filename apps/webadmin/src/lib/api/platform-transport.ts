import type { Transport } from '@maya-invest/edaya-api-client';
import { ApiError } from '@maya-invest/edaya-api-client';

/** No school/profile headers or cookies may be supplied to platform requests. */
export function createPlatformTransport(
	send: (url: string, init?: RequestInit) => Promise<Response>,
	onDenied: (status: number) => void = () => {},
): Transport {
	return {
		async request<T>(
			method: string,
			path: string,
			options?: { body?: unknown; signal?: AbortSignal },
		): Promise<T> {
			if (
				!(method === 'GET' && path === '/core/authorization/permission-catalog')
				&& !/^\/core\/(?:platform(?:\/|$)|platform-users(?:\/|$)|s2s-clients(?:\/|$))/.test(
					path,
				)
			) {
				throw new Error('Platform endpoint required');
			}
			const response = await send(path, {
				method,
				signal: options?.signal,
				headers: {
					'Content-Type': 'application/json',
					'X-Actor-Kind': 'platform',
				},
				...(options?.body !== undefined
					? { body: JSON.stringify(options.body) }
					: {}),
			});
			const body = await response
				.json()
				.catch(() => ({ code: 'unexpected_response' }));
			if (!response.ok) {
				// Admission owns /me failures, including inactive operators returned as 401.
				if (path !== '/core/platform/me' && (response.status === 401 || response.status === 403))
					onDenied(response.status);
				throw new ApiError(response.status, body);
			}
			return body as T;
		},
	};
}
