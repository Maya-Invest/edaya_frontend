<script lang="ts">
	import type { Snippet } from 'svelte';
	import { page } from '$app/state';
	import { t } from '$lib/ui.svelte';
	import SlidersHorizontal from 'lucide-svelte/icons/sliders-horizontal';

	const { children, fields, stacked = false }: {
		children: Snippet;
		fields?: string[];
		stacked?: boolean;
	} = $props();
	const id = $props.id();
	const active = $derived(fields?.filter(key => page.url.searchParams.get(key)).length ?? 0);
	let expanded = $state(false);
</script>

{#if fields}
	<button type="button" class="btn h-auto min-h-10 py-2 sm:hidden" aria-expanded={expanded}
		aria-controls={id} onclick={() => expanded = !expanded}>
		<SlidersHorizontal size={18} aria-hidden="true" />{t('Filters', 'Filtres')}
		{#if active}<span class="badge badge-primary">{active}</span>{/if}
	</button>
{/if}
<form data-theme="edaya-surface" {id} method="GET" class={[
	'card card-border min-w-0 gap-3 p-4',
	!stacked && 'flex-row flex-wrap items-end',
	fields && !expanded && 'hidden sm:flex',
]}>
	{@render children()}
</form>
