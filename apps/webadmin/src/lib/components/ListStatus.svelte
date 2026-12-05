<script lang="ts">
	import { t } from '$lib/ui.svelte';

	const { allowed, loading, error, empty, retry } = $props<{ allowed: boolean; loading: boolean; error: string; empty: boolean; retry: () => void }>();
</script>
{#if !allowed}<p role="status">{t('You do not have permission to view this page.', 'Vous n’avez pas l’autorisation de consulter cette page.')}</p>
{:else if loading}<p role="status">{t('Loading…', 'Chargement…')}</p>
{:else if error}<p role="alert" class="error">{error}</p><button onclick={retry}>{t('Retry', 'Réessayer')}</button>
{:else if empty}<p role="status">{t('No matching records.', 'Aucun résultat.')}</p>{/if}
