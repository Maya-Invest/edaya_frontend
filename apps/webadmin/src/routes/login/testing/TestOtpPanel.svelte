<script lang="ts">
	import type { PrimaryStatus } from '@edaya/web-auth';
	import { t } from '$lib/ui.svelte';
	import { onMount } from 'svelte';
	import { TestOtpPanelState } from './test-otp-panel-state.svelte';

	const { primary, busy, now, onCode, onClear }: {
		primary: PrimaryStatus | null;
		busy: boolean;
		now: number;
		onCode?: (code: string) => void;
		onClear?: (code: string) => void;
	} = $props();
	const state = new TestOtpPanelState(() => primary, () => busy, () => now, code => onCode?.(code), code => onClear?.(code));
	$effect(() => state.synchronize());
	onMount(() => state.mount());
</script>

{#if state.available && state.pending && state.visible}
	<div class="panel" data-testid="auth-testing-panel">
		<p>{t('Testing only', 'Mode test uniquement')}</p>
		<button type="button" data-testid="auth-test-reveal" disabled={busy || state.loading} onclick={() => void state.enter()}>{t('Enter test code', 'Saisir le code de test')}</button>
		{#if state.entered}<p role="status" data-testid="auth-test-entered">{t('Test code entered. Continue to verify it.', 'Code de test saisi. Continuez pour le vérifier.')}</p>{/if}
		{#if state.failed}<p role="status">{t('Test code unavailable. Try again or request a new code.', 'Code de test indisponible. Réessayez ou demandez un nouveau code.')}</p>{/if}
	</div>
{/if}
