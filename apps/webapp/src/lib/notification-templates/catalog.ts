import type { SchoolNotificationSettings } from '$lib/api/notification-templates-data';

/** Events EDaya can notify about. Wording comes from the platform; schools only switch channels. */
export const NOTIFICATION_TEMPLATE_KEYS = [
	'announcement.published',
	'report_card.published',
	'attendance.recorded',
	'assessment.result_recorded',
	'incident.recorded',
	'assessment.due_soon',
	'calendar.event_reminder',
	'student_photo.approved',
	'student_photo.rejected',
	'family_feedback.opened',
	'family_feedback.reminder',
	'family_feedback.published',
	'family_feedback.purge_reminder',
	'account_invitation',
] as const;

export type NotificationTemplateKey = typeof NOTIFICATION_TEMPLATE_KEYS[number];
export type EventNotificationTemplateKey = Exclude<NotificationTemplateKey, 'account_invitation'>;

export type NotificationTemplateCategory
	= | 'communications'
		| 'academic'
		| 'attendance'
		| 'students'
		| 'invitations';

export const NOTIFICATION_TEMPLATE_CATEGORIES: {
	key: NotificationTemplateCategory;
	keys: NotificationTemplateKey[];
}[] = [
	{
		key: 'communications',
		keys: [
			'announcement.published',
			'calendar.event_reminder',
			'family_feedback.opened',
			'family_feedback.reminder',
			'family_feedback.published',
			'family_feedback.purge_reminder',
		],
	},
	{
		key: 'academic',
		keys: [
			'report_card.published',
			'assessment.result_recorded',
			'assessment.due_soon',
		],
	},
	{
		key: 'attendance',
		keys: ['attendance.recorded', 'incident.recorded'],
	},
	{
		key: 'students',
		keys: ['student_photo.approved', 'student_photo.rejected'],
	},
	{
		key: 'invitations',
		keys: ['account_invitation'],
	},
];

export const ACCOUNT_INVITATION_TEMPLATE_KEY = 'account_invitation' as const satisfies NotificationTemplateKey;

export const NOTIFICATION_TEMPLATE_FIELDS = {
	'announcement.published': 'announcementPublished',
	'report_card.published': 'reportCardPublished',
	'attendance.recorded': 'attendanceRecorded',
	'assessment.result_recorded': 'assessmentResultRecorded',
	'incident.recorded': 'incidentRecorded',
	'assessment.due_soon': 'assessmentDueSoon',
	'calendar.event_reminder': 'calendarEventReminder',
	'student_photo.approved': 'studentPhotoApproved',
	'student_photo.rejected': 'studentPhotoRejected',
	'family_feedback.opened': 'familyFeedbackOpened',
	'family_feedback.reminder': 'familyFeedbackReminder',
	'family_feedback.published': 'familyFeedbackPublished',
	'family_feedback.purge_reminder': 'familyFeedbackPurgeReminder',
} as const satisfies Record<EventNotificationTemplateKey, keyof SchoolNotificationSettings>;

/** `in_app` is always on; email, push and phone (SMS or WhatsApp) are switched per event. */
export type NotificationSendChannel = 'in_app' | 'email' | 'push' | 'sms';
export type NotificationGatedChannel = 'email' | 'push' | 'sms';

export const NOTIFICATION_CHANNEL_FLAGS = {
	email: 'enable_email',
	push: 'enable_push',
	sms: 'enable_sms',
} as const satisfies Record<NotificationGatedChannel, string>;

/** Variable names each event's platform wording uses, shown for reference. */
export const NOTIFICATION_TEMPLATE_VARIABLES: Record<NotificationTemplateKey, readonly string[]> = {
	'announcement.published': ['schoolName', 'announcementTitle', 'announcementBody', 'announcementBodyShort', 'priorityLabel'],
	'report_card.published': ['schoolName', 'studentName', 'periodName', 'classGroupName'],
	'attendance.recorded': ['schoolName', 'studentName', 'status', 'statusLabel', 'sessionTitle', 'sessionDate', 'sessionTime', 'sessionTimeRange', 'classGroupName'],
	'assessment.result_recorded': ['schoolName', 'studentName', 'assessmentTitle', 'subjectName', 'periodName', 'score', 'maxScore', 'scoreDisplay'],
	'incident.recorded': ['schoolName', 'studentName', 'incidentTitle', 'incidentDescription', 'incidentDate', 'incidentKindLabel'],
	'assessment.due_soon': ['schoolName', 'assessmentTitle', 'dueDate', 'dueDateLabel', 'classGroupName', 'subjectName'],
	'calendar.event_reminder': ['schoolName', 'eventTitle', 'startDate', 'endDate', 'dateRange', 'scopeLabel'],
	'student_photo.approved': ['schoolName', 'studentName'],
	'student_photo.rejected': ['schoolName', 'studentName', 'rejectionReason'],
	'family_feedback.opened': ['schoolName', 'campaignTitle', 'closesAtLabel', 'targetCount'],
	'family_feedback.reminder': ['schoolName', 'campaignTitle', 'closesAtLabel', 'pendingCount'],
	'family_feedback.published': ['schoolName', 'campaignTitle', 'targetCount'],
	'family_feedback.purge_reminder': ['schoolName', 'campaignTitle', 'purgeAtLabel'],
	'account_invitation': ['schoolName', 'inviteeName', 'inviteUrl', 'expiresAt', 'actorKind'],
};

export interface EventChannelSwitches {
	enable_email: boolean;
	enable_push: boolean;
	enable_sms: boolean;
}

export function isInvitationTemplateKey(key: NotificationTemplateKey): key is typeof ACCOUNT_INVITATION_TEMPLATE_KEY {
	return key === ACCOUNT_INVITATION_TEMPLATE_KEY;
}

export function isNotificationTemplateKey(
	value: string | null | undefined,
): value is NotificationTemplateKey {
	return Boolean(value && (NOTIFICATION_TEMPLATE_KEYS as readonly string[]).includes(value));
}

export function templateKeyFromPathname(pathname: string): NotificationTemplateKey | null {
	const segment = decodeURIComponent(pathname.replace(/\/$/, '').split('/').pop() ?? '');
	return isNotificationTemplateKey(segment) ? segment : null;
}

/** Channels a school can switch for this event. Invitations follow the phone policy instead. */
export function gatedChannelsForTemplateKey(key: NotificationTemplateKey): NotificationGatedChannel[] {
	return isInvitationTemplateKey(key) ? [] : ['email', 'push', 'sms'];
}

export function listChannelsForTemplateKey(key: NotificationTemplateKey): NotificationSendChannel[] {
	return isInvitationTemplateKey(key) ? ['email', 'sms'] : ['in_app', 'email', 'push', 'sms'];
}

export function readEventTemplateEntry(
	settings: SchoolNotificationSettings | null | undefined,
	key: NotificationTemplateKey,
): EventChannelSwitches | undefined {
	if (!settings || isInvitationTemplateKey(key))
		return undefined;
	return settings[NOTIFICATION_TEMPLATE_FIELDS[key]];
}

/** Effective channels only; without settings nothing is implied. */
export function enabledChannelsForTemplateKey(settings: SchoolNotificationSettings | null | undefined, key: NotificationTemplateKey): NotificationSendChannel[] | null {
	if (!settings)
		return null;
	if (isInvitationTemplateKey(key)) {
		const phone = settings.phonePolicy ? settings.phonePolicy.invitation.allowed.length > 0 : settings.invitationSmsEnabled;
		return phone ? ['email', 'sms'] : ['email'];
	}
	const entry = readEventTemplateEntry(settings, key);
	if (!entry)
		return null;
	return ['in_app' as const, ...(['email', 'push', 'sms'] as const).filter(channel => entry[NOTIFICATION_CHANNEL_FLAGS[channel]])];
}
