<script lang="ts">
	import { visibleNavigation } from '$lib/config/navigation';
	import { t } from '$lib/ui.svelte';
	import { createOverviewState } from './state.svelte';

	const state = createOverviewState();
</script>
<h1>{t('Overview', 'Vue d’ensemble')}</h1>
{#if state.admission.me}
	<p>{t('Signed in as', 'Connecté en tant que')} <strong>{state.admission.me.email}</strong></p>
	{#if state.loading}<p role="status">{t('Loading activity…', 'Chargement de l’activité…')}</p>{:else if state.error}<p role="alert" class="error">{state.error}</p><button onclick={state.refresh}>{t('Retry', 'Réessayer')}</button>{/if}
	{#if state.metrics}
		<div class="cards"><section class="panel"><h2>{t('Schools', 'Écoles')}</h2><strong class="metric">{state.metrics.schools}</strong></section><section class="panel"><h2>{t('Used in the last 7 days', 'Utilisées dans les 7 derniers jours')}</h2><strong class="metric">{state.metrics.humanActive7}</strong></section><section class="panel"><h2>{t('Used in the last 30 days', 'Utilisées dans les 30 derniers jours')}</h2><strong class="metric">{state.metrics.humanActive30}</strong></section><section class="panel"><h2>{t('Machine requests · 30 days', 'Requêtes machine · 30 jours')}</h2><strong class="metric">{state.metrics.machineRequests30.toLocaleString()}</strong></section></div>
		<p>{t('Usage counts schools with successful human business requests. Machine activity is separate. Days use UTC.', 'L’utilisation compte les écoles ayant des requêtes métier humaines réussies. L’activité machine est distincte. Les jours utilisent UTC.')}</p>
		<small>{t('Coverage starts', 'Début de la couverture')} : {state.metrics.coverageStart ?? t('No activity recorded yet', 'Aucune activité enregistrée')}. {t('As of', 'Au')} {state.metrics.asOf}</small>
		<section class="panel"><h2>{t('School creation invitations · 30-day issue cohort', 'Invitations de création · cohorte des 30 derniers jours')}</h2><p>{state.metrics.invitationCohort.issued} {t('issued', 'envoyées')} · {state.metrics.invitationCohort.converted} {t('schools created', 'écoles créées')} · {state.metrics.invitationCohort.onboardingCompleted} {t('onboarding completed', 'configurations terminées')}</p><small>{state.metrics.invitationCohort.from} — {state.metrics.invitationCohort.to}</small></section>
	{/if}
	<div class="cards">{#each visibleNavigation(state.admission.me).filter(item => item.href !== '/') as item (item.href)}<a class="panel" href={item.href}><h2>{t(item.label, item.french)}</h2><span>{t('Open', 'Ouvrir')} →</span></a>{/each}</div>
{/if}
