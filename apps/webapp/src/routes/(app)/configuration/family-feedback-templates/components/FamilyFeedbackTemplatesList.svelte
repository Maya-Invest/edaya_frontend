<script lang="ts">
	import { page } from '$app/stores';
	import Button from '$lib/components/ui/button/button.svelte';
	import Checkbox from '$lib/components/ui/checkbox/checkbox.svelte';
	import ConfirmModal from '$lib/components/ui/ConfirmModal.svelte';
	import ListPageHeader from '$lib/components/ui/ListPageHeader.svelte';
	import ListSearchField from '$lib/components/ui/ListSearchField.svelte';
	import PermissionGate from '$lib/components/ui/PermissionGate.svelte';
	import RowActionMenu from '$lib/components/ui/RowActionMenu.svelte';
	import RowActionMenuItem from '$lib/components/ui/RowActionMenuItem.svelte';
	import { FAMILY_FEEDBACK_CAMPAIGN_MANAGE_PERMISSION } from '$lib/family-feedback/permissions';
	import { t } from '$lib/i18n';
	import { Plus } from '$lib/icons';
	import { bindUrlModal, createUrlSyncedModals } from '$lib/modal/modal-state.svelte';
	import { get } from 'svelte/store';
	import { getFamilyFeedbackTemplatesPageState } from '../family-feedback-templates-page.svelte';
	import FamilyFeedbackTemplateFormModal from './FamilyFeedbackTemplateFormModal.svelte';

	const owner = getFamilyFeedbackTemplatesPageState();

	const modals = createUrlSyncedModals<'create' | 'edit' | 'archive'>({
		allowed: ['create', 'edit', 'archive'],
		getUrl: () => $page.url,
	});
	$effect(() => {
		modals.hydrate();
	});

	const createOpen = bindUrlModal(modals, 'create');
	const editOpen = bindUrlModal(modals, 'edit');
	const archiveOpen = bindUrlModal(modals, 'archive');

	const editingTemplate = $derived(owner.templateFor(modals.target ?? ''));
	const archivingTemplate = $derived(owner.templateFor(modals.target ?? ''));

	const visibleTemplates = $derived.by(() => {
		const query = owner.filters.values.q.trim().toLocaleLowerCase();
		if (!query)
			return owner.templates;
		return owner.templates.filter(item =>
			`${item.title} ${item.description ?? ''}`.toLocaleLowerCase().includes(query),
		);
	});

	let archiveBusy = $state(false);

	$effect(() => {
		if (!owner.filters.ready)
			return;
		void owner.filters.values.q;
		owner.filters.scheduleSync();
	});

	function handleToggleArchived(checked: boolean) {
		void owner.loadTemplates(checked).catch(() => {});
	}

	async function confirmArchive() {
		if (!archivingTemplate || archiveBusy)
			return;
		archiveBusy = true;
		try {
			const ok = await owner.archiveTemplate(
				archivingTemplate.id,
				get(t)('familyFeedback.template.archiveSuccess'),
			);
			if (ok) {
				modals.close();
			}
		}
		finally {
			archiveBusy = false;
		}
	}
</script>

<div class="animate-fade-in space-y-6">
	<ListPageHeader
		eyebrow={$t('familyFeedback.template.eyebrow')}
		title={$t('familyFeedback.templatesCount', { n: visibleTemplates.length })}
	>
		{#snippet search()}
			<ListSearchField
				onCommit={() => owner.filters.syncNow()}
				bind:value={owner.filters.values.q}
				oninput={() => owner.filters.scheduleSync()}
			/>
		{/snippet}
		{#snippet primary()}
			<PermissionGate
				permission={FAMILY_FEEDBACK_CAMPAIGN_MANAGE_PERMISSION}
				mode="disable"
				tooltip={$t('familyFeedback.permissionManage')}
			>
				{#snippet children({ disabled, title })}
					<Button size="sm" {disabled} {title} onclick={() => modals.open('create')}>
						<Plus class="mr-1 h-4 w-4" />
						{$t('familyFeedback.template.new')}
					</Button>
				{/snippet}
			</PermissionGate>
		{/snippet}
	</ListPageHeader>

	<div class="flex items-center justify-between gap-4">
		<label class="inline-flex cursor-pointer items-center gap-2 text-sm text-muted-foreground">
			<Checkbox
				checked={owner.includeArchived}
				onCheckedChange={value => handleToggleArchived(Boolean(value))}
			/>
			<span>{$t('familyFeedback.template.showArchived')}</span>
		</label>
	</div>

	<div class="overflow-hidden rounded-collection border border-border bg-card">
		<ul class="divide-y divide-border" data-testid="family-feedback-templates-list">
			{#each visibleTemplates as template (template.id)}
				<li
					class="flex items-start justify-between gap-4 px-4 py-4"
					data-template-id={template.id}
				>
					<div class="min-w-0 space-y-1.5">
						<div class="flex flex-wrap items-center gap-2">
							<p class="truncate font-display text-sm font-semibold text-foreground">{template.title}</p>
							{#if template.isDefault}
								<span class="rounded bg-primary/10 px-2 py-0.5 text-xs font-medium text-primary">
									{$t('familyFeedback.template.defaultBadge')}
								</span>
							{/if}
							{#if template.archivedAt}
								<span class="rounded bg-muted px-2 py-0.5 text-xs font-medium text-muted-foreground">
									{$t('familyFeedback.template.archivedBadge')}
								</span>
							{/if}
							<span class="rounded bg-secondary px-2 py-0.5 text-xs font-medium text-muted-foreground">
								{template.allowComment
									? $t('familyFeedback.commentsEnabled')
									: $t('familyFeedback.commentsDisabled')}
							</span>
						</div>
						{#if template.description}
							<p class="text-sm text-muted-foreground">{template.description}</p>
						{/if}
						<p class="font-sans tabular-nums text-xs text-muted-foreground">
							{$t('familyFeedback.questionsCount', { n: template.questions.length })}
						</p>
						{#if template.questions.length > 0}
							<ol class="flex flex-wrap gap-1.5 pt-1">
								{#each [...template.questions].sort((a, b) => a.order - b.order) as question, index (question.id)}
									<li class="rounded border border-border bg-secondary/40 px-2 py-0.5 text-xs text-foreground/85">
										<span class="font-sans tabular-nums text-muted-foreground">{index + 1}.</span>
										{question.label}
									</li>
								{/each}
							</ol>
						{/if}
					</div>

					{#if !template.archivedAt}
						<PermissionGate
							permission={FAMILY_FEEDBACK_CAMPAIGN_MANAGE_PERMISSION}
							mode="hide"
						>
							<RowActionMenu label={template.title}>
								<RowActionMenuItem onclick={() => modals.open('edit', { target: template.id })}>
									{$t('common.edit')}
								</RowActionMenuItem>
								<RowActionMenuItem destructive onclick={() => modals.open('archive', { target: template.id })}>
									{$t('familyFeedback.archive')}
								</RowActionMenuItem>
							</RowActionMenu>
						</PermissionGate>
					{/if}
				</li>
			{/each}
			{#if visibleTemplates.length === 0}
				<li class="px-4 py-12 text-center text-sm text-muted-foreground">
					{$t('familyFeedback.template.none')}
				</li>
			{/if}
		</ul>
	</div>
</div>

<FamilyFeedbackTemplateFormModal bind:open={createOpen.open} />
{#if editingTemplate}
	<FamilyFeedbackTemplateFormModal template={editingTemplate} bind:open={editOpen.open} />
{/if}
{#if archivingTemplate}
	<ConfirmModal
		bind:open={archiveOpen.open}
		title={$t('familyFeedback.template.archiveTitle')}
		description={$t('familyFeedback.template.archiveDescription')}
		confirmLabel={$t('familyFeedback.archive')}
		cancelLabel={$t('common.cancel')}
		busy={archiveBusy}
		onConfirm={confirmArchive}
	/>
{/if}
