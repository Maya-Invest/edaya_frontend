<script lang="ts">
	import type { Snippet } from 'svelte';
	import { onNavigate } from '$app/navigation';
	import { t } from '$lib/ui.svelte';
	import { Dialog } from 'bits-ui';
	import X from 'lucide-svelte/icons/x';
	import { tick } from 'svelte';

	const {
		title,
		saving = false,
		error = '',
		placement = 'center',
		onclose,
		children,
	} = $props<{
		title: string;
		saving?: boolean;
		error?: string;
		placement?: 'start' | 'center' | 'end';
		onclose: () => void;
		children: Snippet;
	}>();
	let content = $state<HTMLDivElement | null>(null);
	const opener = document.activeElement;
	// Native draft confirmation can refocus the dialog during navigation.
	// Let pending focus handlers finish before the route destroys the layer.
	onNavigate(() => tick());

	function dismiss(event: Event) {
		// The route owns dismissal, including draft confirmation and pending guards.
		event.preventDefault();
		if (!saving)
			onclose();
	}
</script>

<Dialog.Root open>
	<Dialog.Portal>
		<div
			class="modal modal-open"
			class:modal-start={placement === 'start'}
			class:modal-end={placement === 'end'}
		>
			<Dialog.Content
				bind:ref={content}
				preventScroll={false}
				onOpenAutoFocus={(event) => {
					event.preventDefault();
					if (content && !content.contains(document.activeElement))
						content.focus({ preventScroll: true });
				}}
				class={[
					'modal-box wrap-anywhere p-4 sm:p-6',
					placement === 'start'
						? 'h-dvh max-h-dvh max-w-xs'
						: placement === 'end'
						? 'h-dvh max-h-dvh w-full max-w-xl'
						: 'max-w-xl',
				]}
				onEscapeKeydown={dismiss}
				onInteractOutside={(event) => {
					if (placement === 'center')
						event.preventDefault();
					else
						dismiss(event);
				}}
				onCloseAutoFocus={(event) => {
					event.preventDefault();
					// Wait until Bits UI releases its focus and dismissal listeners.
					void tick().then(() => {
						if (document.querySelector('[role="dialog"]'))
							return;
						if (opener instanceof HTMLElement && opener.isConnected && opener !== document.body)
							opener.focus({ preventScroll: true });
						else
							document.getElementById('main')?.focus({ preventScroll: true });
					});
				}}
			>
				<div class="flex flex-col gap-4">
					<header class="flex items-start justify-between gap-2">
						<Dialog.Title class="card-title font-heading min-w-0">{title}</Dialog.Title>
						<button
							class="btn btn-sm btn-ghost btn-square"
							aria-label={t('Close', 'Fermer')}
							disabled={saving}
							onclick={onclose}
						>
							<X size={20} aria-hidden="true" />
						</button>
					</header>
					{#if saving}<progress
						class="progress progress-primary"
						aria-label={t('Saving…', 'Enregistrement…')}
					></progress>{/if}
					{#if error}<p role="alert" class="alert alert-soft alert-error">{error}</p>{/if}
					{@render children()}
				</div>
			</Dialog.Content>
		</div>
	</Dialog.Portal>
</Dialog.Root>
