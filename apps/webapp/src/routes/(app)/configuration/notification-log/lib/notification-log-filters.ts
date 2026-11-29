import type { components } from '$lib/api/schema';
import { defineUrlFilterCodec } from '$lib/list/url-filter-codec';
import { NOTIFICATION_TEMPLATE_KEYS } from '$lib/notification-templates/catalog';

export type NotificationDeliveryListRequest = components['schemas']['ListNotificationDeliveriesQuery'];
export type NotificationInspectionChannel = components['schemas']['NotificationInspectionChannel'];
export type NotificationConfirmationLevel = components['schemas']['NotificationConfirmationLevel'];
export type NotificationRecipientKind = NonNullable<NotificationDeliveryListRequest['recipientKind']>;

export const NOTIFICATION_LOG_CHANNELS = ['email', 'sms', 'whatsapp', 'push'] as const satisfies readonly NotificationInspectionChannel[];
/** Strongest proof first; `accepted_only` is as far as email, SMS and push can be proven. */
export const NOTIFICATION_CONFIRMATION_LEVELS = ['read', 'confirmed_delivered', 'accepted_only', 'uncertain', 'failed', 'skipped', 'pending'] as const satisfies readonly NotificationConfirmationLevel[];
export const NOTIFICATION_RECIPIENT_KINDS = ['staff', 'guardian', 'student', 'teacher'] as const satisfies readonly NotificationRecipientKind[];

export const notificationLogFilters = defineUrlFilterCodec({
	event: { type: 'enum', default: 'all', values: ['all', ...NOTIFICATION_TEMPLATE_KEYS] as const },
	channel: { type: 'enum', default: 'all', values: ['all', ...NOTIFICATION_LOG_CHANNELS] as const },
	outcome: { type: 'enum', default: 'all', values: ['all', ...NOTIFICATION_CONFIRMATION_LEVELS] as const },
	recipient: { type: 'enum', default: 'all', values: ['all', ...NOTIFICATION_RECIPIENT_KINDS] as const },
	from: { type: 'string', default: '' },
	to: { type: 'string', default: '' },
	source: { type: 'search', default: '' },
});

export type NotificationLogFilters = ReturnType<typeof notificationLogFilters.read>;

/** Facets counted by the Filter panel badge; the source-key search is excluded like other searches. */
export const NOTIFICATION_LOG_FACETS = ['event', 'channel', 'outcome', 'recipient', 'from', 'to'] as const;

export const DEFAULT_NOTIFICATION_LOG_FACETS = {
	event: 'all',
	channel: 'all',
	outcome: 'all',
	recipient: 'all',
	from: '',
	to: '',
} as const satisfies Partial<NotificationLogFilters>;

export function activeNotificationLogFacetCount(filters: NotificationLogFilters): number {
	return NOTIFICATION_LOG_FACETS.filter(key => filters[key] !== DEFAULT_NOTIFICATION_LOG_FACETS[key]).length;
}

const DAY = /^\d{4}-\d{2}-\d{2}$/;

/** A `YYYY-MM-DD` day in the viewer's timezone as an instant: its first or last millisecond. */
export function dayBoundary(day: string, edge: 'start' | 'end'): string | undefined {
	if (!DAY.test(day))
		return undefined;
	const instant = new Date(`${day}T${edge === 'start' ? '00:00:00.000' : '23:59:59.999'}`);
	return Number.isNaN(instant.getTime()) ? undefined : instant.toISOString();
}

/** The server filter for a URL filter set; pagination is added by the loader. */
export function notificationLogRequest(filters: NotificationLogFilters): Omit<NotificationDeliveryListRequest, 'limit' | 'offset'> {
	const request: Omit<NotificationDeliveryListRequest, 'limit' | 'offset'> = {};
	if (filters.event !== 'all')
		request.eventKey = filters.event;
	if (filters.channel !== 'all')
		request.channel = filters.channel as NotificationInspectionChannel;
	if (filters.outcome !== 'all')
		request.outcome = filters.outcome as NotificationConfirmationLevel;
	if (filters.recipient !== 'all')
		request.recipientKind = filters.recipient as NotificationRecipientKind;
	const source = filters.source.trim();
	if (source)
		request.sourceKey = source;
	const from = dayBoundary(filters.from, 'start');
	if (from)
		request.from = from;
	const to = dayBoundary(filters.to, 'end');
	if (to)
		request.to = to;
	return request;
}
