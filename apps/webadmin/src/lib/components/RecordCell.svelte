<script lang="ts">
	import type { Snippet } from 'svelte';

	const {
		label,
		children,
		actions = false,
	}: { label: string; children: Snippet; actions?: boolean } = $props();
</script>

<td class="block min-w-0 py-2 @2xl:table-cell">
	<small class="block @2xl:hidden" aria-hidden="true">{label}</small>
	<div class={actions ? 'flex flex-wrap gap-1' : 'min-w-0'}>{@render children()}</div>
</td>
