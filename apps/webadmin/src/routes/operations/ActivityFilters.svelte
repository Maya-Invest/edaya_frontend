<script lang="ts">
	import { resolve } from '$app/paths';
	import { page } from '$app/state';
	import FilterBar from '$lib/components/FilterBar.svelte';
	import SchoolPicker from '$lib/components/SchoolPicker.svelte';
	import { statusLabel } from '$lib/config/status-labels';
	import { t } from '$lib/ui.svelte';
	import { channels, outcomes, recipients, statuses } from './filters';

	const { tab, refresh }: { tab: 'jobs' | 'notifications'; refresh: () => void } = $props();
	const params = $derived(page.url.searchParams);
	let start = $derived(params.get('from') ?? '');
</script>

{#snippet select(name: string, title: string, options: readonly string[])}
	<label class="flex min-w-0 flex-col gap-1">
		{title}
		<select class="select focus-within:select-primary w-full min-w-0" {name} value={params.get(name) ?? ''}>
			<option value="">{t('All', 'Tous')}</option>
			{#each options as option (option)}<option value={option}>
				{option === 'true'
					? t('Eligible', 'Admissible')
					: option === 'false'
					? t('Ineligible', 'Non admissible')
					: statusLabel(option)}
			</option>{/each}
		</select>
	</label>
{/snippet}
{#key page.url.search}
	<FilterBar stacked fields={['schoolId', 'from', 'to', ...(tab === 'jobs'
		? ['status', 'retryable', 'kind', 'failureCode']
		: ['channel', 'outcome', 'recipientKind', 'recipientId', 'eventKey'])]}>
		<input type="hidden" name="tab" value={tab} />
		<div class="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
			<SchoolPicker value={params.get('schoolId') ?? ''} />
			<label class="flex min-w-0 flex-col gap-1">
				{t('From (UTC)', 'Du (UTC)')}
				<input class="input focus-within:input-primary w-full min-w-0" type="date" name="from" bind:value={start} />
			</label>
			<label class="flex min-w-0 flex-col gap-1">
				{t('Through (UTC)', 'Au (UTC)')}
				<input
					class="input focus-within:input-primary w-full min-w-0"
					type="date"
					name="to"
					min={start}
					value={params.get('to') ?? ''}
				/>
			</label>
			{#if tab === 'jobs'}
				{@render select('status', t('Status', 'État'), statuses)}
				{@render select('retryable', t('Retry eligibility', 'Relance'), ['true', 'false'])}
				<label class="flex min-w-0 flex-col gap-1">
					{t('Job type', 'Type de tâche')}
					<input class="input focus-within:input-primary w-full min-w-0" name="kind" maxlength="200" value={params.get('kind') ?? ''} />
				</label>
				<label class="flex min-w-0 flex-col gap-1">
					{t('Failure code', 'Code d’échec')}
					<input
						class="input focus-within:input-primary w-full min-w-0"
						name="failureCode"
						maxlength="200"
						value={params.get('failureCode') ?? ''}
					/>
				</label>
			{:else}
				{@render select('channel', t('Channel', 'Canal'), channels)}
				{@render select('outcome', t('Outcome', 'Résultat'), outcomes)}
				{@render select('recipientKind', t('Recipient type', 'Type de destinataire'), recipients)}
				<label class="flex min-w-0 flex-col gap-1">
					{t('Recipient ID', 'Identifiant du destinataire')}
					<input class="input focus-within:input-primary w-full min-w-0" name="recipientId" value={params.get('recipientId') ?? ''} />
				</label>
				<label class="flex min-w-0 flex-col gap-1">
					{t('Event key', 'Clé de l’événement')}
					<input class="input focus-within:input-primary w-full min-w-0" name="eventKey" value={params.get('eventKey') ?? ''} />
				</label>
			{/if}
		</div>
		<div class="flex flex-wrap items-center gap-2">
			<button class="btn h-auto min-h-10 max-w-full py-2 btn-primary">{t('Filter', 'Filtrer')}</button>
			<button class="btn h-auto min-h-10 max-w-full py-2" type="button" onclick={refresh}>
				{t('Refresh', 'Actualiser')}
			</button>
			<a class="link link-primary" href={`${resolve('/operations')}?tab=${tab}`}>
				{t('Clear all', 'Tout effacer')}
			</a>
		</div>
	</FilterBar>
{/key}
