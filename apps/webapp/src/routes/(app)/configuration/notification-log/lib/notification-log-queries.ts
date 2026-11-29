import type { PageQueryRequest } from '$lib/queries/page-status';
import type { NotificationLogPageState } from '../notification-log-page.svelte';
import { listPageHasItems, resolvePageLoad } from '$lib/queries/page-status';

/** PageQuery owner for the delivery log: seeds the first batch of the URL's filtered query. */
export function queryNotificationLogPage(state: NotificationLogPageState) {
	return (url: URL, request?: PageQueryRequest) => resolvePageLoad(url, {
		empty: () => ({ loaded: 0 }),
		load: async (signal) => {
			await state.loadFirstPage(signal);
			signal.throwIfAborted();
			return { loaded: state.rows.length };
		},
		hasItems: listPageHasItems,
		errorMessage: 'Unable to load the notification log.',
	}, request);
}
