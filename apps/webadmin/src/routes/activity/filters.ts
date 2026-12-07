import type { components } from '@maya-invest/edaya-api-client/schema';

/** Accept date-input values only. Arbitrary deep links must never throw during route loading. */
export function activityFilters(params: URLSearchParams): Partial<components['schemas']['ListActivityRequest']> {
	const filters: Partial<components['schemas']['ListActivityRequest']> = {};
	for (const key of ['schoolId', 'actorId', 'action'] as const) {
		const value = params.get(key)?.trim();
		if (value)
			filters[key] = value;
	}
	const outcome = params.get('outcome');
	if (outcome === 'succeeded' || outcome === 'failed' || outcome === 'denied')
		filters.outcome = outcome;
	for (const key of ['from', 'to'] as const) {
		const value = params.get(key);
		if (!value || !/^\d{4}-\d{2}-\d{2}$/.test(value))
			continue;
		const timestamp = Date.parse(`${value}T00:00:00.000Z`);
		if (Number.isFinite(timestamp) && new Date(timestamp).toISOString().slice(0, 10) === value)
			filters[key] = `${value}${key === 'to' ? 'T23:59:59.999Z' : 'T00:00:00.000Z'}`;
	}
	return filters;
}
