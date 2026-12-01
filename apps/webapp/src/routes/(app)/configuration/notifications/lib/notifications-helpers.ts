import type { NotificationAvailability, SchoolNotificationSettings } from '$lib/api/notification-templates-data';

export interface NotificationsPageSlice {
	schoolId: string | null;
	settings: SchoolNotificationSettings | null;
	/** Adapter health and WhatsApp template status; absent when the backend has no notification adapters. */
	availability: NotificationAvailability | null;
}

export function emptyNotificationsSlice(): NotificationsPageSlice {
	return {
		schoolId: null,
		settings: null,
		availability: null,
	};
}
