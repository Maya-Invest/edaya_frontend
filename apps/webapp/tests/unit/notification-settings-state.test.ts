import { readFile } from 'node:fs/promises';
import { plugin } from 'bun';
import { beforeEach, describe, expect, mock, test } from 'bun:test';
import { compileModule } from 'svelte/compiler';
import { createRecordingSchoolClient } from '$tests/support/recording-school-client';

plugin({ name: 'notification-settings-runes', setup(builder) {
	builder.onLoad({ filter: /configuration\/notifications\/notifications-page\.svelte\.ts$/ }, async ({ path }) => ({ contents: compileModule(new Bun.Transpiler({ loader: 'ts' }).transformSync(await readFile(path, 'utf8')), { filename: path, generate: 'client' }).js.code, loader: 'js' }));
} });

const session = { schoolId: 'school' as string | null, userId: 'staff' };
let recording: ReturnType<typeof createRecordingSchoolClient>;
mock.module('$lib/auth/session.svelte', () => ({ authSession: session }));
mock.module('$lib/permissions', () => ({ hasAnyPermission: () => true }));
mock.module('$lib/api/school-client', () => ({ getBrowserSchoolClient: () => recording.client }));
mock.module('$lib/academic/context.svelte', () => ({ academicContext: { schools: [] } }));
mock.module('$lib/api/mutations/route-mutation', () => ({
	async runRouteMutation(options: { request: () => Promise<unknown>, apply?: () => void, rollback?: () => void, onSuccess?: (result: unknown) => void }) {
		options.apply?.();
		try {
			const result = await options.request();
			options.onSuccess?.(result);
			return result;
		}
		catch {
			options.rollback?.();
			return null;
		}
	},
}));

const { NotificationsPageState } = await import('../../src/routes/(app)/configuration/notifications/notifications-page.svelte');

const switches = { enable_email: true, enable_push: true, enable_sms: false };
const settings = { schoolId: 'school', defaultLocale: 'fr', invitationSmsEnabled: false, updatedAt: '2026-11-01T00:00:00.000Z', incidentRecorded: switches, accountInvitation: {} };

function loaded() {
	const state = new NotificationsPageState();
	state.applySlice({ schoolId: 'school', settings: structuredClone(settings) as never, availability: null });
	return state;
}

beforeEach(() => {
	session.schoolId = 'school';
});

describe('notification settings page state', () => {
	test('a save sends only settings, with the opening timestamp, and applies the result', async () => {
		recording = createRecordingSchoolClient([{ ...settings, incidentRecorded: { ...switches, enable_sms: true }, createdAt: 'x', updatedAt: '2026-11-02T00:00:00.000Z' }]);
		const state = loaded();

		const saved = await state.updateSettings({ events: { 'incident.recorded': { phone: true } }, expectedUpdatedAt: settings.updatedAt });

		expect(recording.requests).toHaveLength(1);
		expect(recording.requests[0]).toMatchObject({ method: 'POST', path: '/core/commands/update-school-notification-configuration' });
		expect(recording.requests[0]?.body).toEqual({ schoolId: 'school', events: { 'incident.recorded': { phone: true } }, expectedUpdatedAt: settings.updatedAt });
		expect(saved?.updatedAt).toBe('2026-11-02T00:00:00.000Z');
		expect(state.settings?.incidentRecorded.enable_sms).toBe(true);
		expect('createdAt' in (state.settings ?? {})).toBe(false);
	});

	test('a rejected or stale save keeps the previous settings', async () => {
		recording = createRecordingSchoolClient([]);
		const state = loaded();

		expect(await state.updateSettings({ defaultLocale: 'en', expectedUpdatedAt: 'stale' })).toBeNull();
		expect(state.settings?.defaultLocale).toBe('fr');
	});

	test('nothing is sent for another school', async () => {
		recording = createRecordingSchoolClient([]);
		const state = loaded();
		session.schoolId = 'other';

		await expect(state.readPreview({ event: 'incident.recorded', channel: 'email', locale: 'en' })).rejects.toThrow();
		expect(recording.requests).toHaveLength(0);
	});
});
