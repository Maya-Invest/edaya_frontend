<script lang="ts">
	import type { FamilyFeedbackAudiencePreview, FamilyFeedbackCampaign } from '$lib/api/family-feedback-types';
	import { academicContext } from '$lib/academic/context.svelte';
	import Button from '$lib/components/ui/button/button.svelte';
	import Checkbox from '$lib/components/ui/checkbox/checkbox.svelte';
	import FormModal from '$lib/components/ui/FormModal.svelte';
	import Input from '$lib/components/ui/input/input.svelte';
	import Label from '$lib/components/ui/label/label.svelte';
	import * as Select from '$lib/components/ui/select';
	import { toDatetimeLocalValue, toFamilyFeedbackIso } from '$lib/family-feedback/status';
	import { t } from '$lib/i18n';
	import { AlertTriangle } from '$lib/icons';
	import { get } from 'svelte/store';
	import { getFamilyFeedbackPageState } from '../family-feedback-page.svelte';
	import FamilyFeedbackPickerFields from './FamilyFeedbackPickerFields.svelte';

	const NO_PERIOD_VALUE = '__none__';

	let {
		campaign,
		open = $bindable(false),
		onCreated,
	}: {
		campaign?: FamilyFeedbackCampaign;
		open?: boolean;
		onCreated?: (campaignId: string) => void;
	} = $props();

	const familyFeedbackPage = getFamilyFeedbackPageState();

	let busy = $state(false);
	let title = $state('');
	let templateId = $state('');
	let selectedClassGroupIds = $state<string[]>([]);
	let academicPeriodId = $state('');
	let opensAt = $state('');
	let closesAt = $state('');
	let preview = $state<FamilyFeedbackAudiencePreview | null>(null);

	const isEdit = $derived(campaign !== undefined);
	const periods = $derived(academicContext.periodsForYear);
	const templateOptions = $derived(familyFeedbackPage.options?.templates ?? []);
	const classGroupOptions = $derived(familyFeedbackPage.options?.classGroups ?? []);

	const selectedTemplateLabel = $derived.by(() => {
		const found = templateOptions.find(option => option.id === templateId);
		if (found) {
			return `${found.title} (${$t('familyFeedback.questionsCount', { n: found.questionCount })})`;
		}
		if (campaign && campaign.templateId === templateId && campaign.templateTitle) {
			return campaign.templateTitle;
		}
		return $t('familyFeedback.templateLabel');
	});

	const periodLabel = $derived(
		academicPeriodId
			? periods.find(period => period.id === academicPeriodId)?.label ?? $t('familyFeedback.periodOptional')
			: $t('familyFeedback.periodOptional'),
	);

	const allClassesSelected = $derived(
		classGroupOptions.length > 0 && selectedClassGroupIds.length === classGroupOptions.length,
	);

	const canSubmit = $derived.by(() => {
		if (familyFeedbackPage.optionsStatus !== 'ready') {
			return false;
		}
		return title.trim().length > 0 && templateId.length > 0 && selectedClassGroupIds.length > 0;
	});

	$effect(() => {
		if (!open) {
			preview = null;
			return;
		}
		if (campaign) {
			title = campaign.title;
			templateId = campaign.templateId;
			selectedClassGroupIds = [...campaign.classGroupIds];
			academicPeriodId = campaign.academicPeriodId ?? '';
			opensAt = toDatetimeLocalValue(campaign.opensAt);
			closesAt = toDatetimeLocalValue(campaign.closesAt);
		}
		else {
			title = '';
			templateId = '';
			selectedClassGroupIds = [];
			academicPeriodId = academicContext.periodId || '';
			opensAt = '';
			closesAt = '';
		}
	});

	$effect(() => {
		if (!open || isEdit || templateId || templateOptions.length === 0) {
			return;
		}
		const defaultTemplate = templateOptions.find(option => option.isDefault) ?? templateOptions[0];
		if (defaultTemplate) {
			templateId = defaultTemplate.id;
		}
	});

	$effect(() => {
		if (!open || !templateId || selectedClassGroupIds.length === 0) {
			preview = null;
			return;
		}
		const currentTemplateId = templateId;
		const currentClasses = [...selectedClassGroupIds];
		const currentPeriod = academicPeriodId || undefined;
		const currentCampaignId = campaign?.id;
		const controller = new AbortController();
		const timer = setTimeout(() => {
			void familyFeedbackPage.previewAudience(
				{
					campaignId: currentCampaignId,
					academicPeriodId: currentPeriod,
					templateId: currentTemplateId,
					classGroupIds: currentClasses,
				},
				controller.signal,
			).then((result) => {
				if (!controller.signal.aborted) {
					preview = result;
				}
			});
		}, 150);
		return () => {
			clearTimeout(timer);
			controller.abort();
		};
	});

	function toggleClass(classGroupId: string, checked: boolean) {
		if (checked) {
			if (!selectedClassGroupIds.includes(classGroupId)) {
				selectedClassGroupIds = [...selectedClassGroupIds, classGroupId];
			}
		}
		else {
			selectedClassGroupIds = selectedClassGroupIds.filter(id => id !== classGroupId);
		}
	}

	function selectAllClasses() {
		selectedClassGroupIds = classGroupOptions.map(group => group.id);
	}

	function clearClasses() {
		selectedClassGroupIds = [];
	}

	async function submit() {
		if (!canSubmit || busy) {
			return;
		}
		busy = true;
		const opensAtValue = toFamilyFeedbackIso(opensAt) ?? null;
		const closesAtValue = toFamilyFeedbackIso(closesAt) ?? null;
		try {
			if (campaign) {
				const ok = await familyFeedbackPage.updateCampaign({
					id: campaign.id,
					title: title.trim(),
					templateId,
					classGroupIds: selectedClassGroupIds,
					academicPeriodId: academicPeriodId || null,
					opensAt: opensAtValue,
					closesAt: closesAtValue,
					successMessage: get(t)('familyFeedback.updateSuccess'),
				});
				if (ok) {
					open = false;
				}
				return;
			}
			const campaignId = await familyFeedbackPage.createCampaign({
				title: title.trim(),
				templateId,
				classGroupIds: selectedClassGroupIds,
				academicPeriodId: academicPeriodId || undefined,
				opensAt: opensAtValue ?? undefined,
				closesAt: closesAtValue ?? undefined,
				successMessage: get(t)('familyFeedback.createSuccess'),
			});
			if (campaignId) {
				open = false;
				onCreated?.(campaignId);
			}
		}
		finally {
			busy = false;
		}
	}
</script>

<FormModal
	bind:open
	title={isEdit ? $t('familyFeedback.editTitle') : $t('familyFeedback.createTitle')}
	description={isEdit ? familyFeedbackPage.campaignTitle(campaign!) : $t('familyFeedback.createDescription')}
	submitLabel={$t('common.save')}
	contentClass="max-w-2xl"
	{busy}
	submitDisabled={!canSubmit}
	onSubmit={submit}
>
	<p class="text-sm text-muted-foreground">{$t('familyFeedback.confidentiality')}</p>

	{#if open}
		<FamilyFeedbackPickerFields>
			<div class="space-y-4">
				<div class="space-y-1.5">
					<Label for="ff-campaign-title" class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
						{$t('familyFeedback.titleLabel')}
					</Label>
					<Input
						id="ff-campaign-title"
						required
						maxlength={160}
						placeholder={$t('familyFeedback.titlePlaceholder')}
						bind:value={title}
					/>
				</div>

				<div class="space-y-1.5" data-feedback-picker="templates">
					<div class="flex items-center justify-between gap-2">
						<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
							{$t('familyFeedback.templateLabel')}
						</Label>
						<a
							href="/configuration/family-feedback-templates"
							class="text-xs font-medium text-primary underline-offset-4 hover:underline"
							onclick={() => (open = false)}
						>
							{$t('familyFeedback.manageTemplates')}
						</a>
					</div>
					{#if templateOptions.length === 0}
						<p class="text-sm text-muted-foreground" role="status">{$t('familyFeedback.noTemplatesAvailable')}</p>
					{:else}
						<Select.Root type="single" value={templateId} onValueChange={v => v && (templateId = v)}>
							<Select.Trigger aria-label={$t('familyFeedback.templateLabel')}>
								<Select.Value placeholder={$t('familyFeedback.templateLabel')}>
									{selectedTemplateLabel}
								</Select.Value>
							</Select.Trigger>
							<Select.Content class="z-[100]">
								{#each templateOptions as option (option.id)}
									<Select.Item value={option.id} label={option.title}>
										<span>{option.title}</span>
										<span class="ml-2 text-xs text-muted-foreground">
											· {$t('familyFeedback.questionsCount', { n: option.questionCount })}
											· {option.allowComment ? $t('familyFeedback.commentsEnabled') : $t('familyFeedback.commentsDisabled')}
										</span>
									</Select.Item>
								{/each}
							</Select.Content>
						</Select.Root>
					{/if}
				</div>

				<div class="space-y-2" data-feedback-picker="classes">
					<div class="flex flex-wrap items-center justify-between gap-2">
						<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
							{$t('familyFeedback.classesLabel')} ({selectedClassGroupIds.length}/{classGroupOptions.length})
						</Label>
						{#if classGroupOptions.length > 0}
							<div class="flex items-center gap-2">
								<Button
									type="button"
									variant="outline"
									size="sm"
									disabled={allClassesSelected}
									onclick={selectAllClasses}
								>
									{$t('familyFeedback.selectAllClasses')}
								</Button>
								{#if selectedClassGroupIds.length > 0}
									<Button type="button" variant="ghost" size="sm" onclick={clearClasses}>
										{$t('familyFeedback.clearClasses')}
									</Button>
								{/if}
							</div>
						{/if}
					</div>
					{#if classGroupOptions.length === 0}
						<p class="text-sm text-muted-foreground" role="status">{$t('familyFeedback.noClassesAvailable')}</p>
					{:else}
						<ul class="max-h-52 divide-y divide-border overflow-y-auto rounded-collection border border-border bg-card">
							{#each classGroupOptions as group (group.id)}
								{@const isChecked = selectedClassGroupIds.includes(group.id)}
								<li>
									<label class="flex cursor-pointer items-center justify-between gap-3 px-3 py-2.5 text-sm hover:bg-secondary/40">
										<span class="flex min-w-0 items-center gap-2.5">
											<Checkbox
												checked={isChecked}
												onCheckedChange={value => toggleClass(group.id, Boolean(value))}
											/>
											<span class="truncate font-medium text-foreground">{group.name}</span>
										</span>
										<span class="shrink-0 font-sans tabular-nums text-xs text-muted-foreground">
											{$t('familyFeedback.classMeta', {
												students: group.activeStudentCount,
												teachers: group.subjectTeacherCount,
											})}
										</span>
									</label>
								</li>
							{/each}
						</ul>
					{/if}
				</div>

				<div class="space-y-1.5">
					<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
						{$t('familyFeedback.periodLabel')}
					</Label>
					<Select.Root
						type="single"
						value={academicPeriodId || NO_PERIOD_VALUE}
						onValueChange={v => (academicPeriodId = v === NO_PERIOD_VALUE ? '' : (v ?? ''))}
					>
						<Select.Trigger aria-label={$t('familyFeedback.periodLabel')}>
							<Select.Value placeholder={$t('familyFeedback.periodOptional')}>
								{periodLabel}
							</Select.Value>
						</Select.Trigger>
						<Select.Content class="z-[100]">
							<Select.Item value={NO_PERIOD_VALUE} label={$t('familyFeedback.periodOptional')}>
								{$t('familyFeedback.periodOptional')}
							</Select.Item>
							{#each periods as period (period.id)}
								<Select.Item value={period.id} label={period.label}>
									{period.label}
								</Select.Item>
							{/each}
						</Select.Content>
					</Select.Root>
				</div>
			</div>
		</FamilyFeedbackPickerFields>
	{/if}

	<div class="grid gap-3 sm:grid-cols-2">
		<div class="space-y-1.5">
			<Label for="ff-opens-at" class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
				{$t('familyFeedback.opensAt')}
			</Label>
			<Input id="ff-opens-at" type="datetime-local" bind:value={opensAt} />
		</div>
		<div class="space-y-1.5">
			<Label for="ff-closes-at" class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
				{$t('familyFeedback.closesAt')}
			</Label>
			<Input id="ff-closes-at" type="datetime-local" bind:value={closesAt} />
		</div>
	</div>

	{#if preview}
		<div class="space-y-2 rounded-collection border border-border bg-secondary/40 px-3 py-3 text-sm" data-testid="audience-preview-card">
			<p class="font-medium text-foreground">{$t('familyFeedback.audience')}</p>
			<div class="grid grid-cols-2 gap-2 font-sans tabular-nums text-xs text-muted-foreground">
				<span>{$t('familyFeedback.classesCount', { n: preview.classCount })}</span>
				<span>{$t('familyFeedback.targetsCount', { n: preview.targetCount })}</span>
				<span>{$t('familyFeedback.eligible', { n: preview.eligibleStudentCount })}</span>
				<span>{$t('familyFeedback.eligibleSlots', { n: preview.eligibleSlotCount })}</span>
			</div>
			{#if preview.warnings.length > 0}
				<div class="space-y-1 rounded border border-border bg-highlight/15 px-2.5 py-2 text-xs">
					<p class="flex items-center gap-1.5 font-medium text-foreground">
						<AlertTriangle class="h-3.5 w-3.5 shrink-0" />
						{$t('familyFeedback.unassignedWarnings')} ({preview.warnings.length})
					</p>
					<ul class="space-y-0.5 pl-5 text-muted-foreground">
						{#each preview.warnings as warning (`${warning.classGroupId}:${warning.classSubjectId}`)}
							<li>{warning.className} · {warning.subjectName}</li>
						{/each}
					</ul>
				</div>
			{/if}
			{#if preview.blockers.length > 0}
				<p class="text-xs text-destructive" role="status">
					{$t('familyFeedback.blockers')}: {preview.blockers.join(', ')}
				</p>
			{/if}
		</div>
	{/if}
</FormModal>
