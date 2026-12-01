import type { PageQueryRequest } from '$lib/queries/page-status';
import type { FamilyFeedbackTemplatesPageState } from '../family-feedback-templates-page.svelte';
import { listPageHasItems, resolvePageLoad } from '$lib/queries/page-status';

export function queryFamilyFeedbackTemplatesPage(state: FamilyFeedbackTemplatesPageState) {
	return (url: URL, request?: PageQueryRequest) => resolvePageLoad(url, {
		empty: () => ({}),
		load: async (signal) => {
			await state.loadTemplates(state.includeArchived, signal);
			signal.throwIfAborted();
			return {};
		},
		hasItems: listPageHasItems,
		errorMessage: 'Unable to load family feedback templates.',
	}, request);
}
