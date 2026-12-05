<script lang="ts">
	import type { Snippet } from 'svelte';
	import { t } from '$lib/ui.svelte';
	import { onMount } from 'svelte';

	const { title, onclose, children } = $props<{
		title: string;
		onclose: () => void;
		children: Snippet;
	}>();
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
		onclose();
	}
</script>
<dialog bind:this={dialog!} class="detail-dialog" aria-labelledby={id} oncancel={cancel}>
	<header><h2 id={id}>{title}</h2><button onclick={onclose}>{t('Close', 'Fermer')}</button></header>
	<div class="dialog-content">{@render children()}</div>
</dialog>
