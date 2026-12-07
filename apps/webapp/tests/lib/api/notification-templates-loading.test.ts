import { SEED_SCHOOL_ID } from '@edaya/web-fixtures';
import { beforeEach, describe, expect, it, mock } from 'bun:test';
import { createRecordingSchoolClient, entityListRequests } from '$tests/support/recording-school-client';

let recordingClient: ReturnType<typeof createRecordingSchoolClient>['client'];

mock.module('$lib/api/school-client', () => ({
	getBrowserSchoolClient: () => recordingClient,
}));

const { fetchSchoolNotificationConfiguration, settingsFromUpdate } = await import('$lib/api/notification-templates-data');

describe('notification settings loading', () => {
	beforeEach(() => {
		recordingClient = createRecordingSchoolClient([]).client;
	});

	it('loads settings and availability from the configuration query', async () => {
		const availability = { adapters: [], whatsappVariants: [] };
		const { client, requests } = createRecordingSchoolClient([{
			settings: { schoolId: SEED_SCHOOL_ID, defaultLocale: 'fr', invitationSmsEnabled: false, updatedAt: '2026-11-01T00:00:00.000Z' },
			availability,
		}]);
		recordingClient = client;

		const configuration = await fetchSchoolNotificationConfiguration();

		expect(configuration.settings.schoolId).toBe(SEED_SCHOOL_ID);
		expect(configuration.availability).toEqual(availability);
		expect(requests).toHaveLength(1);
		expect(requests[0]).toMatchObject({ method: 'POST', path: '/core/queries/get-school-notification-configuration', body: {} });
		expect(entityListRequests(requests, 'school-notification-templates')).toHaveLength(0);
	});

	it('keeps the school and drops record-only fields from an update result', () => {
		const previous = { schoolId: SEED_SCHOOL_ID, defaultLocale: 'fr', invitationSmsEnabled: false, updatedAt: 'a' } as never;
		const updated = settingsFromUpdate({ schoolId: 'other', defaultLocale: 'en', invitationSmsEnabled: true, createdAt: 'c', updatedAt: 'b' } as never, previous);
		expect(updated).toMatchObject({ schoolId: SEED_SCHOOL_ID, defaultLocale: 'en', invitationSmsEnabled: true, updatedAt: 'b' });
		expect('createdAt' in updated).toBe(false);
	});
});
