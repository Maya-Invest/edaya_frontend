<script lang="ts">
	import { page } from '$app/state';
	import { can } from '$lib/auth/platform-session';
	import DetailDialog from '$lib/components/DetailDialog.svelte';
	import FilterBar from '$lib/components/FilterBar.svelte';
	import MutationDialog from '$lib/components/MutationDialog.svelte';
	import RecordCell from '$lib/components/RecordCell.svelte';
	import StatusBadge from '$lib/components/StatusBadge.svelte';
	import { permissionLabel } from '$lib/config/permission-labels';
	import { t, timestamp } from '$lib/ui.svelte';
	import { createUsersState } from './state.svelte';

	const state = createUsersState();
</script>

<header class="flex flex-wrap items-center justify-between gap-3">
	<div class="card-xl"><h1 class="card-title font-heading">{t('Operators', 'Opérateurs')}</h1></div>
	{#if can(state.admission.me, 'PLATFORM_USER_READ') && can(state.admission.me, 'PLATFORM_USER_MANAGE')}<button
		class="btn h-auto min-h-10 max-w-full py-2 btn-primary"
		onclick={() => state.edit()}
	>
		{t('Add operator', 'Ajouter un opérateur')}
	</button>{/if}
</header>
{#if !can(state.admission.me, 'PLATFORM_USER_READ')}<p role="status" class="alert alert-soft">
	{t(
		'You do not have permission to view operators.',
		'Vous n’avez pas l’autorisation de consulter les opérateurs.',
	)}
</p>
{:else}
	<FilterBar>
		<label class="grid min-w-0 flex-1 basis-52 gap-1">
			{t('Search by email', 'Rechercher par courriel')}
			<input class="input focus-within:input-primary w-full min-w-0" name="q" value={state.search} type="search" />
		</label>
		<button class="btn h-auto min-h-10 max-w-full py-2 btn-primary">{t('Search', 'Rechercher')}</button>
		<button class="btn h-auto min-h-10 max-w-full py-2" type="button" onclick={() => state.revision++}>
			{t('Refresh', 'Actualiser')}
		</button>
	</FilterBar>
	{#if state.loading}<p role="status" class="alert alert-soft">
		{t('Loading operators…', 'Chargement des opérateurs…')}
	</p>
	{:else if state.error}<p role="alert" class="alert alert-error alert-soft">{state.error}</p>
		<button class="btn h-auto min-h-10 max-w-full py-2" onclick={() => state.revision++}>
			{t('Retry', 'Réessayer')}
		</button>
	{:else if !state.filtered.length}<p role="status" class="alert alert-soft">
		{t('No operators match your search.', 'Aucun opérateur ne correspond à votre recherche.')}
	</p>
	{:else}<div
		data-theme="edaya-surface" class="card card-border min-w-0 @container"
		role="region"
		aria-label={t('Operators table', 'Tableau des opérateurs')}
	>
		<table class="table block w-full table-fixed @2xl:table">
			<thead class="sr-only @2xl:not-sr-only">
				<tr>
					<th class="fieldset-legend table-cell">{t('Email', 'Courriel')}</th>
					<th class="fieldset-legend table-cell">{t('Status', 'État')}</th>
					<th class="fieldset-legend table-cell">{t('Permissions', 'Autorisations')}</th>
					<th class="fieldset-legend table-cell">{t('Details', 'Détails')}</th>
				</tr>
			</thead>
			<tbody class="block @2xl:table-row-group">
				{#each state.filtered as row (row.id)}<tr class="block py-2 @2xl:table-row">
					<RecordCell label={t('Email', 'Courriel')}>{row.email}</RecordCell><RecordCell
						label={t('Status', 'État')}
					>
						<StatusBadge
							status={row.isActive ? 'active' : 'inactive'}
							label={row.isActive ? t('Active', 'Actif') : t('Inactive', 'Inactif')}
						/>
					</RecordCell><RecordCell label={t('Permissions', 'Autorisations')}>
						{row.permissions.length}
					</RecordCell><RecordCell label={t('Details', 'Détails')} actions>
						<button
							class="btn btn-sm h-auto min-h-8 max-w-full py-1"
							onclick={() => state.select(row.id)}
							aria-label={`${t('View', 'Consulter')} ${row.email}`}
						>
							{t('View', 'Consulter')}
						</button>
						{#if can(state.admission.me, 'PLATFORM_USER_MANAGE') && row.id !== state.admission.me?.actorId}<button
							class="btn btn-sm h-auto min-h-8 max-w-full py-1"
							onclick={() => state.edit(row)}
						>
							{t('Edit access', 'Modifier l’accès')}
						</button>{/if}
					</RecordCell>
				</tr>{/each}
			</tbody>
		</table>
	</div>{/if}
	{#if state.selected}<DetailDialog title={state.selected.email} onclose={() => state.select()}>
		<dl class="grid grid-cols-1 gap-x-4 gap-y-2 sm:grid-cols-2">
			<dt class="fieldset-legend block py-0 whitespace-normal">{t('Status', 'État')}</dt>
			<dd class="min-w-0">{state.selected.isActive ? t('Active', 'Actif') : t('Inactive', 'Inactif')}</dd>
			<dt class="fieldset-legend block py-0 whitespace-normal">{t('Created', 'Création')}</dt>
			<dd class="min-w-0">{timestamp(state.selected.createdAt)}</dd>
			<dt class="fieldset-legend block py-0 whitespace-normal">
				{t('Last updated', 'Dernière modification')}
			</dt>
			<dd class="min-w-0">{timestamp(state.selected.updatedAt)}</dd>
		</dl>
		<h2 class="card-title font-heading">{t('Permissions', 'Autorisations')}</h2>
		<ul class="list">
			{#each state.selected.permissions as permission (permission)}<li
				class="list-row flex flex-wrap gap-2 py-2"
			>
				{permissionLabel(permission)}
			</li>{/each}
		</ul>
	</DetailDialog>{/if}
	{#if !state.loading && !state.error && page.url.searchParams.has('operator') && !state.selected}<p
		role="status"
		class="alert alert-soft"
	>
		{t('This operator is no longer available.', 'Cet opérateur n’est plus disponible.')}
	</p>{/if}
{/if}

{#if state.editing && can(state.admission.me, 'PLATFORM_USER_MANAGE')}<MutationDialog
	title={t('Operator access', 'Accès opérateur')}
	saving={state.mutation.saving}
	error={state.mutation.error}
	onclose={state.close}
>
	<form
		class="grid gap-4 min-w-0"
		onsubmit={(event) => {
			event.preventDefault();
			void state.save();
		}}
	>
		<label class="flex min-w-0 flex-col gap-1">
			{t('Verified account email', 'Courriel du compte vérifié')}
			<input
				class="input focus-within:input-primary w-full min-w-0"
				type="email"
				required
				readonly={!!state.draft.id}
				bind:value={state.draft.email}
			/>
		</label>
		<small class="block">
			{t(
				'An existing account is required. You can grant only your own permissions.',
				'Un compte existant est requis. Vous pouvez déléguer uniquement vos propres autorisations.',
			)}
		</small>
		<fieldset class="fieldset min-w-0">
			<legend class="fieldset-legend">{t('Permissions', 'Autorisations')}</legend>
			{#each state.admission.me?.permissions ?? [] as permission (permission)}<label
				class="flex items-start gap-2 py-1"
			>
				<input
					class="checkbox checkbox-primary shrink-0"
					type="checkbox"
					value={permission}
					bind:group={state.draft.permissions}
				/>
				{permissionLabel(permission)}
			</label>{/each}
		</fieldset>
		{#if state.draft.id}<label class="flex items-start gap-2 py-1">
			<input
				class="checkbox checkbox-primary shrink-0"
				type="checkbox"
				bind:checked={state.draft.active}
			/>
			{t('Active operator', 'Opérateur actif')}
		</label>
			<label class="flex min-w-0 flex-col gap-1">
				{t('Reason', 'Motif')}
				<textarea
					class="textarea focus-within:textarea-primary w-full min-h-24"
					required
					minlength="3"
					maxlength="1000"
					bind:value={state.draft.reason}></textarea>
			</label>{/if}
		<button
			class="btn h-auto min-h-10 max-w-full py-2 btn-primary"
			disabled={state.mutation.saving || !state.draft.permissions.length}
		>
			{t('Save access', 'Enregistrer l’accès')}
		</button>
	</form>
</MutationDialog>{/if}
