<script lang="ts">
	import { t } from '$lib/ui.svelte';
	import CircleAlert from 'lucide-svelte/icons/circle-alert';
	import LockKeyhole from 'lucide-svelte/icons/lock-keyhole';
	import SearchX from 'lucide-svelte/icons/search-x';

	const { allowed, loading, error, empty, retry } = $props<{
		allowed: boolean;
		loading: boolean;
		error: string;
		empty: boolean;
		retry: () => void;
	}>();
</script>

{#if !allowed}
	<p class="alert alert-warning" role="status">
		<LockKeyhole size={18} aria-hidden="true" />{t(
			'You do not have permission to view this page.',
			'Vous n’avez pas l’autorisation de consulter cette page.',
		)}
	</p>
{:else if loading}
	<p class="alert alert-soft" role="status">
		<span class="loading loading-spinner loading-sm"></span>
		{t('Loading…', 'Chargement…')}
	</p>
{:else if error}
	<div class="alert alert-soft alert-error" role="alert">
		<CircleAlert size={18} aria-hidden="true" />
		<span>{error}</span>
		<button class="btn btn-sm" onclick={retry}>{t('Retry', 'Réessayer')}</button>
	</div>
{:else if empty}
	<p role="status" class="alert alert-soft">
		<SearchX size={18} aria-hidden="true" />{t('No matching records.', 'Aucun résultat.')}
	</p>
{/if}
