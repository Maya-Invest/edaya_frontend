<script lang="ts">
	import { resolve } from '$app/paths';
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
	import { createSupportState, readActions } from './state.svelte';

	const state = createSupportState();
	const list = $derived(state.tab === 'cases' ? state.cases : state.grants);
	function actionLabel(action: string) {
		return action === 'school.summary'
			? t('School summary', 'Résumé de l’école')
			: action === 'school.structure'
			? t('Structure counts', 'Totaux de structure')
			: t('Onboarding progress', 'Progression de la configuration');
	}
</script>

<header class="flex flex-wrap items-center justify-between gap-3">
	<div class="card-xl"><h1 class="card-title font-heading">{t('Support', 'Assistance')}</h1></div>
	{#if list.allowed}<div class="flex flex-wrap gap-2">
		<button class="btn h-auto min-h-10 max-w-full py-2" type="button" onclick={list.refresh}>
			{t('Refresh', 'Actualiser')}
		</button>
		{#if state.tab === 'cases'}{#if can(state.cases.admission.me, 'PLATFORM_SUPPORT_MANAGE')}<button
			class="btn h-auto min-h-10 max-w-full py-2 btn-primary"
			type="button"
			onclick={() => state.edit('create')}
		>
			{t('Open case', 'Ouvrir un dossier')}
		</button>{/if}{/if}
	</div>{/if}
</header>
<p>
	{t(
		'Track cases and replies. Temporary school reads require the owner’s consent for this operator, case and school.',
		'Suivez les dossiers et les réponses. La lecture temporaire nécessite le consentement du propriétaire pour cet opérateur, ce dossier et cette école.',
	)}
</p>
<nav class="flex gap-2 w-fit max-w-full flex-wrap" aria-label={t('Support views', 'Vues de l’assistance')}>
	<a
		class="btn h-auto min-h-10 max-w-full whitespace-normal py-2"
		class:btn-primary={state.tab === 'cases'}
		href={resolve('/support')}
		aria-current={state.tab === 'cases' ? 'page' : undefined}
	>
		{t('Cases', 'Dossiers')}
	</a>
	<a
		class="btn h-auto min-h-10 max-w-full whitespace-normal py-2"
		class:btn-primary={state.tab === 'access'}
		href={`${resolve('/support')}?tab=access`}
		aria-current={state.tab === 'access' ? 'page' : undefined}
	>
		{t('Temporary access', 'Accès temporaire')}
	</a>
</nav>

{#if state.tab === 'cases' && list.allowed}<FilterBar>
	<label class="flex items-start gap-2 py-1">
		<input
			class="checkbox checkbox-primary shrink-0"
			type="checkbox"
			name="unresolved"
			value="true"
			checked={page.url.searchParams.get('unresolved') === 'true'}
		/>
		{t('Unresolved only', 'Non résolus seulement')}
	</label>
	<label class="grid min-w-0 flex-1 basis-52 gap-1">
		{t('Search cases', 'Rechercher les dossiers')}
		<input class="input focus-within:input-primary w-full min-w-0" name="q" value={state.cases.search} />
	</label>
	<button class="btn h-auto min-h-10 max-w-full py-2 btn-primary">{t('Search', 'Rechercher')}</button>
</FilterBar>{/if}
<ListStatus
	allowed={list.allowed}
	loading={list.loading}
	error={list.error}
	empty={!list.rows.length}
	retry={list.refresh}
/>{#if list.allowed && !list.loading && !list.error && (list.rows.length || list.offset)}<div
	data-theme="edaya-surface" class="card card-border min-w-0 @container"
>
	<table class="table block w-full table-fixed @2xl:table">
		{#if state.tab === 'cases'}<thead class="sr-only @2xl:not-sr-only">
			<tr>
				<th class="fieldset-legend table-cell">{t('Case', 'Dossier')}</th>
				<th class="fieldset-legend table-cell">{t('School', 'École')}</th>
				<th class="fieldset-legend table-cell">{t('Status / priority', 'État / priorité')}</th>
				<th class="fieldset-legend table-cell">{t('Actions', 'Actions')}</th>
			</tr>
		</thead>
			<tbody class="block @2xl:table-row-group">
				{#each state.cases.rows as row (row.id)}<tr class="block py-2 @2xl:table-row">
					<RecordCell label={t('Case', 'Dossier')}>{row.subject}</RecordCell><RecordCell
						label={t('School', 'École')}
					>
						{row.schoolId}
					</RecordCell><RecordCell label={t('Status / priority', 'État / priorité')}>
						<StatusBadge status={row.status} /> · <StatusBadge status={row.priority} />
					</RecordCell><RecordCell label={t('Actions', 'Actions')} actions>
						<button
							class="btn btn-sm h-auto min-h-8 max-w-full py-1"
							onclick={() => state.cases.select(row.id)}
						>
							{t('View', 'Consulter')}
						</button>
						{#if can(state.cases.admission.me, 'PLATFORM_SUPPORT_MANAGE')}<button
							class="btn btn-sm h-auto min-h-8 max-w-full py-1"
							onclick={() => state.edit('update', row)}
						>
							{t('Edit', 'Modifier')}
						</button>
							<button
								class="btn btn-sm h-auto min-h-8 max-w-full py-1"
								onclick={() => state.edit('reply', row)}
							>
								{t('Reply / note', 'Réponse / note')}
							</button>{/if}{#if can(state.cases.admission.me, 'PLATFORM_SUPPORT_ACCESS') && !['resolved', 'closed'].includes(row.status)}<button
							class="btn btn-sm h-auto min-h-8 max-w-full py-1"
							onclick={() => state.edit('request', row)}
						>
							{t('Request access', 'Demander un accès')}
						</button>{/if}
					</RecordCell>
				</tr>{/each}
			</tbody>{:else}<thead class="sr-only @2xl:not-sr-only">
			<tr>
				<th class="fieldset-legend table-cell">{t('Case / school', 'Dossier / école')}</th>
				<th class="fieldset-legend table-cell">{t('Operator', 'Opérateur')}</th>
				<th class="fieldset-legend table-cell">{t('Status / expiry', 'État / expiration')}</th>
				<th class="fieldset-legend table-cell">{t('Actions', 'Actions')}</th>
			</tr>
		</thead>
			<tbody class="block @2xl:table-row-group">
				{#each state.grants.rows as row (row.id)}<tr class="block py-2 @2xl:table-row">
					<RecordCell label={t('Case / school', 'Dossier / école')}>
						{row.caseId}
						<small class="block">{row.schoolId}</small>
					</RecordCell><RecordCell label={t('Operator', 'Opérateur')}>
						{row.operatorId}
					</RecordCell><RecordCell label={t('Status / expiry', 'État / expiration')}>
						<StatusBadge status={row.status} />
						<small class="block">{timestamp(row.expiresAt)}</small>
					</RecordCell><RecordCell label={t('Actions', 'Actions')} actions>
						{#if row.operatorId === state.cases.admission.me?.actorId && can(state.cases.admission.me, 'PLATFORM_SUPPORT_ACCESS')}{#if row.status === 'approved' && Date.parse(row.expiresAt) > Date.now()}{#each row.actions as action (action)}<button
							class="btn btn-sm h-auto min-h-8 max-w-full py-1"
							disabled={state.reading}
							onclick={() => state.read(row, action)}
						>
							{actionLabel(action)}
						</button>{/each}{/if}{#if row.status !== 'revoked'}<button
							class="btn btn-sm h-auto min-h-8 max-w-full py-1 btn-error btn-soft"
							onclick={() => state.edit('revoke', undefined, row)}
						>
							{t('Revoke', 'Révoquer')}
						</button>{/if}{/if}
					</RecordCell>
				</tr>{/each}
			</tbody>{/if}
	</table>
</div>
	<div class="flex flex-wrap justify-end gap-2">
		<button
			class="btn h-auto min-h-10 max-w-full py-2"
			disabled={!list.offset}
			onclick={() => list.paginate(-1)}
		>
			{t('Previous', 'Précédent')}
		</button>
		<button
			class="btn h-auto min-h-10 max-w-full py-2"
			disabled={list.rows.length < 25}
			onclick={() => list.paginate(1)}
		>
			{t('Next', 'Suivant')}
		</button>
	</div>{/if}
{#if state.readError}<p class="alert alert-error alert-soft" role="alert">{state.readError}</p>{/if}
{#if state.cases.selected && state.tab === 'cases'}<DetailDialog
	title={state.cases.selected.subject}
	onclose={() => state.cases.select()}
>
	<p>{state.cases.selected.description}</p>
	<dl class="grid grid-cols-1 gap-x-4 gap-y-2 sm:grid-cols-2">
		<dt class="fieldset-legend block py-0 whitespace-normal">{t('Assignee', 'Responsable')}</dt>
		<dd class="min-w-0">{state.cases.selected.assigneeId ?? t('Unassigned', 'Non attribué')}</dd>
		<dt class="fieldset-legend block py-0 whitespace-normal">
			{t('Last updated', 'Dernière modification')}
		</dt>
		<dd class="min-w-0">{timestamp(state.cases.selected.updatedAt)}</dd>
	</dl>
	{#each state.cases.selected.replies as reply (reply.id)}<article
		data-theme="edaya-surface" class="card card-border min-w-0 gap-3 p-4 sm:p-5"
	>
		<strong>
			{reply.internal
				? t('Internal note', 'Note interne')
				: t('School reply', 'Réponse partagée avec l’école')}
		</strong>
		<small class="block">{reply.authorId} · {timestamp(reply.createdAt)}</small>
		<p class="whitespace-pre-line">{reply.text}</p>
	</article>{/each}
</DetailDialog>{/if}
{#if state.projection}<DetailDialog
	title={actionLabel(state.projection.action)}
	onclose={state.clearProjection}
>
	<p>
		{t(
			'This read was authorized and audited. Reopen to fetch current data.',
			'Cette lecture a été autorisée et auditée. Rouvrez pour actualiser les données.',
		)}
	</p>
	<dl class="grid grid-cols-1 gap-x-4 gap-y-2 sm:grid-cols-2">
		{#if state.projection.summary}<dt class="fieldset-legend block py-0 whitespace-normal">
			{t('School', 'École')}
		</dt>
			<dd class="min-w-0">{state.projection.summary.name}</dd>
			<dt class="fieldset-legend block py-0 whitespace-normal">{t('Location', 'Lieu')}</dt>
			<dd class="min-w-0">
				{state.projection.summary.city ?? '—'} · {state.projection.summary.country ?? '—'}
			</dd>{/if}{#if state.projection.structure}<dt class="fieldset-legend block py-0 whitespace-normal">
			{t('Academic years', 'Années scolaires')}
		</dt>
			<dd class="min-w-0">{state.projection.structure.academicYears}</dd>
			<dt class="fieldset-legend block py-0 whitespace-normal">{t('Grade levels', 'Niveaux')}</dt>
			<dd class="min-w-0">{state.projection.structure.gradeLevels}</dd>
			<dt class="fieldset-legend block py-0 whitespace-normal">{t('Classes', 'Classes')}</dt>
			<dd class="min-w-0">
				{state.projection.structure.classGroups}
			</dd>{/if}{#if state.projection.onboarding}<dt class="fieldset-legend block py-0 whitespace-normal">
			{t('Completed', 'Terminée')}
		</dt>
			<dd class="min-w-0">{state.projection.onboarding.completed ? t('Yes', 'Oui') : t('No', 'Non')}</dd>
			<dt class="fieldset-legend block py-0 whitespace-normal">{t('Step', 'Étape')}</dt>
			<dd class="min-w-0">{state.projection.onboarding.step}</dd>{/if}
	</dl>
</DetailDialog>{/if}
{#if state.editing}<MutationDialog
	title={t('Support action', 'Action d’assistance')}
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
		{#if state.editing === 'create'}<SchoolPicker required bind:value={state.draft.schoolId} />
			<label class="flex min-w-0 flex-col gap-1">
				{t('Subject', 'Objet')}
				<input
					class="input focus-within:input-primary w-full min-w-0"
					required
					minlength="3"
					maxlength="200"
					bind:value={state.draft.subject}
				/>
			</label>
			<label class="flex min-w-0 flex-col gap-1">
				{t('Description', 'Description')}
				<textarea
					class="textarea focus-within:textarea-primary w-full min-h-24"
					required
					minlength="3"
					maxlength="5000"
					bind:value={state.draft.description}></textarea>
			</label>
		{:else if state.editing === 'update'}<label class="flex min-w-0 flex-col gap-1">
			{t('Assignee operator ID (optional)', 'Identifiant de l’opérateur responsable (facultatif)')}
			<input class="input focus-within:input-primary w-full min-w-0" bind:value={state.draft.assigneeId} />
		</label>
			<label class="flex min-w-0 flex-col gap-1">
				{t('Status', 'État')}
				<select class="select focus-within:select-primary w-full min-w-0" bind:value={state.draft.status}>
					<option value="open">{t('Open', 'Ouvert')}</option>
					<option value="in-progress">{t('In progress', 'En cours')}</option>
					<option value="waiting-for-school">{t('Waiting for school', 'En attente de l’école')}</option>
					<option value="resolved">{t('Resolved', 'Résolu')}</option>
					<option value="closed">{t('Closed', 'Fermé')}</option>
				</select>
			</label>
			<label class="flex min-w-0 flex-col gap-1">
				{t('Priority', 'Priorité')}
				<select class="select focus-within:select-primary w-full min-w-0" bind:value={state.draft.priority}>
					<option value="normal">{t('Normal', 'Normale')}</option>
					<option value="high">{t('High', 'Élevée')}</option>
					<option value="urgent">{t('Urgent', 'Urgente')}</option>
				</select>
			</label>
		{:else if state.editing === 'reply'}<label class="flex min-w-0 flex-col gap-1">
			{t('Message', 'Message')}
			<textarea
				class="textarea focus-within:textarea-primary w-full min-h-24"
				required
				maxlength="5000"
				bind:value={state.draft.text}></textarea>
		</label>
			<label class="flex items-start gap-2 py-1">
				<input
					class="checkbox checkbox-primary shrink-0"
					type="checkbox"
					bind:checked={state.draft.internal}
				/>
				{t('Internal note (hidden from the school)', 'Note interne (invisible pour l’école)')}
			</label>
		{:else if state.editing === 'request'}<p>
			{t(
				'The current school owner must approve. Access expires at the requested deadline, even if consent is delayed.',
				'Le propriétaire actuel doit approuver. L’accès expire à l’échéance demandée, même si le consentement tarde.',
			)}
		</p>
			<label class="flex min-w-0 flex-col gap-1">
				{t('Minutes (maximum 60)', 'Minutes (maximum 60)')}
				<input
					class="input focus-within:input-primary w-full min-w-0"
					type="number"
					min="1"
					max="60"
					required
					bind:value={state.draft.minutes}
				/>
			</label>
			<fieldset class="fieldset min-w-0">
				<legend class="fieldset-legend">{t('Read permissions', 'Autorisations de lecture')}</legend>
				{#each readActions as action (action)}<label class="flex items-start gap-2 py-1">
					<input
						class="checkbox checkbox-primary shrink-0"
						type="checkbox"
						value={action}
						bind:group={state.draft.actions}
					/>
					{actionLabel(action)}
				</label>{/each}
			</fieldset>
		{:else}<p>
			{t('End this temporary access immediately?', 'Terminer immédiatement cet accès temporaire ?')}
		</p>{/if}
		<button
			class="btn h-auto min-h-10 max-w-full py-2"
			class:btn-error={state.editing === 'revoke'}
			class:btn-primary={!(state.editing === 'revoke')}
			disabled={state.mutation.saving || (state.editing === 'request' && !state.draft.actions.length)}
		>
			{t('Confirm', 'Confirmer')}
		</button>
	</form>
</MutationDialog>{/if}
