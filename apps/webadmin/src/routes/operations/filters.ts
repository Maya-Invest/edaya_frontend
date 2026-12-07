import { activityFilters } from '../activity/filters';

export const channels = ['email', 'sms', 'whatsapp', 'push'] as const;
export const outcomes = [
	'failed',
	'uncertain',
	'pending',
	'skipped',
	'accepted_only',
	'confirmed_delivered',
	'read',
] as const;
export const recipients = ['staff', 'teacher', 'guardian', 'student'] as const;
export const statuses = ['failed', 'dead', 'pending', 'uncertain'] as const;

function common(p: URLSearchParams) {
	const { schoolId, from, to } = activityFilters(p);
	return { schoolId, from, to };
}
export function deliveryFilters(p: URLSearchParams) {
	const range = common(p);
	// Preserve the dashboard's exact upper bound until the date filter is edited.
	const until = p.get('until');
	if (until && range.to && until.slice(0, 10) === range.to.slice(0, 10) && Number.isFinite(Date.parse(until)))
		range.to = new Date(until).toISOString();
	return {
		...range,
		channel: channels.find(v => v === p.get('channel')),
		outcome: outcomes.find(v => v === p.get('outcome')),
		recipientKind: recipients.find(v => v === p.get('recipientKind')),
		recipientId: p.get('recipientId')?.trim() || undefined,
		eventKey: p.get('eventKey')?.trim() || undefined,
	};
}
export function jobFilters(p: URLSearchParams) {
	return {
		...common(p),
		kind: p.get('kind')?.trim() || undefined,
		status: statuses.find(v => v === p.get('status')),
		failureCode: p.get('failureCode')?.trim() || undefined,
		retryable: p.get('retryable') === 'true' ? true : p.get('retryable') === 'false' ? false : undefined,
	};
}
