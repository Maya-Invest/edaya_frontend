<script lang="ts">
	import type { Snippet } from 'svelte';
	import type { CollectionMenuContext } from './collection/context';
	import { cn } from '$lib/utils';
	import { getContext } from 'svelte';
	import { COLLECTION_MENU } from './collection/context';

	const {
		children,
		onclick,
		disabled = false,
		destructive = false,
		title,
	}: {
		children: Snippet;
		onclick?: (event: MouseEvent) => void;
		disabled?: boolean;
		destructive?: boolean;
		title?: string;
	} = $props();

	const menu = getContext<CollectionMenuContext | undefined>(COLLECTION_MENU);

	function handleClick(event: MouseEvent) {
		onclick?.(event);
		if (!disabled)
			menu?.close();
	}
</script>

<button
	type="button"
	class={cn(
		'control-focus ui-menu-row flex min-h-11 w-full items-center gap-2 rounded-none px-2 py-1.5 text-left text-sm hover:bg-secondary disabled:cursor-not-allowed disabled:opacity-50',
		destructive && 'text-destructive hover:text-destructive',
	)}
	{disabled}
	{title}
	onclick={handleClick}
>
	{@render children()}
</button>
