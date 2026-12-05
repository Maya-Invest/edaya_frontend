<script lang="ts">
	import { page } from '$app/state';
	import { can } from '$lib/auth/platform-session';
	import DetailDialog from '$lib/components/DetailDialog.svelte';
	import FilterBar from '$lib/components/FilterBar.svelte';
	import ListStatus from '$lib/components/ListStatus.svelte';
	import MutationDialog from '$lib/components/MutationDialog.svelte';
	import RecordCell from '$lib/components/RecordCell.svelte';
	import SchoolPicker from '$lib/components/SchoolPicker.svelte';
	import StatusBadge from '$lib/components/StatusBadge.svelte';
	import { t, timestamp } from '$lib/ui.svelte';
	import { createIntegrationsState } from './state.svelte';

	const state = createIntegrationsState();
</script>

<header class="flex flex-wrap items-center justify-between gap-3">
	<div class="card-xl"><h1 class="card-title font-heading">{t('Integrations', 'Intégrations')}</h1></div>
	{#if state.list.allowed}<div class="flex flex-wrap gap-2">
		{#if can(state.list.admission.me, 'S2S_CLIENT_MANAGE')}<button
			class="btn h-auto min-h-10 max-w-full py-2 btn-primary"
			type="button"
			onclick={() => state.edit('create')}
		>
			{t('Create integration', 'Créer une intégration')}
		</button>{/if}
	</div>{/if}
</header>
<p>
	{t(
		'School API keys with explicit permissions. Keys appear only once after creation or rotation.',
		'Clés API d’école avec autorisations explicites. Les clés apparaissent une seule fois après création ou rotation.',
	)}
</p>
{#if state.list.allowed}<FilterBar>
	{#key page.url.search}<div class="min-w-0 flex-1 basis-60">
		<SchoolPicker value={page.url.searchParams.get('schoolId') ?? ''} />
	</div>{/key}
	<button class="btn h-auto min-h-10 max-w-full py-2 btn-primary">{t('Filter', 'Filtrer')}</button>
</FilterBar>{/if}
<ListStatus
	allowed={state.list.allowed}
	loading={state.list.loading}
	error={state.list.error}
	empty={!state.list.rows.length}
	retry={state.list.refresh}
/>
{#if state.list.allowed && !state.list.loading && !state.list.error && (state.list.rows.length || state.list.offset)}<div
	data-theme="edaya-surface" class="card card-border min-w-0 @container"
>
	<table class="table block w-full table-fixed @2xl:table">
		<thead class="sr-only @2xl:not-sr-only">
			<tr>
				<th class="fieldset-legend table-cell">{t('Integration', 'Intégration')}</th>
				<th class="fieldset-legend table-cell">{t('School', 'École')}</th>
				<th class="fieldset-legend table-cell">{t('Status', 'État')}</th>
				<th class="fieldset-legend table-cell">{t('Usage', 'Utilisation')}</th>
				<th class="fieldset-legend table-cell">{t('Actions', 'Actions')}</th>
			</tr>
		</thead>
		<tbody class="block @2xl:table-row-group">
			{#each state.list.rows as row (row.id)}<tr class="block py-2 @2xl:table-row">
				<RecordCell label={t('Integration', 'Intégration')}>
					{row.clientId}
					<small class="block">{row.keyPrefix}…</small>
				</RecordCell><RecordCell label={t('School', 'École')}>{row.schoolId}</RecordCell><RecordCell
					label={t('Status', 'État')}
				>
					<StatusBadge
						status={row.isActive ? 'active' : 'inactive'}
						label={row.isActive
							? t('Active', 'Active')
							: row.revokedAt
							? t('Revoked', 'Révoquée')
							: t('Expired', 'Expirée')}
					/>
				</RecordCell><RecordCell label={t('Usage', 'Utilisation')}>
					{row.requestCount} · {row.failureCount}
					{t('failures', 'échecs')}
				</RecordCell><RecordCell label={t('Actions', 'Actions')} actions>
					<button
						class="btn btn-sm h-auto min-h-8 max-w-full py-1"
						onclick={() => state.list.select(row.id)}
					>
						{t('View', 'Consulter')}
					</button>
					{#if can(state.list.admission.me, 'S2S_CLIENT_MANAGE') && !row.revokedAt && !row.sparkManaged}<button
						class="btn btn-sm h-auto min-h-8 max-w-full py-1"
						onclick={() => state.edit('update', row)}
					>
						{t('Edit', 'Modifier')}
					</button>
						{#if row.isActive}<button
							class="btn btn-sm h-auto min-h-8 max-w-full py-1"
							onclick={() => state.edit('rotate', row)}
						>
							{t('Rotate key', 'Renouveler la clé')}
						</button>{/if}
						<button
							class="btn btn-sm h-auto min-h-8 max-w-full py-1 btn-error btn-soft"
							onclick={() => state.edit('revoke', row)}
						>
							{t('Revoke', 'Révoquer')}
						</button>{/if}
				</RecordCell>
			</tr>{/each}
		</tbody>
	</table>
</div>
	<div class="flex flex-wrap justify-end gap-2">
		<button
			class="btn h-auto min-h-10 max-w-full py-2"
			disabled={!state.list.offset}
			onclick={() => state.list.paginate(-1)}
		>
			{t('Previous', 'Précédent')}
		</button>
		<button
			class="btn h-auto min-h-10 max-w-full py-2"
			disabled={state.list.rows.length < 25}
			onclick={() => state.list.paginate(1)}
		>
			{t('Next', 'Suivant')}
		</button>
	</div>{/if}
{#if state.list.selected}<DetailDialog
	title={state.list.selected.clientId}
	onclose={() => state.list.select()}
>
	<dl class="grid grid-cols-1 gap-x-4 gap-y-2 sm:grid-cols-2">
		<dt class="fieldset-legend block py-0 whitespace-normal">{t('School', 'École')}</dt>
		<dd class="min-w-0">{state.list.selected.schoolId}</dd>
		<dt class="fieldset-legend block py-0 whitespace-normal">{t('Access class', 'Type d’accès')}</dt>
		<dd class="min-w-0">{state.list.selected.accessClass}</dd>
		<dt class="fieldset-legend block py-0 whitespace-normal">{t('Expires', 'Expiration')}</dt>
		<dd class="min-w-0">{timestamp(state.list.selected.expiresAt, t('No expiry', 'Sans expiration'))}</dd>
		<dt class="fieldset-legend block py-0 whitespace-normal">{t('Last used', 'Dernière utilisation')}</dt>
		<dd class="min-w-0">{timestamp(state.list.selected.lastUsedAt)}</dd>
		<dt class="fieldset-legend block py-0 whitespace-normal">{t('Last failure', 'Dernier échec')}</dt>
		<dd class="min-w-0">{timestamp(state.list.selected.lastFailureAt)}</dd>
	</dl>
	<h3 class="card-title font-heading">{t('Allowed actions', 'Actions autorisées')}</h3>
	<ul class="list">
		{#each state.list.selected.actionScopes as action (action)}<li
			class="list-row flex flex-wrap gap-2 py-2"
		>
			{action}
		</li>{/each}
	</ul>
	{#if state.list.selected.sparkManaged}<p>
		{t(
			'Spark provisioning keeps its existing key handoff. Credential changes and policy controls are blocked until the Spark vault handoff and enforcement are qualified.',
			'Le provisionnement Spark conserve sa transmission de clé existante. Les changements de clé et de politique sont bloqués jusqu’à la validation du coffre de clés et de l’application des politiques par Spark.',
		)}
	</p>{/if}
</DetailDialog>{/if}
{#if state.editing && can(state.list.admission.me, 'S2S_CLIENT_MANAGE')}<MutationDialog
	title={t('Integration change', 'Modification d’intégration')}
	saving={state.mutation.saving}
	error={state.mutation.error || state.catalogError}
	onclose={state.close}
>
	<form
		class="grid gap-4 min-w-0"
		onsubmit={(event) => {
			event.preventDefault();
			void state.save();
		}}
	>
		{#if state.editing === 'create' || state.editing === 'update'}{#if state.editing === 'create'}<SchoolPicker
			required
			bind:value={state.draft.schoolId}
		/>
			<label class="flex min-w-0 flex-col gap-1">
				{t('Client name', 'Nom du client')}
				<input
					class="input focus-within:input-primary w-full min-w-0"
					required
					pattern={'[a-zA-Z0-9][a-zA-Z0-9_.-]{0,63}'}
					bind:value={state.draft.clientId}
				/>
			</label>{/if}
			<label class="flex min-w-0 flex-col gap-1">
				{t('Access class', 'Type d’accès')}
				<select
					class="select focus-within:select-primary w-full min-w-0"
					value={state.draft.accessClass}
					onchange={event => state.changeClass(event.currentTarget.value as 'read' | 'write')}
				>
					<option value="read">{t('Read', 'Lecture')}</option>
					<option value="write">{t('Read and write', 'Lecture et écriture')}</option>
				</select>
			</label>
			<label class="flex min-w-0 flex-col gap-1">
				{t('Expiration (optional, local time)', 'Expiration (facultative, heure locale)')}
				<input class="input focus-within:input-primary w-full min-w-0" type="datetime-local" bind:value={state.draft.expiresAt} />
			</label>
			<fieldset class="fieldset min-w-0">
				<legend class="fieldset-legend">{t('Allowed actions', 'Actions autorisées')}</legend>
				{#each state.scopes as entry (entry.permission)}<label class="flex items-start gap-2 py-1">
					<input
						class="checkbox checkbox-primary shrink-0"
						type="checkbox"
						value={entry.permission}
						bind:group={state.draft.actionScopes}
					/>
					{entry.permission}
				</label>{/each}
			</fieldset>{:else}<p>
			{state.editing === 'rotate'
				? t(
					'The current key stops working immediately. Update the consuming application with the new key.',
					'La clé actuelle cessera de fonctionner immédiatement. Mettez à jour l’application avec la nouvelle clé.',
				)
				: t(
					'Revocation is permanent. The integration will lose access immediately.',
					'La révocation est définitive. L’intégration perdra immédiatement son accès.',
				)}
		</p>{/if}
		{#if state.editing !== 'create'}<label class="flex min-w-0 flex-col gap-1">
			{t('Reason', 'Motif')}
			<textarea
				class="textarea focus-within:textarea-primary w-full min-h-24"
				required
				minlength="3"
				maxlength="1000"
				bind:value={state.draft.reason}></textarea>
		</label>{/if}
		<button
			class="btn h-auto min-h-10 max-w-full py-2"
			class:btn-error={state.editing === 'revoke'}
			class:btn-primary={!(state.editing === 'revoke')}
			disabled={state.mutation.saving
				|| ((state.editing === 'create' || state.editing === 'update')
					&& (!state.draft.actionScopes.length || !!state.catalogError))}
		>
			{t('Confirm', 'Confirmer')}
		</button>
	</form>
</MutationDialog>{/if}
{#if state.secret}<MutationDialog
	title={t('Save this API key', 'Conservez cette clé API')}
	onclose={state.clearSecret}
>
	<p>
		{t(
			'This key will not be shown again. Store it securely before closing.',
			'Cette clé ne sera plus affichée. Conservez-la en lieu sûr avant de fermer.',
		)}
	</p>
	<code data-sensitive class="alert alert-warning block break-all select-all">
		{state.secret}
	</code>
	<button class="btn h-auto min-h-10 max-w-full py-2 btn-primary" onclick={state.clearSecret}>
		{t('I saved the key', 'J’ai conservé la clé')}
	</button>
</MutationDialog>{/if}
