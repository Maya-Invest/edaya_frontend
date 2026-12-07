import { en } from '$lib/i18n/dictionaries/en';
import { fr } from '$lib/i18n/dictionaries/fr';
import {
	enabledChannelsForTemplateKey,
	gatedChannelsForTemplateKey,
	isNotificationTemplateKey,
	listChannelsForTemplateKey,
	NOTIFICATION_TEMPLATE_KEYS,
	NOTIFICATION_TEMPLATE_VARIABLES,
	templateKeyFromPathname,
} from '$lib/notification-templates/catalog';
import { describe, expect, it } from 'bun:test';

const BACKEND_VARIABLES: Record<string, readonly string[]> = {
	'announcement.published': [
		'schoolName',
		'announcementTitle',
		'announcementBody',
		'announcementBodyShort',
		'priorityLabel',
	],
	'report_card.published': ['schoolName', 'studentName', 'periodName', 'classGroupName'],
	'attendance.recorded': [
		'schoolName',
		'studentName',
		'status',
		'statusLabel',
		'sessionTitle',
		'sessionDate',
		'sessionTime',
		'sessionTimeRange',
		'classGroupName',
	],
	'assessment.result_recorded': [
		'schoolName',
		'studentName',
		'assessmentTitle',
		'subjectName',
		'periodName',
		'score',
		'maxScore',
		'scoreDisplay',
	],
	'incident.recorded': [
		'schoolName',
		'studentName',
		'incidentTitle',
		'incidentDescription',
		'incidentDate',
		'incidentKindLabel',
	],
	'assessment.due_soon': [
		'schoolName',
		'assessmentTitle',
		'dueDate',
		'dueDateLabel',
		'classGroupName',
		'subjectName',
	],
	'calendar.event_reminder': [
		'schoolName',
		'eventTitle',
		'startDate',
		'endDate',
		'dateRange',
		'scopeLabel',
	],
	'student_photo.approved': ['schoolName', 'studentName'],
	'student_photo.rejected': ['schoolName', 'studentName', 'rejectionReason'],
	'family_feedback.opened': [
		'schoolName',
		'campaignTitle',
		'closesAtLabel',
		'targetCount',
	],
	'family_feedback.reminder': [
		'schoolName',
		'campaignTitle',
		'closesAtLabel',
		'pendingCount',
	],
	'family_feedback.published': [
		'schoolName',
		'campaignTitle',
		'targetCount',
	],
	'family_feedback.purge_reminder': [
		'schoolName',
		'campaignTitle',
		'purgeAtLabel',
	],
	'account_invitation': ['schoolName', 'inviteeName', 'inviteUrl', 'expiresAt', 'actorKind'],
};

describe('notification template catalog', () => {
	it('explains every supported variable in both locales', () => {
		for (const variables of Object.values(NOTIFICATION_TEMPLATE_VARIABLES)) {
			for (const variable of variables) {
				const key = `notificationTemplates.variable.${variable}`;
				expect((en as Record<string, string>)[key]?.trim().length).toBeGreaterThan(0);
				expect((fr as Record<string, string>)[key]?.trim().length).toBeGreaterThan(0);
			}
		}
	});

	it('matches backend placeholder names per template key', () => {
		expect(Object.keys(BACKEND_VARIABLES).sort()).toEqual([...NOTIFICATION_TEMPLATE_KEYS].sort());
		for (const key of NOTIFICATION_TEMPLATE_KEYS) {
			expect([...NOTIFICATION_TEMPLATE_VARIABLES[key]]).toEqual([...BACKEND_VARIABLES[key]]);
		}
	});

	it('names every event in both locales', () => {
		for (const key of NOTIFICATION_TEMPLATE_KEYS) {
			expect((en as Record<string, string>)[`notificationTemplates.keys.${key}`]?.trim().length).toBeGreaterThan(0);
			expect((fr as Record<string, string>)[`notificationTemplates.keys.${key}`]?.trim().length).toBeGreaterThan(0);
		}
	});

	it('switches channels per event; invitations follow the phone policy', () => {
		expect(gatedChannelsForTemplateKey('account_invitation')).toEqual([]);
		expect(gatedChannelsForTemplateKey('attendance.recorded')).toEqual(['email', 'push', 'sms']);
		expect(listChannelsForTemplateKey('account_invitation')).toEqual(['email', 'sms']);
		const settings = { invitationSmsEnabled: false, phonePolicy: { business: { allowed: ['sms'], default: 'sms' }, invitation: { allowed: [], default: null } } } as never;
		expect(enabledChannelsForTemplateKey(settings, 'account_invitation')).toEqual(['email']);
	});

	it('reads a dotted template key from a detail pathname', () => {
		expect(templateKeyFromPathname('/configuration/notifications/announcement.published')).toBe(
			'announcement.published',
		);
		expect(templateKeyFromPathname('/configuration/notifications/report_card.published/')).toBe(
			'report_card.published',
		);
		expect(templateKeyFromPathname('/configuration/notifications')).toBeNull();
		expect(isNotificationTemplateKey('homework.due_soon')).toBe(false);
	});
});
