import type { AuthFailure, NotificationLanguage } from '$lib/auth/client';
import { readFile } from 'node:fs/promises';
import { plugin } from 'bun';
import { beforeEach, describe, expect, mock, test } from 'bun:test';
import { compileModule } from 'svelte/compiler';

plugin({ name: 'notification-language-runes', setup(builder) {
	builder.onLoad({ filter: /account-notifications\/notification-language\.svelte\.ts$/ }, async ({ path }) => ({ contents: compileModule(new Bun.Transpiler({ loader: 'ts' }).transformSync(await readFile(path, 'utf8')), { filename: path, generate: 'client' }).js.code, loader: 'js' }));
} });

const session = { authUserId: 'login' as string | null };
let stored: NotificationLanguage = null;
let readError: AuthFailure | null = null;
const selected: NotificationLanguage[] = [];
mock.module('$lib/auth/session.svelte', () => ({ authSession: session }));
mock.module('$lib/auth/client', () => ({ authClient: {
	notificationLanguage: async () => (readError ? { data: null, error: readError } : { data: { locale: stored }, error: null }),
	selectNotificationLanguage: async (locale: NotificationLanguage) => {
		selected.push(locale);
		stored = locale;
		return { data: { locale }, error: null };
	},
} }));

const { NotificationLanguageState } = await import('../../src/lib/smart-components/account-notifications/notification-language.svelte');

beforeEach(() => {
	session.authUserId = 'login';
	stored = null;
	readError = null;
	selected.length = 0;
});

describe('account notification language', () => {
	test('loads the school default, saves a choice and goes back to the default', async () => {
		const state = new NotificationLanguageState();
		expect(await state.load()).toBe(true);
		expect(state.saved).toBeNull();
		expect(state.dirty).toBe(false);

		state.draft = 'en';
		expect(state.dirty).toBe(true);
		expect(await state.save()).toBe(true);
		expect(state.saved).toBe('en');

		state.draft = null;
		expect(await state.save()).toBe(true);
		expect(selected).toEqual(['en', null]);
		expect(await state.save()).toBe(false);
	});

	test('a required sign-in is distinct from a failed read', async () => {
		const state = new NotificationLanguageState();
		readError = { code: 'reauthentication_required', status: 401, message: 'Verify' };
		expect(await state.load('failed')).toBe(false);
		expect(state.needsAuthentication).toBe(true);

		readError = { code: 'network_error', message: '' };
		await state.load('failed');
		expect(state.needsAuthentication).toBe(false);
		expect(state.error).toBe('failed');
	});

	test('a result for another signed-in account is discarded', async () => {
		const state = new NotificationLanguageState();
		stored = 'fr';
		const pending = state.load();
		session.authUserId = 'someone-else';
		expect(await pending).toBe(false);
		expect(state.loaded).toBe(false);
	});
});
