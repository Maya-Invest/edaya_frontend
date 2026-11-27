<script lang="ts">
	import type { FamilyFeedbackTemplate } from '$lib/api/family-feedback-types';
	import Checkbox from '$lib/components/ui/checkbox/checkbox.svelte';
	import ConfirmModal from '$lib/components/ui/ConfirmModal.svelte';
	import DataState from '$lib/components/ui/DataState.svelte';
	import PermissionGate from '$lib/components/ui/PermissionGate.svelte';
	import RowActionMenu from '$lib/components/ui/RowActionMenu.svelte';
	import RowActionMenuItem from '$lib/components/ui/RowActionMenuItem.svelte';
	import { FAMILY_FEEDBACK_CAMPAIGN_MANAGE_PERMISSION } from '$lib/family-feedback/permissions';
	import { t } from '$lib/i18n';
	import { untrack } from 'svelte';
	import { get } from 'svelte/store';
	import { getFamilyFeedbackPageState } from '../family-feedback-page.svelte';
	import FamilyFeedbackTemplateFormModal from './FamilyFeedbackTemplateFormModal.svelte';

	let {
		createOpen = $bindable(false),
		editTargetId = $bindable<string | null>(null),
		archiveTargetId = $bindable<string | null>(null),
		onRequestEdit,
		onRequestArchive,
	}: {
		createOpen?: boolean;
		editTargetId?: string | null;
		archiveTargetId?: string | null;
		onRequestEdit: (template: FamilyFeedbackTemplate) => void;
		onRequestArchive: (template: FamilyFeedbackTemplate) => void;
	} = $props();

	const familyFeedbackPage = getFamilyFeedbackPageState();
	let includeArchived = $state(false);
	let attempt = $state(0);
	let archiveBusy = $state(false);

	$effect(() => {
		void attempt;
		void familyFeedbackPage.optionScope;
		const withArchived = includeArchived;
		const controller = new AbortController();
		untrack(() => void familyFeedbackPage.loadTemplates(withArchived, controller.signal));
		return () => controller.abort();
	});

	const editingTemplate = $derived(
		editTargetId ? familyFeedbackPage.templates.find(item => item.id === editTargetId) : undefined,
	);
	const archivingTemplate = $derived(
		archiveTargetId ? familyFeedbackPage.templates.find(item => item.id === archiveTargetId) : undefined,
	);

	let editModalOpen = $derived(Boolean(editingTemplate));
	let archiveModalOpen = $derived(Boolean(archivingTemplate));

	$effect(() => {
		if (!editModalOpen && editTargetId) {
			editTargetId = null;
		}
	});
	$effect(() => {
		if (!archiveModalOpen && archiveTargetId) {
			archiveTargetId = null;
		}
	});

	async function confirmArchive() {
		if (!archivingTemplate || archiveBusy)
			return;
		archiveBusy = true;
		try {
			const ok = await familyFeedbackPage.archiveTemplate(
				archivingTemplate.id,
				get(t)('familyFeedback.template.archiveSuccess'),
			);
			if (ok) {
				archiveModalOpen = false;
				archiveTargetId = null;
			}
		}
		finally {
			archiveBusy = false;
		}
	}
</script>

<div class="space-y-4">
	<div class="flex items-center justify-between gap-4">
		<label class="inline-flex cursor-pointer items-center gap-2 text-sm text-muted-foreground">
			<Checkbox bind:checked={includeArchived} />
			<span>{$t('familyFeedback.template.showArchived')}</span>
		</label>
	</div>

	<DataState status={familyFeedbackPage.templatesStatus} onRetry={() => attempt++}>
		<div class="overflow-hidden rounded-collection border border-border bg-card">
			<ul class="divide-y divide-border" data-testid="family-feedback-templates-list">
				{#each familyFeedbackPage.templates as template (template.id)}
					<li
						class="flex items-start justify-between gap-4 px-4 py-3.5"
						data-template-id={template.id}
					>
						<div class="min-w-0 space-y-1">
							<div class="flex flex-wrap items-center gap-2">
								<p class="truncate font-display text-sm font-semibold text-foreground">{template.title}</p>
								{#if template.isDefault}
									<span class="rounded px-2 py-0.5 text-xs font-medium bg-primary/10 text-primary">
										{$t('familyFeedback.template.defaultBadge')}
									</span>
								{/if}
								{#if template.archivedAt}
									<span class="rounded px-2 py-0.5 text-xs font-medium bg-muted text-muted-foreground">
										{$t('familyFeedback.template.archivedBadge')}
									</span>
								{/if}
								<span class="rounded px-2 py-0.5 text-xs font-medium bg-secondary text-muted-foreground">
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
						</div>

						{#if !template.archivedAt}
							<PermissionGate
								permission={FAMILY_FEEDBACK_CAMPAIGN_MANAGE_PERMISSION}
								mode="hide"
							>
								<RowActionMenu label={template.title}>
									<RowActionMenuItem onclick={() => onRequestEdit(template)}>
										{$t('common.edit')}
									</RowActionMenuItem>
									<RowActionMenuItem destructive onclick={() => onRequestArchive(template)}>
										{$t('familyFeedback.archive')}
									</RowActionMenuItem>
								</RowActionMenu>
							</PermissionGate>
						{/if}
					</li>
				{/each}
				{#if familyFeedbackPage.templates.length === 0}
					<li class="px-4 py-12 text-center text-sm text-muted-foreground">
						{$t('familyFeedback.template.none')}
					</li>
				{/if}
			</ul>
		</div>
	</DataState>
</div>

<FamilyFeedbackTemplateFormModal bind:open={createOpen} />
{#if editingTemplate}
	<FamilyFeedbackTemplateFormModal template={editingTemplate} bind:open={editModalOpen} />
{/if}

<ConfirmModal
	bind:open={archiveModalOpen}
	title={$t('familyFeedback.template.archiveTitle')}
	description={$t('familyFeedback.template.archiveDescription')}
	confirmLabel={$t('familyFeedback.archive')}
	cancelLabel={$t('common.cancel')}
	busy={archiveBusy}
	onConfirm={confirmArchive}
/>
