<script lang="ts">
	import { can } from '$lib/auth/platform-session';
	import DetailDialog from '$lib/components/DetailDialog.svelte';
	import RecordCell from '$lib/components/RecordCell.svelte';
	import StatusBadge from '$lib/components/StatusBadge.svelte';
	import { statusLabel } from '$lib/config/status-labels';
	import { t, timestamp } from '$lib/ui.svelte';
	import ActivityFilters from './ActivityFilters.svelte';
	import { createOperationsState } from './state.svelte';

	const state = createOperationsState();
</script>

<p>
	{t(
		'Notification delivery history. Recipient contacts remain masked; inspections are audited.',
		'Historique des envois. Les coordonnées restent masquées ; les consultations sont auditées.',
	)}
</p>
{#if !can(state.admission.me, 'PLATFORM_NOTIFICATION_LOG_READ')}<p role="status" class="alert alert-soft">
	{t('You do not have access to delivery diagnostics.', 'Vous n’avez pas accès au diagnostic des envois.')}
</p>
{:else}
	<ActivityFilters tab="notifications" refresh={() => state.revision++} />
	{#if state.loading}<p role="status" class="alert alert-soft">
		{t('Loading deliveries…', 'Chargement des envois…')}
	</p>{:else if state.error}<p role="alert" class="alert alert-error alert-soft">{state.error}</p>
		<button class="btn h-auto min-h-10 max-w-full py-2" onclick={() => state.revision++}>
			{t('Retry', 'Réessayer')}
		</button>{:else if !state.result?.items.length}<p role="status" class="alert alert-soft">
		{t('No deliveries found.', 'Aucun envoi trouvé.')}
	</p>{:else}
		<div
			data-theme="edaya-surface" class="card card-border min-w-0 @container"
			role="region"
			aria-label={t('Notification deliveries', 'Envois de notifications')}
		>
			<table class="table block w-full table-fixed @2xl:table">
				<thead class="sr-only @2xl:not-sr-only">
					<tr>
						<th class="fieldset-legend table-cell">{t('Notification', 'Notification')}</th>
						<th class="fieldset-legend table-cell">{t('School', 'École')}</th>
						<th class="fieldset-legend table-cell">{t('Status', 'État')}</th>
						<th class="fieldset-legend table-cell">{t('Channels', 'Canaux')}</th>
						<th class="fieldset-legend table-cell">{t('Details', 'Détails')}</th>
					</tr>
				</thead>
				<tbody class="block @2xl:table-row-group">
					{#each state.result.items as row (row.id)}<tr class="block py-2 @2xl:table-row">
						<RecordCell label={t('Notification', 'Notification')}>
							{row.title}
							<small class="block">{timestamp(row.createdAt)}</small>
						</RecordCell><RecordCell label={t('School', 'École')}>{row.schoolId}</RecordCell><RecordCell
							label={t('Status', 'État')}
						>
							<StatusBadge status={row.status} />
						</RecordCell><RecordCell label={t('Channels', 'Canaux')}>
							{row.channels
								.map(channel => `${statusLabel(channel.channel)} · ${statusLabel(channel.confirmation)}`)
								.join(', ') || '—'}
						</RecordCell><RecordCell label={t('Details', 'Détails')} actions>
							<button
								class="btn btn-sm h-auto min-h-8 max-w-full py-1 btn-primary"
								onclick={() => state.navigate('delivery', row.id)}
							>
								{t('Inspect', 'Consulter')}
							</button>
						</RecordCell>
					</tr>{/each}
				</tbody>
			</table>
		</div>
	{/if}
	<div class="flex flex-wrap items-center gap-2">
		<button
			class="btn h-auto min-h-10 max-w-full py-2"
			disabled={state.loading || state.offset === 0}
			onclick={() => state.navigate('offset', String(Math.max(0, state.offset - 25)))}
		>
			{t('Previous', 'Précédent')}
		</button>
		<button
			class="btn h-auto min-h-10 max-w-full py-2"
			disabled={state.loading || state.result?.nextOffset === undefined}
			onclick={() => state.navigate('offset', String(state.result!.nextOffset))}
		>
			{t('Next', 'Suivant')}
		</button>
	</div>
	{#if state.deliveryId}<DetailDialog
		title={state.detail?.delivery.title ?? t('Delivery details', 'Détails de l’envoi')}
		onclose={() => state.navigate('delivery')}
	>
		{#if state.detailError}<p role="alert" class="alert alert-soft alert-error">{state.detailError}</p>
			<button class="btn h-auto min-h-10 max-w-full py-2" onclick={() => state.revision++}>
				{t('Retry', 'Réessayer')}
			</button>{:else if !state.detail}<p role="status" class="alert alert-soft">
			{t('Loading…', 'Chargement…')}
		</p>{:else}
			<p>{statusLabel(state.detail.delivery.status)} · {state.detail.delivery.schoolId}</p>
			{#if state.detail.notice}<p>{state.detail.notice}</p>{/if}
			{#each state.detail.channels as channel, position (position)}<section
				data-theme="edaya-surface" class="card card-border min-w-0 gap-3 p-4 sm:p-5"
			>
				<h3 class="card-title font-heading">
					{statusLabel(channel.channel)} · {statusLabel(channel.confirmation)}
				</h3>
				<p>{channel.destination ?? '—'}</p>
				{#if channel.failureCode}<p>
					{channel.failureCode}
				</p>{/if}{#each channel.attempts as attempt, index (index)}<p>
					{timestamp(attempt.createdAt)} · {statusLabel(attempt.status)}{#if attempt.uncertain}
						· {t('Unconfirmed', 'Non confirmé')}{/if}
				</p>{/each}
			</section>{/each}
		{/if}
	</DetailDialog>{/if}
{/if}
