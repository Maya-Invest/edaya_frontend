<script lang="ts">
	import type { FamilyFeedbackCampaignStatus, FamilyFeedbackTemplate } from '$lib/api/family-feedback-types';
	import type { CampaignHistoryRow } from '../lib/family-feedback-history.svelte';
	import { page } from '$app/stores';
	import Button from '$lib/components/ui/button/button.svelte';
	import FilterSelect from '$lib/components/ui/filter-select.svelte';
	import InfiniteList from '$lib/components/ui/InfiniteList.svelte';
	import ListMoreMenu from '$lib/components/ui/ListMoreMenu.svelte';
	import ListPageHeader from '$lib/components/ui/ListPageHeader.svelte';
	import ListSearchField from '$lib/components/ui/ListSearchField.svelte';
	import PermissionGate from '$lib/components/ui/PermissionGate.svelte';
	import SectionTabs from '$lib/components/ui/SectionTabs.svelte';
	import { detailHref } from '$lib/detail-hrefs';
	import { FAMILY_FEEDBACK_CAMPAIGN_MANAGE_PERMISSION } from '$lib/family-feedback/permissions';
	import { FAMILY_FEEDBACK_STATUS_TONE } from '$lib/family-feedback/status';
	import { locale, t } from '$lib/i18n';
	import { HeartHandshake, Plus } from '$lib/icons';
	import { exportMatchingList } from '$lib/list/list-csv-export';
	import { bindUrlModal, createUrlSyncedModals } from '$lib/modal/modal-state.svelte';
	import { detailNavigationSearch } from '$lib/navigation/detail-navigation';
	import { currentRouteSurfaceHref, openDetailDrawer } from '$lib/navigation/route-surface-navigation';
	import { toast } from '$lib/toast.svelte';
	import { cn } from '$lib/utils';
	import { getFamilyFeedbackPageState } from '../family-feedback-page.svelte';
	import FamilyFeedbackFormModal from './FamilyFeedbackFormModal.svelte';
	import FamilyFeedbackTemplatesSection from './FamilyFeedbackTemplatesSection.svelte';

	const {
		onSelect,
		selectedId,
	}: {
		onSelect?: (campaign: CampaignHistoryRow) => void;
		selectedId?: string;
	} = $props();

	const familyFeedbackPage = getFamilyFeedbackPageState();
	const history = familyFeedbackPage.history;
	const campaigns = $derived(history.current?.items ?? []);
	const activeView = $derived(familyFeedbackPage.filters.values.view);

	const statusKeys = ['all', 'draft', 'scheduled', 'open', 'closed', 'published', 'archived', 'cancelled'] as const;

	const modals = createUrlSyncedModals<'create' | 'create-template' | 'edit-template' | 'archive-template'>({
		allowed: ['create', 'create-template', 'edit-template', 'archive-template'],
		getUrl: () => $page.url,
	});
	$effect(() => {
		modals.hydrate();
	});
	const createOpen = bindUrlModal(modals, 'create');
	const createTemplateOpen = bindUrlModal(modals, 'create-template');

	let editTemplateId = $state<string | null>(null);
	let archiveTemplateId = $state<string | null>(null);

	$effect(() => {
		if (modals.active === 'edit-template' && modals.target) {
			editTemplateId = modals.target;
		}
		else if (modals.active !== 'edit-template') {
			editTemplateId = null;
		}
		if (modals.active === 'archive-template' && modals.target) {
			archiveTemplateId = modals.target;
		}
		else if (modals.active !== 'archive-template') {
			archiveTemplateId = null;
		}
	});

	$effect(() => {
		if (editTemplateId === null && modals.active === 'edit-template') {
			modals.close();
		}
	});
	$effect(() => {
		if (archiveTemplateId === null && modals.active === 'archive-template') {
			modals.close();
		}
	});

	function fmtDate(value: string | null) {
		if (!value) {
			return '—';
		}
		return new Date(value).toLocaleDateString($locale, {
			day: '2-digit',
			month: 'short',
			year: 'numeric',
		});
	}

	function statusLabel(value: FamilyFeedbackCampaignStatus) {
		return $t(`familyFeedback.status.${value}`);
	}

	function handleCreated(campaignId: string) {
		const path = detailHref.schoolFamilyFeedback(campaignId);
		openDetailDrawer(`${path}${detailNavigationSearch($page.url)}`, currentRouteSurfaceHref($page.url));
	}

	function selectView(next: string) {
		if (next === 'campaigns' || next === 'templates') {
			familyFeedbackPage.filters.patchImmediate({ view: next });
		}
	}

	function requestEditTemplate(template: FamilyFeedbackTemplate) {
		modals.open('edit-template', { target: template.id });
	}

	function requestArchiveTemplate(template: FamilyFeedbackTemplate) {
		modals.open('archive-template', { target: template.id });
	}

	$effect(() => {
		if (!familyFeedbackPage.filters.ready) {
			return;
		}
		void familyFeedbackPage.filters.values.status;
		familyFeedbackPage.filters.scheduleSync();
	});

	const statusFilterOptions = $derived(
		statusKeys.map(key => ({
			value: key,
			label: key === 'all' ? $t('filter.all') : statusLabel(key),
		})),
	);

	const viewTabs = $derived([
		{ value: 'campaigns', label: $t('familyFeedback.view.campaigns') },
		{ value: 'templates', label: $t('familyFeedback.view.templates') },
	] as const);

	const headerTitle = $derived(
		activeView === 'templates'
			? $t('familyFeedback.templatesCount', { n: familyFeedbackPage.templates.length })
			: $t('familyFeedback.count', { n: history.current?.total ?? 0 }),
	);
</script>

<div class="animate-fade-in">
	<ListPageHeader
		filterCount={activeView === 'campaigns' ? [familyFeedbackPage.filters.values.status].filter(value => value !== 'all').length : 0}
		onResetFilters={activeView === 'campaigns' ? () => familyFeedbackPage.filters.patchImmediate({ status: 'all' }) : undefined}
		eyebrow={$t('familyFeedback.eyebrow')}
		title={headerTitle}
	>
		{#snippet context()}
			<div class="mt-3">
				<SectionTabs
					id="family-feedback-views"
					label={$t('school.familyFeedback')}
					items={viewTabs}
					value={activeView}
					onSelect={selectView}
				/>
			</div>
		{/snippet}
		{#snippet search()}
			{#if activeView === 'campaigns'}
				<ListSearchField
					onCommit={() => familyFeedbackPage.filters.syncNow()}
					bind:value={familyFeedbackPage.filters.values.q}
					oninput={() => familyFeedbackPage.filters.scheduleSync()}
				/>
			{/if}
		{/snippet}
		{#snippet filters()}
			{#if activeView === 'campaigns'}
				<FilterSelect
					bind:value={familyFeedbackPage.filters.values.status}
					class="h-9 w-44 rounded-full text-xs"
					options={statusFilterOptions}
				/>
			{/if}
		{/snippet}
		{#snippet primary()}
			<PermissionGate
				permission={FAMILY_FEEDBACK_CAMPAIGN_MANAGE_PERMISSION}
				mode="disable"
				tooltip={$t('familyFeedback.permissionManage')}
			>
				{#snippet children({ disabled, title })}
					{#if activeView === 'templates'}
						<Button
							size="sm"
							{disabled}
							{title}
							onclick={() => modals.open('create-template')}
						>
							<Plus class="mr-1 h-4 w-4" />
							{$t('familyFeedback.template.new')}
						</Button>
					{:else}
						<Button
							size="sm"
							{disabled}
							{title}
							onclick={() => modals.open('create')}
						>
							<Plus class="mr-1 h-4 w-4" />
							{$t('familyFeedback.new')}
						</Button>
					{/if}
				{/snippet}
			</PermissionGate>
		{/snippet}
		{#snippet more()}
			{#if activeView === 'campaigns'}
				<ListMoreMenu
					exportOnly
					onExport={() => void exportMatchingList({
						filename: 'family-feedback.csv',
						headers: ['title', 'template', 'classes', 'progress', 'status', 'closesAt'],
						loadAll: async () => (await history.export(familyFeedbackPage.filters.values)).map(campaign => [
							campaign.title,
							campaign.templateTitle,
							campaign.classCount,
							`${campaign.completedSlotCount}/${campaign.eligibleSlotCount}`,
							campaign.status,
							campaign.closesAt ?? '',
						]),
					}).catch(() => toast.error($t('dataState.errorDescription')))}
				/>
			{/if}
		{/snippet}
	</ListPageHeader>

	<FamilyFeedbackFormModal bind:open={createOpen.open} onCreated={handleCreated} />

	{#if activeView === 'templates'}
		<FamilyFeedbackTemplatesSection
			bind:createOpen={createTemplateOpen.open}
			bind:editTargetId={editTemplateId}
			bind:archiveTargetId={archiveTemplateId}
			onRequestEdit={requestEditTemplate}
			onRequestArchive={requestArchiveTemplate}
		/>
	{:else}
		<div class="overflow-hidden rounded-collection border border-border bg-card">
			<div
				class="grid grid-cols-[1.6fr_1.1fr_0.6fr_0.8fr_0.8fr_0.9fr] gap-4 border-b border-border bg-secondary/40 px-4 py-2.5 font-sans tabular-nums text-xs uppercase tracking-wider text-muted-foreground"
			>
				<span>{$t('familyFeedback.titleLabel')}</span>
				<span>{$t('familyFeedback.templateLabel')}</span>
				<span>{$t('familyFeedback.classesLabel')}</span>
				<span>{$t('familyFeedback.progressLabel')}</span>
				<span>{$t('familyFeedback.statusLabel')}</span>
				<span class="text-right">{$t('familyFeedback.closesAtLabel')}</span>
			</div>
			<InfiniteList
				hasMore={Boolean(history.current?.nextCursor) && !history.failed}
				loading={history.loadingMore}
				total={history.current?.total ?? 0}
				visibleCount={campaigns.length}
				onLoadMore={() => void history.more()}
			>
				<ul class="divide-y divide-border">
					{#each campaigns as campaign (campaign.id)}
						{@const isSelected = campaign.id === selectedId}
						<li>
							<button
								type="button"
								data-campaign-id={campaign.id}
								onclick={() => onSelect?.(campaign)}
								class={cn(
									'grid w-full grid-cols-[1.6fr_1.1fr_0.6fr_0.8fr_0.8fr_0.9fr] items-center gap-4 px-4 py-3 text-left transition-colors hover:bg-secondary',
									isSelected && 'bg-primary/10',
								)}
							>
								<div class="min-w-0">
									<p class="truncate font-display text-sm font-semibold">{campaign.title}</p>
									<p class="line-clamp-1 text-xs text-muted-foreground">
										{campaign.allowComment
											? $t('familyFeedback.commentsEnabled')
											: $t('familyFeedback.commentsDisabled')}
									</p>
								</div>
								<span class="truncate text-xs text-foreground/80">{campaign.templateTitle}</span>
								<span class="font-sans tabular-nums text-xs text-foreground/80">
									{$t('familyFeedback.classesCount', { n: campaign.classCount })}
								</span>
								<span class="font-sans tabular-nums text-xs text-foreground/80">
									{campaign.completedSlotCount} / {campaign.eligibleSlotCount}
								</span>
								<span
									class={cn(
										'inline-flex w-fit rounded px-2 py-0.5 text-xs font-medium uppercase tracking-wider',
										FAMILY_FEEDBACK_STATUS_TONE[campaign.status],
									)}
								>
									{statusLabel(campaign.status)}
								</span>
								<div class="flex items-center justify-end gap-1.5 text-xs text-foreground/80">
									<HeartHandshake class="h-3.5 w-3.5 text-muted-foreground" />
									<span class="font-sans tabular-nums">
										{fmtDate(campaign.closesAt ?? campaign.opensAt)}
									</span>
								</div>
							</button>
						</li>
					{/each}
					{#if campaigns.length === 0 && !history.failed}
						<li class="px-4 py-12 text-center text-sm text-muted-foreground">
							{$t('familyFeedback.none')}
						</li>
					{/if}
				</ul>
			</InfiniteList>
			{#if history.failed}
				<div class="p-4 text-center">
					<Button variant="outline" onclick={() => history.failed === 'more' ? history.more() : history.refresh().catch(() => {})}>
						{$t('dataState.retry')}
					</Button>
				</div>
			{/if}
		</div>
	{/if}
</div>
