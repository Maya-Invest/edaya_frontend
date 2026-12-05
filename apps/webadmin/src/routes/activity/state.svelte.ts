import { page } from '$app/state';
import { platform } from '$lib/api/client';
import { createAdministrationList } from '$lib/state/administration.svelte';
import { activityFilters } from './filters';

export function createActivityState() {
	return createAdministrationList('PLATFORM_AUDIT_READ', input => platform.platformUsers.listActivity({ ...input, ...activityFilters(page.url.searchParams) }));
}
