<script lang="ts">
	import type { Snippet } from 'svelte';
	import DataState from '$lib/components/ui/DataState.svelte';
	import { untrack } from 'svelte';
	import { getFamilyFeedbackPageState } from '../family-feedback-page.svelte';

	const { children }: { children: Snippet } = $props();
	const feedback = getFamilyFeedbackPageState();
	let attempt = $state(0);

	$effect(() => {
		void attempt;
		void feedback.optionScope;
		const controller = new AbortController();
		untrack(() => void feedback.loadOptions(controller.signal));
		return () => {
			controller.abort();
			feedback.clearOptions();
		};
	});
</script>

<DataState status={feedback.optionsStatus} compact onRetry={() => attempt++}>
	{@render children()}
</DataState>
