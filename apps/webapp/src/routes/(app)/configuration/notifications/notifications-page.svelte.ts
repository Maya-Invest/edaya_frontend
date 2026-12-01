import type { NotificationAvailability, SchoolNotificationSettings } from '$lib/api/notification-templates-data';
import type { components } from '$lib/api/schema';
import type { EventNotificationTemplateKey } from '$lib/notification-templates/catalog';
import type { NotificationsPageSlice } from './lib/notifications-helpers';
import { settingsFromUpdate } from '$lib/api/notification-templates-data';
import { getBrowserSchoolClient } from '$lib/api/school-client';
import { authSession } from '$lib/auth/session.svelte';
import { RouteVersionSnapshot } from '$lib/navigation/route-version-snapshot';
import { hasAnyPermission } from '$lib/permissions';
import { getContext, setContext } from 'svelte';
import { loadNotificationsSlice, queryNotificationsListPage } from './lib/notifications-queries';
import { runNotificationsRouteMutation } from './lib/notifications-route-mutation';

const NOTIFICATIONS_VERSION_FAMILIES = [] as const;

const NOTIFICATIONS_PAGE_STATE_KEY = Symbol('notifications-page-state');

export type { NotificationsPageSlice };

export interface EventChannelChanges {
	email?: boolean;
	push?: boolean;
	phone?: boolean;
}

export interface NotificationSettingsUpdate {
	defaultLocale?: 'fr' | 'en';
	events?: Partial<Record<EventNotificationTemplateKey, EventChannelChanges>>;
	phonePolicy?: SchoolNotificationSettings['phonePolicy'];
	invitationSmsEnabled?: boolean;
	/** The settings `updatedAt` read when the editor opened; a newer change rejects the save. */
	expectedUpdatedAt?: string | null;
	successMessage?: string;
}

export type NotificationTemplatePreview = components['schemas']['NotificationTemplatePreview'];
export type NotificationPreviewChannel = NotificationTemplatePreview['channel'];

export class NotificationsPageState {
	slice = $state<NotificationsPageSlice | null>(null);

	private readVersion = 0;

	private readonly versions = new RouteVersionSnapshot(NOTIFICATIONS_VERSION_FAMILIES);

	applySlice(data: NotificationsPageSlice) {
		this.readVersion++;
		this.slice = data;
		this.versions.markLoaded();
	}

	clear() {
		this.readVersion++;
		this.slice = null;
	}

	get schoolId() {
		return this.slice?.schoolId ?? null;
	}

	get settings(): SchoolNotificationSettings | null {
		return this.slice?.settings ?? null;
	}

	get availability(): NotificationAvailability | null {
		return this.slice?.availability ?? null;
	}

	applySettings(settings: SchoolNotificationSettings) {
		if (!this.slice || settings.schoolId !== this.slice.schoolId) {
			return;
		}
		this.slice = { ...this.slice, settings };
	}

	queryListPage() {
		return queryNotificationsListPage(this);
	}

	async refreshSlice() {
		const request = ++this.readVersion;
		const schoolId = authSession.schoolId;
		const actorId = authSession.userId;
		const data = await loadNotificationsSlice();
		if (request === this.readVersion && schoolId === authSession.schoolId && actorId === authSession.userId)
			this.applySlice(data);
	}

	async invalidateIfStale() {
		if (!this.versions.isStale()) {
			return;
		}
		await this.refreshSlice();
	}

	async readPhoneMethods() {
		if (!this.schoolId || this.schoolId !== authSession.schoolId || !hasAnyPermission(['SCHOOL_LIFECYCLE_MANAGE']))
			throw new Error('School unavailable');
		return getBrowserSchoolClient().queries.getSchoolMessagingMethods({});
	}

	/** Read-only sample rendered by the adapter that sends the channel; it never saves or sends anything. */
	async readPreview(input: { event: NotificationTemplatePreview['event']; channel: NotificationPreviewChannel; locale: 'fr' | 'en' }, signal?: AbortSignal): Promise<NotificationTemplatePreview> {
		if (!this.schoolId || this.schoolId !== authSession.schoolId)
			throw new Error('School unavailable');
		return getBrowserSchoolClient().queries.getNotificationTemplatePreview(input as never, { signal }) as Promise<NotificationTemplatePreview>;
	}

	async updateSettings(input: NotificationSettingsUpdate): Promise<SchoolNotificationSettings | null> {
		const schoolId = this.schoolId;
		const previous = this.settings;
		if (!schoolId || !previous || previous.schoolId !== schoolId || !hasAnyPermission(['SCHOOL_LIFECYCLE_MANAGE'])) {
			return null;
		}

		const actor = authSession.userId;
		const current = () => this.schoolId === schoolId && authSession.schoolId === schoolId && authSession.userId === actor;
		const client = getBrowserSchoolClient();
		const result = await runNotificationsRouteMutation({
			request: () => client.commands.updateSchoolNotificationConfiguration({
				schoolId,
				defaultLocale: input.defaultLocale,
				events: input.events,
				phonePolicy: input.phonePolicy,
				invitationSmsEnabled: input.invitationSmsEnabled,
				expectedUpdatedAt: input.expectedUpdatedAt ?? undefined,
			}),
			successMessage: input.successMessage,
			apply: () => {},
			rollback: () => {
				if (current()) {
					this.applySettings(previous);
				}
			},
			onSuccess: (updated) => {
				if (current())
					this.applySettings(settingsFromUpdate(updated, previous));
			},
		});
		return result ? settingsFromUpdate(result, previous) : null;
	}
}

export function setNotificationsPageState(state: NotificationsPageState) {
	setContext(NOTIFICATIONS_PAGE_STATE_KEY, state);
}

export function getNotificationsPageState() {
	return getContext<NotificationsPageState>(NOTIFICATIONS_PAGE_STATE_KEY);
}
