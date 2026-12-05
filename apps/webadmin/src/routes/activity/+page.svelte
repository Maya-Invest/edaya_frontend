<script lang="ts">
	import { page } from '$app/state';
	import DetailDialog from '$lib/components/DetailDialog.svelte';
	import FilterBar from '$lib/components/FilterBar.svelte';
	import ListStatus from '$lib/components/ListStatus.svelte';
	import RecordCell from '$lib/components/RecordCell.svelte';
	import SchoolPicker from '$lib/components/SchoolPicker.svelte';
	import StatusBadge from '$lib/components/StatusBadge.svelte';
	import { t, timestamp } from '$lib/ui.svelte';
	import { createActivityState } from './state.svelte';

	const state = createActivityState();
</script>

<div class="card-xl"><h1 class="card-title font-heading">{t('Admin Activity', 'Activité administrative')}</h1></div>
<p>
	{t(
		'Audited administrative actions, filtered in UTC. Sensitive payloads and credentials are excluded.',
		'Actions administratives auditées, filtrées en UTC. Les données sensibles et les identifiants secrets sont exclus.',
	)}
</p>
{#if state.allowed}<FilterBar fields={['schoolId', 'actorId', 'action', 'outcome', 'from', 'to']}>
	{#key page.url.search}<div class="min-w-0 flex-1 basis-60">
		<SchoolPicker value={page.url.searchParams.get('schoolId') ?? ''} />
	</div>{/key}{#each [['actorId', t('Actor ID', 'Identifiant de l’acteur')], ['action', t('Action', 'Action')]] as [key, label] (key)}<label
		class="grid min-w-0 flex-1 basis-52 gap-1"
	>
		{label}
		<input class="input focus-within:input-primary w-full min-w-0" name={key} value={page.url.searchParams.get(key) ?? ''} />
	</label>{/each}
	<label class="grid min-w-0 flex-1 basis-52 gap-1">
		{t('Outcome', 'Résultat')}
		<select class="select focus-within:select-primary w-full min-w-0" name="outcome" value={page.url.searchParams.get('outcome') ?? ''}>
			<option value="">{t('All', 'Tous')}</option>
			<option value="succeeded">{t('Succeeded', 'Réussi')}</option>
			<option value="denied">{t('Denied', 'Refusé')}</option>
			<option value="failed">{t('Failed', 'Échoué')}</option>
		</select>
	</label>
	<label class="grid min-w-0 flex-1 basis-52 gap-1">
		{t('From (UTC)', 'Du (UTC)')}
		<input
			class="input focus-within:input-primary w-full min-w-0"
			type="date"
			name="from"
			value={page.url.searchParams.get('from') ?? ''}
		/>
	</label>
	<label class="grid min-w-0 flex-1 basis-52 gap-1">
		{t('Through (UTC)', 'Au (UTC)')}
		<input
			class="input focus-within:input-primary w-full min-w-0"
			type="date"
			name="to"
			value={page.url.searchParams.get('to') ?? ''}
		/>
	</label>
	<button class="btn h-auto min-h-10 max-w-full py-2 btn-primary">{t('Filter', 'Filtrer')}</button>
	<a href="/activity" class="btn btn-ghost h-auto min-h-10 max-w-full py-2">{t('Clear all', 'Tout effacer')}</a>
</FilterBar>{/if}
<ListStatus
	allowed={state.allowed}
	loading={state.loading}
	error={state.error}
	empty={!state.rows.length}
	retry={state.refresh}
/>{#if state.allowed && !state.loading && !state.error && (state.rows.length || state.offset)}<div data-theme="edaya-surface" class="card card-border min-w-0 @container">
	<table class="table block w-full table-fixed @2xl:table">
		<thead class="sr-only @2xl:not-sr-only">
			<tr>
				<th class="fieldset-legend table-cell">{t('Date', 'Date')}</th>
				<th class="fieldset-legend table-cell">{t('Actor', 'Acteur')}</th>
				<th class="fieldset-legend table-cell">{t('Action', 'Action')}</th>
				<th class="fieldset-legend table-cell">{t('Outcome', 'Résultat')}</th>
				<th class="fieldset-legend table-cell">{t('Details', 'Détails')}</th>
			</tr>
		</thead>
		<tbody class="block @2xl:table-row-group">
			{#each state.rows as row (row.id)}<tr class="block py-2 @2xl:table-row">
				<RecordCell label={t('Date', 'Date')}>{timestamp(row.createdAt)}</RecordCell><RecordCell
					label={t('Actor', 'Acteur')}
				>
					{row.actorId}
				</RecordCell><RecordCell label={t('Action', 'Action')}>{row.action}</RecordCell><RecordCell
					label={t('Outcome', 'Résultat')}
				>
					<StatusBadge status={row.outcome} />
				</RecordCell><RecordCell label={t('Details', 'Détails')} actions>
					<button class="btn btn-sm h-auto min-h-8 max-w-full py-1" onclick={() => state.select(row.id)}>
						{t('View', 'Consulter')}
					</button>
				</RecordCell>
			</tr>{/each}
		</tbody>
	</table>
</div>
	<div class="flex flex-wrap justify-end gap-2">
		<button
			class="btn h-auto min-h-10 max-w-full py-2"
			disabled={!state.offset}
			onclick={() => state.paginate(-1)}
		>
			{t('Previous', 'Précédent')}
		</button>
		<button
			class="btn h-auto min-h-10 max-w-full py-2"
			disabled={state.rows.length < 25}
			onclick={() => state.paginate(1)}
		>
			{t('Next', 'Suivant')}
		</button>
	</div>{/if}
{#if state.selected}<DetailDialog title={state.selected.action} onclose={() => state.select()}>
	<dl class="grid grid-cols-1 gap-x-4 gap-y-2 sm:grid-cols-2">
		<dt class="fieldset-legend block py-0 whitespace-normal">{t('School', 'École')}</dt>
		<dd class="min-w-0">{state.selected.schoolId ?? t('Platform', 'Plateforme')}</dd>
		<dt class="fieldset-legend block py-0 whitespace-normal">{t('Resource', 'Ressource')}</dt>
		<dd class="min-w-0">{state.selected.resourceType} · {state.selected.resourceId}</dd>
		<dt class="fieldset-legend block py-0 whitespace-normal">{t('Reason', 'Motif')}</dt>
		<dd class="min-w-0">{state.selected.reason ?? '—'}</dd>
		<dt class="fieldset-legend block py-0 whitespace-normal">{t('Date', 'Date')}</dt>
		<dd class="min-w-0">{timestamp(state.selected.createdAt)}</dd>
	</dl>
</DetailDialog>{/if}
