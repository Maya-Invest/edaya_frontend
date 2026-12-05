<script lang="ts">
	import { resolve } from '$app/paths';
	import { page } from '$app/state';
	import { can } from '$lib/auth/platform-session';
	import DetailDialog from '$lib/components/DetailDialog.svelte';
	import ListStatus from '$lib/components/ListStatus.svelte';
	import MutationDialog from '$lib/components/MutationDialog.svelte';
	import RecordCell from '$lib/components/RecordCell.svelte';
	import StatusBadge from '$lib/components/StatusBadge.svelte';
	import { statusLabel } from '$lib/config/status-labels';
	import { t, timestamp } from '$lib/ui.svelte';
	import ActivityFilters from './ActivityFilters.svelte';
	import { createDiagnosticsState } from './diagnostics.svelte';
	import NotificationDeliveries from './NotificationDeliveries.svelte';

	const state = createDiagnosticsState();
	const tab = $derived(
		page.url.searchParams.get('tab') ?? (can(state.jobs.admission.me, 'PLATFORM_NOTIFICATION_LOG_READ')
			? 'notifications'
			: can(state.jobs.admission.me, 'PLATFORM_OPERATIONS_READ')
			? 'jobs'
			: 'accounts'),
	);
</script>

<div class="card-xl"><h1 class="card-title font-heading">{t('School Activities', 'Activités des écoles')}</h1></div>
<nav
	class="flex gap-2 w-fit max-w-full flex-wrap"
	aria-label={t('Operations views', 'Vues des opérations')}
>
	{#if can(state.jobs.admission.me, 'PLATFORM_NOTIFICATION_LOG_READ')}<a
		class="btn h-auto min-h-10 max-w-full whitespace-normal py-2"
		class:btn-primary={tab === 'notifications'}
		href={`${resolve('/operations')}?tab=notifications`}
		aria-current={tab === 'notifications' ? 'page' : undefined}
	>
		{t('Notifications', 'Notifications')}
	</a>{/if}{#if can(state.jobs.admission.me, 'PLATFORM_OPERATIONS_READ')}<a
		class="btn h-auto min-h-10 max-w-full whitespace-normal py-2"
		class:btn-primary={tab === 'jobs'}
		href={`${resolve('/operations')}?tab=jobs`}
		aria-current={tab === 'jobs' ? 'page' : undefined}
	>
		{t('Background work', 'Tâches en arrière-plan')}
	</a>{/if}{#if can(state.jobs.admission.me, 'PLATFORM_ACCOUNT_READ')}<a
		class="btn h-auto min-h-10 max-w-full whitespace-normal py-2"
		class:btn-primary={tab === 'accounts'}
		href={`${resolve('/operations')}?tab=accounts`}
		aria-current={tab === 'accounts' ? 'page' : undefined}
	>
		{t('Accounts · platform-wide', 'Comptes · plateforme entière')}
	</a>{/if}
</nav>
{#if tab === 'notifications'}<NotificationDeliveries />{:else if tab === 'jobs' && state.jobs.allowed}<p>
	{t(
		'Sanitized job status. Only explicitly supported operations can be retried.',
		'État des tâches sans données sensibles. Seules les opérations prévues peuvent être relancées.',
	)}
</p>
	<ActivityFilters tab="jobs" refresh={state.jobs.refresh} /><ListStatus
		allowed={state.jobs.allowed}
		loading={state.jobs.loading}
		error={state.jobs.error}
		empty={!state.jobs.rows.length}
		retry={state.jobs.refresh}
	/>{#if state.jobs.allowed && !state.jobs.loading && !state.jobs.error && (state.jobs.rows.length || state.jobs.offset)}<div
		data-theme="edaya-surface" class="card card-border min-w-0 @container"
	>
		<table class="table block w-full table-fixed @2xl:table">
			<thead class="sr-only @2xl:not-sr-only">
				<tr>
					<th class="fieldset-legend table-cell">{t('Kind', 'Type')}</th>
					<th class="fieldset-legend table-cell">{t('School', 'École')}</th>
					<th class="fieldset-legend table-cell">{t('Status', 'État')}</th>
					<th class="fieldset-legend table-cell">{t('Attempts', 'Tentatives')}</th>
					<th class="fieldset-legend table-cell">{t('Actions', 'Actions')}</th>
				</tr>
			</thead>
			<tbody class="block @2xl:table-row-group">
				{#each state.jobs.rows as row (row.id)}<tr class="block py-2 @2xl:table-row">
					<RecordCell label={t('Kind', 'Type')}>{row.kind}</RecordCell><RecordCell
						label={t('School', 'École')}
					>
						{row.schoolId ?? '—'}
					</RecordCell><RecordCell label={t('Status', 'État')}>
						<StatusBadge status={row.status} />
					</RecordCell><RecordCell label={t('Attempts', 'Tentatives')}>
						{row.attempts}
					</RecordCell><RecordCell label={t('Actions', 'Actions')} actions>
						<button
							class="btn btn-sm h-auto min-h-8 max-w-full py-1"
							onclick={() => state.jobs.select(row.id)}
						>
							{t('View', 'Consulter')}
						</button>
						{#if row.retryable && can(state.jobs.admission.me, 'PLATFORM_OPERATIONS_RETRY')}<button
							class="btn btn-sm h-auto min-h-8 max-w-full py-1"
							onclick={() => state.retry(row)}
						>
							{t('Retry', 'Relancer')}
						</button>{/if}
					</RecordCell>
				</tr>{/each}
			</tbody>
		</table>
	</div>
		<div class="flex flex-wrap justify-end gap-2">
			<button
				class="btn h-auto min-h-10 max-w-full py-2"
				disabled={!state.jobs.offset}
				onclick={() => state.jobs.paginate(-1)}
			>
				{t('Previous', 'Précédent')}
			</button>
			<button
				class="btn h-auto min-h-10 max-w-full py-2"
				disabled={state.jobs.rows.length < 25}
				onclick={() => state.jobs.paginate(1)}
			>
				{t('Next', 'Suivant')}
			</button>
		</div>{/if}
{:else if tab === 'accounts' && can(state.jobs.admission.me, 'PLATFORM_ACCOUNT_READ')}<p>
	{t(
		'Account inspections are audited. Session revocation affects this account across all schools.',
		'Les consultations sont auditées. La révocation des sessions concerne ce compte dans toutes les écoles.',
	)}
</p>
	<form
		data-theme="edaya-surface" class="card card-border flex-row flex-wrap items-end gap-3 p-4"
		onsubmit={(event) => {
			event.preventDefault();
			void state.inspect();
		}}
	>
		<label class="flex min-w-0 flex-col gap-1">
			{t('Verified account email', 'Courriel vérifié du compte')}
			<input class="input focus-within:input-primary w-full min-w-0" type="email" required bind:value={state.email} />
		</label>
		<button class="btn h-auto min-h-10 max-w-full py-2 btn-primary" disabled={state.inspection.saving}>
			{t('Inspect', 'Consulter')}
		</button>
	</form>
	{#if state.inspection.error}<p role="alert" class="alert alert-error alert-soft">
		{state.inspection.error}
	</p>{/if}{#if state.account === null}<p role="status" class="alert alert-soft">
		{t('No account found.', 'Aucun compte trouvé.')}
	</p>{:else if state.account}<section data-theme="edaya-surface" class="card card-border min-w-0 gap-3 p-4 sm:p-5">
		<h2 class="card-title font-heading">{state.account.email}</h2>
		<dl class="grid grid-cols-1 gap-x-4 gap-y-2 sm:grid-cols-2">
			<dt class="fieldset-legend block py-0 whitespace-normal">{t('Status', 'État')}</dt>
			<dd class="min-w-0">{statusLabel(state.account.status)}</dd>
			<dt class="fieldset-legend block py-0 whitespace-normal">
				{t('Authenticator enabled', 'Authentificateur activé')}
			</dt>
			<dd class="min-w-0">{state.account.totpEnabled ? t('Yes', 'Oui') : t('No', 'Non')}</dd>
			<dt class="fieldset-legend block py-0 whitespace-normal">
				{t('Active sessions', 'Sessions actives')}
			</dt>
			<dd class="min-w-0">{state.account.activeSessions}</dd>
			<dt class="fieldset-legend block py-0 whitespace-normal">
				{t('Verified identifiers', 'Identifiants vérifiés')}
			</dt>
			<dd class="min-w-0">{state.account.identifiers.map(item => item.value).join(', ')}</dd>
			<dt class="fieldset-legend block py-0 whitespace-normal">{t('Linked schools', 'Écoles liées')}</dt>
			<dd class="min-w-0">{state.account.linkedSchoolIds.join(', ') || '—'}</dd>
		</dl>
		{#if can(state.jobs.admission.me, 'PLATFORM_ACCOUNT_SESSIONS_REVOKE')}<button
			class="btn h-auto min-h-10 max-w-full py-2"
			onclick={state.revoke}
		>
			{t('Revoke all sessions', 'Révoquer toutes les sessions')}
		</button>{/if}{#if state.mutation.succeeded}<p role="status" class="alert alert-soft">
			{state.projectionPending
				? t(
					'Sessions revoked. Audit synchronization is pending.',
					'Sessions révoquées. Synchronisation de l’audit en attente.',
				)
				: t('Sessions revoked and audited.', 'Sessions révoquées et auditées.')}
		</p>{/if}
	</section>{/if}
{:else}<p role="status" class="alert alert-soft">
	{t('You do not have access to this view.', 'Vous n’avez pas accès à cette vue.')}
</p>{/if}
{#if state.jobs.selected && tab === 'jobs'}<DetailDialog
	title={state.jobs.selected.kind}
	onclose={() => state.jobs.select()}
>
	<dl class="grid grid-cols-1 gap-x-4 gap-y-2 sm:grid-cols-2">
		<dt class="fieldset-legend block py-0 whitespace-normal">{t('Status', 'État')}</dt>
		<dd class="min-w-0">{statusLabel(state.jobs.selected.status)}</dd>
		<dt class="fieldset-legend block py-0 whitespace-normal">{t('Failure code', 'Code d’échec')}</dt>
		<dd class="min-w-0">{state.jobs.selected.failureCode ?? '—'}</dd>
		<dt class="fieldset-legend block py-0 whitespace-normal">
			{t('Last updated', 'Dernière modification')}
		</dt>
		<dd class="min-w-0">{timestamp(state.jobs.selected.updatedAt)}</dd>
	</dl>
</DetailDialog>{/if}
{#if state.target || state.revoking}<MutationDialog
	title={state.target
		? t('Retry operation', 'Relancer l’opération')
		: t('Revoke account sessions', 'Révoquer les sessions du compte')}
	saving={state.mutation.saving}
	error={state.mutation.error}
	onclose={state.close}
>
	<form
		class="grid gap-4 min-w-0"
		onsubmit={(event) => {
			event.preventDefault();
			void state.confirm();
		}}
	>
		<p>
			{state.target
				? t(
					'The operation will be queued again if it remains eligible.',
					'L’opération sera remise en file si elle reste admissible.',
				)
				: t(
					'All devices will need to sign in again. This includes access to every linked school.',
					'Tous les appareils devront se reconnecter, pour toutes les écoles liées.',
				)}
		</p>
		<label class="flex min-w-0 flex-col gap-1">
			{t('Reason', 'Motif')}
			<textarea
				class="textarea focus-within:textarea-primary w-full min-h-24"
				required
				minlength="3"
				maxlength="1000"
				bind:value={state.reason}></textarea>
		</label>
		<button
			class="btn h-auto min-h-10 max-w-full py-2"
			class:btn-error={state.revoking}
			class:btn-primary={!state.revoking}
			disabled={state.mutation.saving}
		>
			{t('Confirm', 'Confirmer')}
		</button>
	</form>
</MutationDialog>{/if}
