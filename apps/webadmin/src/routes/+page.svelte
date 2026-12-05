<script lang="ts">
	import { visibleNavigation } from '$lib/config/navigation';
	import { t } from '$lib/ui.svelte';
	import OperationalInsights from './OperationalInsights.svelte';
	import { createOverviewState } from './state.svelte';

	const state = createOverviewState();
</script>

<div class="card-xl"><h1 class="card-title font-heading">{t('Overview', 'Vue d’ensemble')}</h1></div>
{#if state.admission.me}
	<p>
		{t('Signed in as', 'Connecté en tant que')}
		<strong>{state.admission.me.email}</strong>
	</p>
	<OperationalInsights me={state.admission.me} refresh={state.refresh} />
	{#if state.loading}<p role="status" class="alert alert-soft">
		{t('Loading activity…', 'Chargement de l’activité…')}
	</p>{:else if state.error}<p role="alert" class="alert alert-error alert-soft">{state.error}</p>
		<button class="btn h-auto min-h-10 max-w-full py-2" onclick={state.refresh}>
			{t('Retry', 'Réessayer')}
		</button>{/if}
	{#if state.metrics}
		{@const metrics = state.metrics}
		{@const cohort = metrics.invitationCohort}
		{@const locale = t('en', 'fr')}
		<div class="grid gap-4 xl:grid-cols-2">
			<section data-theme="edaya-surface" class="card card-border min-w-0 gap-3 p-4 sm:p-5">
				<h2 class="card-title font-heading">{t('Platform usage', 'Utilisation de la plateforme')}</h2>
				<dl class="grid grid-cols-1 gap-x-4 gap-y-2 sm:grid-cols-2">
					<dt class="fieldset-legend block py-0 whitespace-normal">{t('Schools', 'Écoles')}</dt>
					<dd class="min-w-0">{metrics.schools.toLocaleString(locale)}</dd>
					<dt class="fieldset-legend block py-0 whitespace-normal">
						{t('Active schools · 7 days', 'Écoles actives · 7 jours')}
					</dt>
					<dd class="min-w-0">{metrics.coverageStart ? metrics.humanActive7.toLocaleString(locale) : '—'}</dd>
					<dt class="fieldset-legend block py-0 whitespace-normal">
						{t('Active schools · 30 days', 'Écoles actives · 30 jours')}
					</dt>
					<dd class="min-w-0">
						{metrics.coverageStart ? metrics.humanActive30.toLocaleString(locale) : '—'}
					</dd>
					<dt class="fieldset-legend block py-0 whitespace-normal">
						{t('Machine requests · 30 days', 'Requêtes machine · 30 jours')}
					</dt>
					<dd class="min-w-0">
						{metrics.coverageStart ? metrics.machineRequests30.toLocaleString(locale) : '—'}
					</dd>
				</dl>
				<small class="block">
					{t(
						'A school is active when someone successfully uses a school service.',
						'Une école est active lorsqu’une personne utilise un service scolaire avec succès.',
					)}
					{metrics.coverageStart
						? t('Coverage since ', 'Données depuis le ') + metrics.coverageStart
						: t('No usage recorded yet.', 'Aucune utilisation enregistrée.')}
				</small>
			</section>
			<section data-theme="edaya-surface" class="card card-border min-w-0 gap-3 p-4 sm:p-5">
				<h2 class="card-title font-heading">{t('Invitation conversion', 'Conversion des invitations')}</h2>
				<small class="block">
					{t(
						'School invitations issued in the last 30 days',
						'Invitations de création émises sur les 30 derniers jours',
					)}
				</small>
				{#each [[t('Issued', 'Émises'), cohort.issued], [t('Schools created', 'Écoles créées'), cohort.converted], [t('Onboarding completed', 'Configurations terminées'), cohort.onboardingCompleted]] as const as [label, count] (label)}
					<div class="flex flex-wrap items-center justify-between gap-3">
						<span>{label}</span>
						<b>
							{count.toLocaleString(locale)}
							{cohort.issued
								? `· ${(count / cohort.issued).toLocaleString(locale, { style: 'percent' })}`
								: ''}
						</b>
					</div>
					<progress
						class="progress progress-primary"
						aria-label={label}
						value={count}
						max={cohort.issued || 1}
					></progress>
				{/each}
			</section>
		</div>
		<small class="block">
			{t('As of', 'Au')}
			{new Date(metrics.asOf).toLocaleString(locale, { timeZone: 'UTC' })} UTC
		</small>
	{/if}
	{#if !state.metrics && !state.loading}<nav
		data-theme="edaya-surface" class="card card-border flex-row flex-wrap items-end gap-3 p-4"
		aria-label={t('Shortcuts', 'Raccourcis')}
	>
		{#each visibleNavigation(state.admission.me).filter(item => item.href !== '/') as item (item.href)}<a
			class="link link-primary"
			href={item.href}
		>
			{t(item.label, item.french)} →
		</a>{/each}
	</nav>{/if}
{/if}
