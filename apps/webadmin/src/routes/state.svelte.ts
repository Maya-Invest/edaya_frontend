import { adminSession, platform, errorMessage } from '$lib/api/client';
import { can } from '$lib/auth/platform-session';
import { fromStore } from 'svelte/store';

export function createOverviewState() {
	const admission = fromStore(adminSession);
	const allowed = () => can(admission.current.me, 'PLATFORM_ANALYTICS_READ');
	const metrics = resource(allowed, () => platform.platformUsers.getMetrics({}));
	return {
		get admission() { return admission.current; },
		get metrics() { return metrics.data; },
		get loading() { return allowed() && !metrics.data && !metrics.error; },
		get error() { return metrics.error; },
		refresh: metrics.refresh,
	};
}

function resource<T>(enabled: () => boolean, request: () => Promise<T>) {
	let data = $state<T>();
	let error = $state('');
	let generation = $state(0);
	$effect(() => {
		void generation;
		data = undefined;
		error = '';
		if (!enabled())
			return;
		let current = true;
		void request()
			.then((value) => {
				if (current)
					data = value;
			})
			.catch((reason) => {
				if (current)
					error = errorMessage(reason);
			});
		return () => {
			current = false;
		};
	});
	return {
		get data() {
			return data;
		},
		get error() {
			return error;
		},
		refresh() {
			generation++;
		},
	};
}

export function operationalInsights() {
	const session = fromStore(adminSession);
	let days = $state<7 | 30>(7);
	const current = resource(
		() =>
			can(session.current.me, 'PLATFORM_OPERATIONS_READ')
			|| can(session.current.me, 'PLATFORM_SUPPORT_READ')
			|| can(session.current.me, 'PLATFORM_SCHOOL_READ'),
		() => platform.platformUsers.getAttention({}),
	);
	const trend = resource(
		() => can(session.current.me, 'PLATFORM_NOTIFICATION_LOG_READ'),
		() => platform.platformUsers.getDeliveryTrend({ days }),
	);
	return {
		current,
		trend,
		get days() {
			return days;
		},
		set days(n: 7 | 30) {
			days = n;
		},
	};
}
