<script lang="ts">
	import { can } from '$lib/auth/platform-session';
	import DetailDialog from '$lib/components/DetailDialog.svelte';
	import { statusLabel } from '$lib/config/status-labels';
	import { t } from '$lib/ui.svelte';
	import { createOperationsState } from './state.svelte';

	const state = createOperationsState();
</script>
<p>{t('Notification delivery history. Recipient contacts remain masked; inspections are audited.', 'Historique des envois. Les coordonnées restent masquées ; les consultations sont auditées.')}</p>
{#if !can(state.admission.me, 'PLATFORM_NOTIFICATION_LOG_READ')}<p role="status">{t('You do not have access to delivery diagnostics.', 'Vous n’avez pas accès au diagnostic des envois.')}</p>
{:else}
	<form method="GET" class="toolbar"><label>{t('School ID', 'Identifiant de l’école')}<input name="schoolId" value={state.schoolId} /></label><button>{t('Filter', 'Filtrer')}</button><button type="button" onclick={() => state.revision++}>{t('Refresh', 'Actualiser')}</button></form>
	{#if state.loading}<p role="status">{t('Loading deliveries…', 'Chargement des envois…')}</p>{:else if state.error}<p role="alert" class="error">{state.error}</p><button onclick={() => state.revision++}>{t('Retry', 'Réessayer')}</button>{:else if !state.result?.items.length}<p role="status">{t('No deliveries found.', 'Aucun envoi trouvé.')}</p>{:else}
		<div class="table-wrap" role="region" tabindex="0" aria-label={t('Notification deliveries', 'Envois de notifications')}><table><thead><tr><th>{t('Notification', 'Notification')}</th><th>{t('School', 'École')}</th><th>{t('Status', 'État')}</th><th>{t('Channels', 'Canaux')}</th><th>{t('Details', 'Détails')}</th></tr></thead><tbody>{#each state.result.items as row (row.id)}<tr><td>{row.title}<small>{row.createdAt}</small></td><td>{row.schoolId}</td><td>{statusLabel(row.status)}</td><td>{row.channels.map(channel => `${channel.channel}: ${channel.confirmation}`).join(', ')}</td><td><button onclick={() => state.navigate('delivery', row.id)}>{t('Inspect', 'Consulter')}</button></td></tr>{/each}</tbody></table></div>
	{/if}
	<div class="actions"><button disabled={state.loading || state.offset === 0} onclick={() => state.navigate('offset', String(Math.max(0, state.offset - 25)))}>{t('Previous', 'Précédent')}</button><button disabled={state.loading || state.result?.nextOffset === undefined} onclick={() => state.navigate('offset', String(state.result!.nextOffset))}>{t('Next', 'Suivant')}</button></div>
	{#if state.deliveryId}<DetailDialog title={state.detail?.delivery.title ?? t('Delivery details', 'Détails de l’envoi')} onclose={() => state.navigate('delivery')}>
		{#if state.detailError}<p role="alert">{state.detailError}</p><button onclick={() => state.revision++}>{t('Retry', 'Réessayer')}</button>{:else if !state.detail}<p role="status">{t('Loading…', 'Chargement…')}</p>{:else}
			<p>{statusLabel(state.detail.delivery.status)} · {state.detail.delivery.schoolId}</p>{#if state.detail.notice}<p>{state.detail.notice}</p>{/if}
			{#each state.detail.channels as channel (channel.channel)}<section class="panel"><h3>{channel.channel} · {channel.confirmation}</h3><p>{channel.destination ?? '—'}</p>{#if channel.failureCode}<p>{channel.failureCode}</p>{/if}{#each channel.attempts as attempt, index (index)}<p>{attempt.createdAt} · {statusLabel(attempt.status)}{#if attempt.uncertain} · {t('Unconfirmed', 'Non confirmé')}{/if}</p>{/each}</section>{/each}
		{/if}
	</DetailDialog>{/if}
{/if}
