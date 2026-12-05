import type { components } from '@maya-invest/edaya-api-client/schema';
import { adminSession, platform, errorMessage } from '$lib/api/client';
import { can } from '$lib/auth/platform-session';
import { fromStore } from 'svelte/store';

export function createOverviewState() {
	const admission = fromStore(adminSession);
	let metrics = $state<components['schemas']['GetMetricsResponse']>();
	let loading = $state(false);
	let error = $state('');
	let revision = $state(0);
	$effect(() => {
		const me = admission.current.me;
		void revision;
		let current = true;
		metrics = undefined;
		error = '';
		loading = can(me, 'PLATFORM_ANALYTICS_READ');
		if (loading) {
			void platform.platformUsers.getMetrics({}).then((value) => {
				if (current)
					metrics = value;
			}).catch((reason) => {
				if (current)
					error = errorMessage(reason);
			}).finally(() => {
				if (current)
					loading = false;
			});
		}
		return () => {
			current = false;
		};
	});
	return { get admission() {
			return admission.current;
		}, get metrics() {
			return metrics;
		}, get loading() {
			return loading;
		}, get error() {
			return error;
		}, refresh() {
			revision++;
		} };
}
