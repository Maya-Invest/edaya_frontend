import type { NotificationConfirmationLevel } from './notification-log-filters';
import { isNotificationTemplateKey } from '$lib/notification-templates/catalog';

export const CONFIRMATION_TONE: Record<NotificationConfirmationLevel, string> = {
	read: 'bg-accent/20 text-foreground',
	confirmed_delivered: 'bg-accent/20 text-foreground',
	accepted_only: 'bg-secondary text-foreground/80',
	uncertain: 'bg-highlight/15 text-foreground',
	failed: 'bg-destructive/10 text-destructive',
	skipped: 'bg-muted text-muted-foreground',
	pending: 'bg-muted text-muted-foreground',
};

/** Failure and skip codes the delivery pipeline records; anything else reads as an unrecognised failure. */
export const KNOWN_FAILURE_CODES = [
	'PROVIDER_RECEIPT_FAILED',
	'NOTIFY_DELIVERY_FAILED',
	'NOTIFY_ATTEMPTS_EXHAUSTED',
	'NOTIFY_VERSION_UNSUPPORTED',
	'DELIVERY_UNCERTAIN',
	'EMAIL_DELIVERY_UNCERTAIN',
	'SMS_DELIVERY_UNCERTAIN',
	'PUSH_DELIVERY_UNCERTAIN',
	'EMAIL_ADDRESS_REJECTED',
	'DISABLED_IN_CONFIGURATION',
	'method_unavailable',
	'missing_destination',
	'skipped',
] as const;

export type KnownFailureCode = typeof KNOWN_FAILURE_CODES[number];

export function failureCodeKey(code: string): string {
	return (KNOWN_FAILURE_CODES as readonly string[]).includes(code)
		? `notificationLog.failure.${code}`
		: 'notificationLog.failure.unknown';
}

export function eventLabelKey(eventKey: string | undefined): string | null {
	return eventKey && isNotificationTemplateKey(eventKey) ? `notificationTemplates.keys.${eventKey}` : null;
}
