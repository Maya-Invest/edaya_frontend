<script lang="ts">
	import type { Snippet } from 'svelte';
	import { t } from '$lib/ui.svelte';
	import { onMount } from 'svelte';

	const { title, saving = false, error = '', onclose, children } = $props<{ title: string; saving?: boolean; error?: string; onclose: () => void; children: Snippet }>();
	const id = $props.id();
	let dialog: HTMLDialogElement;
	onMount(() => {
		const opener = document.activeElement;
		dialog.showModal();
		return () => {
			if (opener instanceof HTMLElement && opener.isConnected)
				opener.focus();
		};
	});
	function cancel(event: Event) {
		event.preventDefault();
		if (!saving)
			onclose();
	}
</script>
<dialog bind:this={dialog!} class="mutation-dialog" aria-labelledby={id} oncancel={cancel}>
	<header><h2 id={id}>{title}</h2><button disabled={saving} onclick={onclose}>{t('Close', 'Fermer')}</button></header>
	{#if error}<p role="alert" class="error">{error}</p>{/if}
	{@render children()}
</dialog>
