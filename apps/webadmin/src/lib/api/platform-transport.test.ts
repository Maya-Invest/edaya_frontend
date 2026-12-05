import { createAccountTransport } from '@edaya/web-auth';
import { expect, test } from 'bun:test';
import { createPlatformTransport } from './platform-transport';

test('platform transport always selects the platform actor without a school context', async () => {
	let seen: RequestInit | undefined;
	const transport = createPlatformTransport(async (_path, init) => {
		seen = init;
		return Response.json({ ok: true });
	});
	await transport.request(
		'POST',
		'/core/platform/notification-deliveries/list',
		{ body: { limit: 25 } },
	);
	expect(new Headers(seen?.headers).get('X-Actor-Kind')).toBe('platform');
	expect(new Headers(seen?.headers).get('X-School-Id')).toBeNull();
	expect(seen?.body).toBe('{"limit":25}');
});
test('platform transport rejects school and external routes', async () => {
	let calls = 0;
	const transport = createPlatformTransport(async () => {
		calls++;
		return Response.json({});
	});
	for (const path of [
		'/core/entities/schools/list',
		'/auth/edaya/session',
		'https://evil.test/core/platform/me',
	]) {
		await expect(transport.request('GET', path)).rejects.toThrow(
			'Platform endpoint required',
		);
	}
	expect(calls).toBe(0);
});
test('failed authorization notifies admission and propagates the failure', async () => {
	const denied: number[] = [];
	const transport = createPlatformTransport(
		async () => Response.json({ code: 'forbidden' }, { status: 403 }),
		code => denied.push(code),
	);
	await expect(
		transport.request('GET', '/core/platform-users'),
	).rejects.toMatchObject({ status: 403 });
	expect(denied).toEqual([403]);
});
test('account transport keeps cookie authentication separate and sanitizes gateway failures', async () => {
	let seen: RequestInit | undefined;
	const transport = createAccountTransport('https://api.example.test', (async (
		_url,
		init,
	) => {
		seen = init;
		return new Response('bad gateway', { status: 502 });
	}) as typeof fetch);
	await expect(
		transport.request('POST', '/auth/edaya/session', { body: {} }),
	).rejects.toMatchObject({
		status: 502,
		body: { code: 'unexpected_response' },
	});
	expect(seen?.credentials).toBe('include');
	await expect(transport.request('GET', '/core/platform/me')).rejects.toThrow(
		'Account endpoint required',
	);
});

test('platform transport permits only the shared read-only permission catalog', async () => {
	let calls = 0;
	const transport = createPlatformTransport(async () => {
		calls++;
		return Response.json({ items: [] });
	});
	await transport.request('GET', '/core/authorization/permission-catalog');
	await expect(transport.request('POST', '/core/authorization/permission-catalog')).rejects.toThrow();
	await expect(transport.request('GET', '/core/authorization/profiles')).rejects.toThrow();
	expect(calls).toBe(1);
});
