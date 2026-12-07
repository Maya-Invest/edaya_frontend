import type { PlatformMe } from './platform-session';
import { describe, expect, it } from 'bun:test';
import { get } from 'svelte/store';
import { createPlatformSession, safeReturnPath } from './platform-session';

const me: PlatformMe = {
	kind: 'platform',
	actorId: 'operator',
	subjectId: 'subject',
	email: 'operator@example.test',
	assuranceLevel: 'verified',
	permissions: ['PLATFORM_USER_READ'],
};
function deferred<T>() {
	let resolve!: (value: T) => void;
	const promise = new Promise<T>(r => (resolve = r));
	return { promise, resolve };
}
function deps() {
	return {
		session: async () => ({}),
		me: async () => me,
		clear: () => {},
		signOut: async () => ({}),
	};
}
describe('platform admission', () => {
	it('admits an active platform identity without requesting school profiles', async () => {
		const session = createPlatformSession(deps());
		await session.restore();
		expect(get(session)).toEqual({ status: 'ready', me });
	});
	it.each([401, 403, 503])(
		'distinguishes denied platform admission from unavailable services (%s)',
		async (status) => {
			const session = createPlatformSession({
				...deps(),
				me: async () => {
					throw Object.assign(new Error('Rejected'), { status });
				},
			});
			await session.restore();
			expect(get(session).status).toBe(
				status === 401 || status === 403 ? 'restricted' : 'error',
			);
			expect(get(session).me).toBeNull();
		},
	);
	it('discards a late platform response after sign-out', async () => {
		const response = deferred<PlatformMe>();
		const session = createPlatformSession({
			...deps(),
			me: () => response.promise,
		});
		const pending = session.restore();
		await Promise.resolve();
		await session.signOut();
		response.resolve(me);
		await pending;
		expect(get(session).status).toBe('anonymous');
	});
	it('revokes displayed authority after session expiry', async () => {
		let expired = false;
		const session = createPlatformSession({ ...deps(), session: async () => {
			if (expired)
				throw Object.assign(new Error('Expired'), { status: 401 });
		} });
		await session.restore();
		expired = true;
		session.invalidate(401);
		expect(get(session)).toEqual({ status: 'loading', me: null });
		await session.restore();
		expect(get(session)).toEqual({ status: 'anonymous', me: null });
	});
	it.each([
		'https://evil.test',
		'//evil.test',
		'/\\evil.test',
		'/login',
		'/login?returnTo=/users',
		'/%2e%2e//evil.test',
	])('prevents external or cyclic return navigation: %s', (input) => {
		const result = new URL(safeReturnPath(input), 'https://admin.invalid');
		expect(result.origin).toBe('https://admin.invalid');
		expect(result.pathname).not.toBe('/login');
	});
	it('preserves safe deep links', () =>
		expect(safeReturnPath('/users?q=example&operator=abc')).toBe(
			'/users?q=example&operator=abc',
		));
});
