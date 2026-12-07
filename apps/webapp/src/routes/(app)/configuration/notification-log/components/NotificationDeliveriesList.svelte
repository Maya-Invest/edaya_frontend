<script lang="ts">
	import { provideCollectionPresentation } from '$lib/list/collection-presentation.svelte';

	provideCollectionPresentation();
	import type { ListEntityTableColumn } from '$lib/list/list-entity-table-types';
	import type { NotificationDeliveryRow } from '../notification-log-page.svelte';
	import { page } from '$app/stores';
	import Button from '$lib/components/ui/button/button.svelte';
	import FilterSelect from '$lib/components/ui/filter-select.svelte';
	import Input from '$lib/components/ui/input/input.svelte';
	import ListEntityTable from '$lib/components/ui/ListEntityTable.svelte';
	import ListPageHeader from '$lib/components/ui/ListPageHeader.svelte';
	import ListSearchField from '$lib/components/ui/ListSearchField.svelte';
	import { locale, t } from '$lib/i18n';
	import { ListFiltersState } from '$lib/list/list-filters-state.svelte';
	import { appGoto } from '$lib/navigation/app-navigation';
	import { NOTIFICATION_TEMPLATE_KEYS } from '$lib/notification-templates/catalog';
	import {
		activeNotificationLogFacetCount,
		DEFAULT_NOTIFICATION_LOG_FACETS,
		NOTIFICATION_CONFIRMATION_LEVELS,
		NOTIFICATION_LOG_CHANNELS,
		NOTIFICATION_RECIPIENT_KINDS,
		notificationLogFilters,
	} from '../lib/notification-log-filters';
	import { eventLabelKey } from '../lib/notification-log-labels';
	import { getNotificationLogPageState } from '../notification-log-page.svelte';
	import ConfirmationBadge from './ConfirmationBadge.svelte';

	const {
		selectedId,
		onSelect,
	}: {
		selectedId?: string;
		onSelect?: (row: NotificationDeliveryRow) => void;
	} = $props();

	const logPage = getNotificationLogPageState();
	const rows = $derived(logPage.rows);

	const logFilters = new ListFiltersState({
		getUrl: () => $page.url,
		write: notificationLogFilters.write,
		goto: href => appGoto(href, { replaceState: true, keepFocus: true, noScroll: true }),
	}, () => notificationLogFilters.read($page.url));
	$effect(() => logFilters.hydrate(notificationLogFilters.read($page.url)));

	const columns = $derived<ListEntityTableColumn[]>([
		{ key: 'event', label: $t('notificationLog.column.event'), span: 4, required: true, card: { zone: 'header', showLabel: false } },
		{ key: 'time', label: $t('notificationLog.column.time'), span: 2, required: true, card: { zone: 'footer', showLabel: true } },
		{ key: 'recipient', label: $t('notificationLog.column.recipient'), span: 2, card: { zone: 'body', showLabel: true } },
		{ key: 'channels', label: $t('notificationLog.column.channels'), span: 4, card: { zone: 'body', showLabel: true } },
	]);

	const countLabel = $derived(rows.length === 0
		? $t('notificationLog.count.zero')
		: rows.length === 1
		? $t('notificationLog.count.one')
		: $t('notificationLog.count.other', { n: rows.length }));

	function fmtTime(value: string) {
		const date = new Date(value);
		return Number.isNaN(date.getTime())
			? value
			: date.toLocaleString($locale, { day: '2-digit', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit' });
	}

	function eventLabel(row: NotificationDeliveryRow) {
		const key = eventLabelKey(row.eventKey);
		return key ? $t(key) : row.title;
	}

	function option(value: string, label: string) {
		return { value, label };
	}
</script>

<div class="animate-fade-in">
	<ListPageHeader
		eyebrow={$t('notificationLog.eyebrow')}
		title={`${$t('notificationLog.title')} · ${countLabel}`}
		description={$t('notificationLog.intro')}
		filterCount={activeNotificationLogFacetCount(logFilters.values)}
		onResetFilters={() => logFilters.patchImmediate({ ...DEFAULT_NOTIFICATION_LOG_FACETS })}
	>
		{#snippet search()}
			<ListSearchField
				value={logFilters.values.source}
				placeholder={$t('notificationLog.filter.sourcePlaceholder')}
				oninput={event => logFilters.patch({ source: event.currentTarget.value })}
				onCommit={() => logFilters.syncNow()}
			/>
		{/snippet}
		{#snippet filters()}
			<div class="grid gap-3">
				<label class="flex flex-col gap-2 text-sm">
					<span>{$t('notificationLog.filter.event')}</span>
					<FilterSelect aria-label={$t('notificationLog.filter.event')} value={logFilters.values.event} options={[
						option('all', $t('filter.all')),
						...NOTIFICATION_TEMPLATE_KEYS.map(key => option(key, $t(`notificationTemplates.keys.${key}`))),
					]} onchange={event => logFilters.patchImmediate({ event })} />
				</label>
				<label class="flex flex-col gap-2 text-sm">
					<span>{$t('notificationLog.filter.channel')}</span>
					<FilterSelect aria-label={$t('notificationLog.filter.channel')} value={logFilters.values.channel} options={[
						option('all', $t('filter.all')),
						...NOTIFICATION_LOG_CHANNELS.map(channel => option(channel, $t(`notificationLog.channel.${channel}`))),
					]} onchange={channel => logFilters.patchImmediate({ channel })} />
				</label>
				<label class="flex flex-col gap-2 text-sm">
					<span>{$t('notificationLog.filter.outcome')}</span>
					<FilterSelect aria-label={$t('notificationLog.filter.outcome')} value={logFilters.values.outcome} options={[
						option('all', $t('filter.all')),
						...NOTIFICATION_CONFIRMATION_LEVELS.map(level => option(level, $t(`notificationLog.confirmation.${level}`))),
					]} onchange={outcome => logFilters.patchImmediate({ outcome })} />
				</label>
				<label class="flex flex-col gap-2 text-sm">
					<span>{$t('notificationLog.filter.recipient')}</span>
					<FilterSelect aria-label={$t('notificationLog.filter.recipient')} value={logFilters.values.recipient} options={[
						option('all', $t('filter.all')),
						...NOTIFICATION_RECIPIENT_KINDS.map(kind => option(kind, $t(`notificationLog.recipient.${kind}`))),
					]} onchange={recipient => logFilters.patchImmediate({ recipient })} />
				</label>
				<div class="grid gap-3 sm:grid-cols-2">
					<label class="flex min-w-0 flex-col gap-2 text-sm">
						<span>{$t('notificationLog.filter.from')}</span>
						<Input type="date" value={logFilters.values.from} max={logFilters.values.to || undefined} onchange={event => logFilters.patchImmediate({ from: event.currentTarget.value })} />
					</label>
					<label class="flex min-w-0 flex-col gap-2 text-sm">
						<span>{$t('notificationLog.filter.to')}</span>
						<Input type="date" value={logFilters.values.to} min={logFilters.values.from || undefined} onchange={event => logFilters.patchImmediate({ to: event.currentTarget.value })} />
					</label>
				</div>
				<p class="text-xs text-muted-foreground">{$t('notificationLog.filter.timezone', { zone: Intl.DateTimeFormat().resolvedOptions().timeZone })}</p>
			</div>
		{/snippet}
	</ListPageHeader>

	<ListEntityTable
		listKey="NotificationDeliveriesList"
		{columns}
		{rows}
		highlightId={selectedId}
		loading={logPage.listLoading}
		hasMore={logPage.hasMore && !logPage.loadMoreFailed}
		loadingMore={logPage.listLoadingMore}
		total={rows.length}
		visibleCount={rows.length}
		onLoadMore={() => void logPage.loadMore()}
		onRowClick={onSelect}
		emptyLabel={activeNotificationLogFacetCount(logFilters.values) || logFilters.values.source ? $t('collection.noMatches') : $t('notificationLog.emptyDescription')}
	>
		{#snippet cell(row, column)}
			{#if column.key === 'time'}
				<time datetime={row.createdAt} class="text-sm tabular-nums">{fmtTime(row.createdAt)}</time>
			{:else if column.key === 'event'}
				<span class="flex min-w-0 flex-col">
					<span class="break-words text-sm font-semibold" data-testid="notification-delivery-event">{eventLabel(row)}</span>
					{#if row.detail === 'summary_only'}<span class="text-xs text-muted-foreground">{$t('notificationLog.summaryOnlyShort')}</span>{/if}
				</span>
			{:else if column.key === 'recipient'}
				<span class="text-sm">{row.recipientKind ? $t(`notificationLog.recipient.${row.recipientKind}`) : $t('notificationLog.notRecorded')}</span>
			{:else}
				<ul class="flex flex-wrap gap-1.5" aria-label={$t('notificationLog.column.channels')}>
					{#each row.channels as channel, index (`${channel.channel}-${index}`)}
						<li><ConfirmationBadge channel={channel.channel} level={channel.confirmation} compact /></li>
					{:else}
						<li class="text-sm text-muted-foreground">{$t('notificationLog.noChannels')}</li>
					{/each}
				</ul>
			{/if}
		{/snippet}
	</ListEntityTable>

	{#if logPage.loadMoreFailed}
		<div class="flex items-center justify-center gap-3 py-4 text-sm" role="alert">
			<span>{$t('notificationLog.loadMoreFailed')}</span>
			<Button size="sm" variant="outline" onclick={() => void logPage.loadMore()}>{$t('common.retry')}</Button>
		</div>
	{/if}
</div>
