<script lang="ts">
	import type { GradeLevel, GradingPolicy } from '$lib/types/school';
	import { page } from '$app/stores';
	import { academicContext } from '$lib/academic/context.svelte';
	import ShortNameField from '$lib/components/school/shared/ShortNameField.svelte';
	import Button from '$lib/components/ui/button/button.svelte';
	import FilterSelect from '$lib/components/ui/filter-select.svelte';
	import FormModal from '$lib/components/ui/FormModal.svelte';
	import Input from '$lib/components/ui/input/input.svelte';
	import { t } from '$lib/i18n';
	import { hasPermission } from '$lib/permissions';
	import { untrack } from 'svelte';
	import { get } from 'svelte/store';
	import { getGradeLevelsPageState } from '../grade-levels-page.svelte';
	import { retainsGradeLevelDraft } from '../lib/grade-levels-helpers';

	let {
		gradeLevel,
		open = $bindable(false),
		confirm = false,
		onConfirmStep,
	}: {
		gradeLevel?: GradeLevel;
		open?: boolean;
		confirm?: boolean;
		onConfirmStep: (value: boolean) => void;
	} = $props();

	const gradeLevelsPage = getGradeLevelsPageState();
	const cycleListId = $props.id();
	const cyclePresets = $derived([
		$t('gradeLevels.cycleOption.preschool'),
		$t('gradeLevels.cycleOption.primary'),
		$t('gradeLevels.cycleOption.middle'),
		$t('gradeLevels.cycleOption.high'),
		$t('gradeLevels.cycleOption.higher'),
	]);

	let busy = $state(false);
	let name = $state('');
	let shortName = $state('');
	let cycle = $state('');
	let order = $state('1');

	const levelId = $derived(gradeLevel?.id);
	const isEdit = $derived(levelId !== undefined);
	const validDetails = $derived(
		name.trim().length > 0 && shortName.trim().length > 0 && Number(order) >= 1,
	);

	let editingYearId = $state('');
	let expectedRevision = $state(0);
	let scaleId = $state('');
	let policies = $state<GradingPolicy[]>([]);
	const previous = $derived(policies.toSorted((a, b) => b.revision - a.revision)[0]);
	const selectedScale = $derived(gradeLevelsPage.gradingScales.find(row => row.id === scaleId));
	const currentYear = $derived(academicContext.year?.status === 'published' && new Date(academicContext.year.startDate) <= new Date() && new Date(academicContext.year.endDate) >= new Date());
	const validGrading = $derived(currentYear && editingYearId === academicContext.yearId && !!selectedScale?.ranges?.length && selectedScale.minScore === 0 && selectedScale.maxScore > 0 && selectedScale.intervalConvention === 'continuous' && !gradeLevelsPage.gradingLoading && !gradeLevelsPage.gradingError);
	const calculationChanged = $derived(!previous || previous.scale.id !== scaleId || previous.scale.revision !== selectedScale?.revision);
	const scaleOptions = $derived([{ value: '', label: $t('grading.chooseScale') }, ...gradeLevelsPage.gradingScales.filter(row => row.intervalConvention === 'continuous' && row.ranges?.length).map(row => ({ value: row.id, label: `${row.name} · ${row.maxScore}` }))]);

	const canEditDetails = $derived(hasPermission('SCHOOL_CONFIGURE'));
	const canEditGrading = $derived(hasPermission('REPORT_CARD_CONFIGURE'));
	let initialized = $state(false);
	let formId = $state('');
	let savedDetails = $state('');
	let initialGrading = $state('');
	let partialSave = $state(false);
	const detailSnapshot = $derived(JSON.stringify({ name: name.trim(), shortName: shortName.trim(), cycle: cycle.trim(), order: Number(order) }));
	const gradingSnapshot = $derived(JSON.stringify({ scaleId }));
	const detailsChanged = $derived(canEditDetails && detailSnapshot !== savedDetails);
	const gradingChanged = $derived(canEditGrading && initialized && gradingSnapshot !== initialGrading);
	const canSubmit = $derived(validDetails && (isEdit || canEditDetails) && (detailsChanged || gradingChanged) && (!canEditGrading || initialized) && (!gradingChanged || validGrading) && editingYearId === academicContext.yearId);

	function resetForm() {
		if (gradeLevel) {
			name = gradeLevel.name;
			shortName = gradeLevel.shortName;
			cycle = gradeLevel.cycle;
			order = String(gradeLevel.order);
		}
		else {
			const nextOrder = academicContext.gradeLevels.length > 0
				? Math.max(...academicContext.gradeLevels.map(level => level.order)) + 1
				: 1;
			name = '';
			shortName = '';
			cycle = '';
			order = String(nextOrder);
		}
	}

	$effect(() => {
		if (!open)
			return;
		const id = levelId;
		const yearId = academicContext.yearId;
		untrack(() => {
			resetForm();
			formId = id ?? `gl-${crypto.randomUUID()}`;
			savedDetails = detailSnapshot;
			partialSave = false;
			initialized = false;
			editingYearId = yearId;
			onConfirmStep(false);
			if (canEditGrading)
				void gradeLevelsPage.loadGrading(id);
		});
	});
	$effect(() => {
		if (!open || initialized || !canEditGrading || gradeLevelsPage.gradingLoading || gradeLevelsPage.gradingError)
			return;
		untrack(() => {
			const level = gradeLevelsPage.gradingLevel?.id === gradeLevel?.id ? gradeLevelsPage.gradingLevel : gradeLevel;
			policies = structuredClone($state.snapshot(level?.gradingPolicies ?? []).filter(row => row.academicYearId === editingYearId));
			expectedRevision = previous?.revision ?? 0;
			scaleId = previous?.scale.id ?? '';
			initialGrading = gradingSnapshot;
			initialized = true;
		});
	});

	async function submit() {
		if (!canSubmit || busy)
			return;
		if (gradingChanged && calculationChanged && !confirm) {
			onConfirmStep(true);
			return;
		}
		const scopeGeneration = academicContext.scopeGeneration;
		busy = true;
		try {
			if (detailsChanged) {
				const ok = await gradeLevelsPage.saveGradeLevel({
					id: formId,
					name: name.trim(),
					shortName: shortName.trim(),
					cycle,
					order: Math.max(1, Math.trunc(Number(order) || 1)),
					successMessage: gradingChanged ? undefined : get(t)(isEdit ? 'gradeLevels.toastUpdated' : 'gradeLevels.toastCreated', { name: name.trim() }),
				});
				if (!ok)
					return;
				if (scopeGeneration !== academicContext.scopeGeneration || editingYearId !== academicContext.yearId)
					return;
				savedDetails = detailSnapshot;
				partialSave = gradingChanged;
			}
			if (gradingChanged) {
				const ok = await gradeLevelsPage.configureGrading({ gradeLevelId: formId, scaleId, expectedScaleRevision: selectedScale?.revision, expectedRevision, confirmed: confirm, successMessage: get(t)('grading.saved') });
				if (!ok)
					return;
				if (scopeGeneration !== academicContext.scopeGeneration || editingYearId !== academicContext.yearId)
					return;
				initialGrading = gradingSnapshot;
			}
			open = false;
		}
		finally { busy = false; }
	}

</script>

<FormModal
	retainsDraft={destination => retainsGradeLevelDraft($page.url, destination)}
	bind:open
	title={isEdit ? $t('gradeLevels.edit') : $t('gradeLevels.add')}
	description={isEdit ? gradeLevel?.name : undefined}
	submitLabel={confirm ? $t('grading.confirm') : $t('academic.save')}
	cancelLabel={$t('academic.cancel')}
	busy={busy}
	dirty={detailsChanged || gradingChanged}
	submitDisabled={!canSubmit}
	onSubmit={submit}
>
	{#if partialSave}<p role="status" class="text-sm text-muted-foreground">{$t('grading.detailsSaved')}</p>{/if}
	{#if confirm}
		<p role="alert" class="rounded-collection border border-border bg-secondary p-4 text-sm">{$t('grading.warning')}</p>
		<Button variant="ghost" onclick={() => onConfirmStep(false)}>{$t('common.edit')}</Button>
	{/if}
	<div class:hidden={confirm} class="space-y-6">
		<fieldset disabled={!canEditDetails || busy} class="grid gap-4 sm:grid-cols-2">
			<label class="ui-label-required space-y-1.5 text-sm">
				<span class="text-muted-foreground">{$t('gradeLevels.name')}</span>
				<Input bind:value={name} required />
			</label>
			<ShortNameField {name} bind:value={shortName} creating={!isEdit} />
			<label class="space-y-1.5 text-sm">
				<span class="text-muted-foreground">{$t('gradeLevels.cycle')}</span>
				<Input bind:value={cycle} list={cycleListId} placeholder={$t('gradeLevels.cyclePlaceholder')} />
				<datalist id={cycleListId}>
					{#each cyclePresets as preset (preset)}
						<option value={preset}></option>
					{/each}
				</datalist>
			</label>
			<label class="space-y-1.5 text-sm">
				<span class="text-muted-foreground">{$t('gradeLevels.order')}</span>
				<Input type="number" min="1" bind:value={order} />
			</label>
		</fieldset>
		{#if canEditGrading}
			<section class="space-y-4 border-t border-border pt-5 text-sm">
				<h3 class="font-display text-base font-semibold">{$t('grading.configure')}</h3>
				<p class="text-sm text-muted-foreground">{$t('grading.yearScope', { year: academicContext.year?.label ?? '' })}</p>
				{#if gradeLevelsPage.gradingLoading}<p role="status">{$t('dataState.loading')}</p>{/if}
				{#if gradeLevelsPage.gradingError}<Button variant="outline" onclick={() => gradeLevelsPage.loadGrading(gradeLevel?.id)}>{$t('dataState.retry')}</Button>{/if}
				{#if !currentYear}<p role="alert">{$t('grading.currentYearOnly')}</p>{/if}
				<fieldset disabled={!currentYear || busy || gradeLevelsPage.gradingLoading || gradeLevelsPage.gradingError}>
					<div class="space-y-4">
						<div class="space-y-1.5"><label for="grading-scale">{$t('grading.scale')}</label><FilterSelect id="grading-scale" class="flex w-full" bind:value={scaleId} options={scaleOptions} aria-label={$t('grading.scale')} /></div>
					</div>
				</fieldset>
			</section>
		{/if}
	</div>
</FormModal>
