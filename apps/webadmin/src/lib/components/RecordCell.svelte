<script lang="ts">
	import type { Snippet } from 'svelte';
	import { design } from '$lib/design';

	const {
		label,
		children,
		actions = false,
	}: { label: string; children: Snippet; actions?: boolean } = $props();
</script>

<td class={design.cell}>
	<small class="block @2xl:hidden" aria-hidden="true">{label}</small>
	<div class={actions ? 'flex flex-wrap gap-1' : 'min-w-0'}>{@render children()}</div>
</td>
