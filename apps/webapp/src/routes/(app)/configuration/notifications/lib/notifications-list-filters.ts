import type { SchoolNotificationSettings } from '$lib/api/notification-templates-data';
import type { NotificationTemplateKey } from '$lib/notification-templates/catalog';
import { defineUrlFilterCodec } from '$lib/list/url-filter-codec';
import { enabledChannelsForTemplateKey } from '$lib/notification-templates/catalog';

export const notificationListFilters = defineUrlFilterCodec({
	q: { type: 'search', default: '' },
	channel: { type: 'enum', default: 'all', values: ['all', 'in_app', 'email', 'push', 'sms'] as const },
});

/** The channel filter matches events whose channel is switched on. */
export function matchesNotificationTemplate(key: NotificationTemplateKey, label: string, settings: SchoolNotificationSettings | null, filters: ReturnType<typeof notificationListFilters.read>): boolean {
	const channels: readonly string[] | null = enabledChannelsForTemplateKey(settings, key);
	return label.toLocaleLowerCase().includes(filters.q.trim().toLocaleLowerCase())
		&& (filters.channel === 'all' || Boolean(channels?.includes(filters.channel)));
}
