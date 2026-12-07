<script lang="ts">
	import type { Evaluation, Subject } from '$lib/types/school';
	import { academicContext } from '$lib/academic/context.svelte';
	import { DEFAULT_SCHOOL_TIMEZONE } from '$lib/api/school-data';
	import AssessmentAttachmentsFields from '$lib/components/school/academics/AssessmentAttachmentsFields.svelte';
	import ClassContextSelector from '$lib/components/school/shared/ClassContextSelector.svelte';
	import FormModal from '$lib/components/ui/FormModal.svelte';
	import Input from '$lib/components/ui/input/input.svelte';
	import Label from '$lib/components/ui/label/label.svelte';
	import * as Select from '$lib/components/ui/select';
	import Textarea from '$lib/components/ui/textarea/textarea.svelte';
	import { civilDateTimeInTimeZoneToIso, isoToZonedDateAndTime, todayDateInput } from '$lib/date/format';
	import { lang, t } from '$lib/i18n';
	import { catalogSubjectName } from '$lib/i18n/catalog-label';
	import { hasPermission } from '$lib/permissions';
	import { get } from 'svelte/store';
	import { getEvaluationsPageState } from '../evaluations-page.svelte';

	const ASSESSMENT_KINDS = ['quiz', 'homework', 'project', 'other'] as const;
	let { classId, evaluation = null, open = $bindable(false), onCreated }: {
		classId: string;
		evaluation?: Evaluation | null;
		open?: boolean;
		onCreated?: (assessmentId: string) => void;
	} = $props();
	const evaluationsPage = getEvaluationsPageState();
	let busy = $state(false);
	let wasOpen = $state(false);
	let selectedClassId = $state('');
	let overrideSubjects = $state<Subject[] | null>(null);
	let loadingClassSubjects = $state(false);
	let classSwitch = $state<ClassContextSelector | null>(null);
	let title = $state('');
	let description = $state('');
	let attachments = $state<{
		name: string;
		size: string;
	}[]>([]);
	let classSubjectId = $state('');
	let maxScore = $state('20');
	let coefficient = $state('1');
	let kind = $state<(typeof ASSESSMENT_KINDS)[number]>('quiz');
	let dueDate = $state('');
	let occurrenceDate = $state('');
	let startTime = $state('09:00');
	let endTime = $state('10:00');
	const isEdit = $derived(evaluation !== null);
	const effectiveClassId = $derived(isEdit ? classId : (selectedClassId || classId));
	const isHomework = $derived(kind === 'homework');
	const timeZone = $derived(academicContext.schools[0]?.timeZone?.trim() || DEFAULT_SCHOOL_TIMEZONE);
	const classSubjects = $derived(
		!isEdit && effectiveClassId !== classId
			? (overrideSubjects ?? [])
			: evaluationsPage.subjectsFor(classId),
	);
	const selectedSubjectName = $derived.by(() => {
		const subject = classSubjects.find(entry => entry.id === classSubjectId);
		return subject ? catalogSubjectName(subject.name, $lang, subject.shortName) : '';
	});
	const kindLabel = $derived($t(`eval.kind.${kind}`));
	const numericMax = $derived(Number.parseFloat(maxScore));
	const numericCoef = $derived(Number.parseFloat(coefficient));
	const canSubmit = $derived.by(() => {
		if (!hasPermission('ASSESSMENT_MANAGE', { classId: effectiveClassId, subject: classSubjectId, subjectId: classSubjects.find(row => row.id === classSubjectId)?.subjectId, assessmentId: evaluation?.id })
			|| (evaluation && !hasPermission('ASSESSMENT_MANAGE', { classId, subject: evaluation.classSubjectId, subjectId: evaluationsPage.subjectsFor(classId).find(row => row.id === evaluation.classSubjectId)?.subjectId, assessmentId: evaluation.id }))) {
			return false;
		}
		if (loadingClassSubjects) {
			return false;
		}
		if (!isEdit && !academicContext.periodId) {
			return false;
		}
		if (title.trim().length === 0 || classSubjectId.length === 0) {
			return false;
		}
		if (!Number.isFinite(numericMax) || numericMax <= 0) {
			return false;
		}
		if (!Number.isFinite(numericCoef) || numericCoef <= 0) {
			return false;
		}
		if (isHomework) {
			return dueDate.length > 0;
		}
		return occurrenceDate.length > 0
			&& startTime.length > 0
			&& endTime.length > 0
			&& endTime > startTime;
	});
	let subjectLoadSeq = 0;
	async function handleClassChange(nextClassId: string) {
		classSubjectId = '';
		if (nextClassId === classId) {
			overrideSubjects = null;
			loadingClassSubjects = false;
			classSubjectId = evaluationsPage.subjectsFor(classId)[0]?.id ?? '';
			return;
		}
		const seq = ++subjectLoadSeq;
		loadingClassSubjects = true;
		overrideSubjects = [];
		try {
			const loaded = await evaluationsPage.loadSubjectsForClass(nextClassId);
			if (seq !== subjectLoadSeq)
				return;
			overrideSubjects = loaded;
			classSubjectId = loaded[0]?.id ?? '';
		}
		finally {
			if (seq === subjectLoadSeq)
				loadingClassSubjects = false;
		}
	}
	function resetForm() {
		selectedClassId = classId;
		overrideSubjects = null;
		loadingClassSubjects = false;
		if (evaluation) {
			title = evaluation.title;
			description = evaluation.description ?? '';
			attachments = evaluation.attachments.map(row => ({ ...row }));
			classSubjectId = evaluation.classSubjectId;
			maxScore = String(evaluation.outOf);
			coefficient = String(evaluation.coefficient);
			kind = evaluation.kind;
			dueDate = evaluation.dueDate ?? evaluation.date;
			if (evaluation.startsAt) {
				const start = isoToZonedDateAndTime(evaluation.startsAt, timeZone);
				occurrenceDate = start.date;
				startTime = start.time;
			}
			else {
				occurrenceDate = evaluation.date || todayDateInput();
				startTime = '09:00';
			}
			if (evaluation.endsAt) {
				endTime = isoToZonedDateAndTime(evaluation.endsAt, timeZone).time;
			}
			else {
				endTime = '10:00';
			}
			return;
		}
		title = '';
		description = '';
		attachments = [];
		classSubjectId = classSubjects[0]?.id ?? '';
		maxScore = '20';
		coefficient = '1';
		kind = 'quiz';
		dueDate = todayDateInput();
		occurrenceDate = todayDateInput();
		startTime = '09:00';
		endTime = '10:00';
	}
	$effect(() => {
		if (open && !wasOpen) {
			resetForm();
		}
		wasOpen = open;
	});
	$effect(() => {
		if (open && !classSubjectId && classSubjects[0]) {
			classSubjectId = classSubjects[0].id;
		}
	});
	async function submit() {
		if (!canSubmit) {
			return;
		}
		busy = true;
		try {
			if (evaluation) {
				const ok = await evaluationsPage.updateEvaluation({
					assessmentId: evaluation.id,
					classSubjectId,
					title,
					description,
					attachments,
					dueDate: isHomework ? dueDate : undefined,
					startsAt: isHomework ? null : civilDateTimeInTimeZoneToIso(occurrenceDate, startTime, timeZone),
					endsAt: isHomework ? null : civilDateTimeInTimeZoneToIso(occurrenceDate, endTime, timeZone),
					lessonSessionId: isHomework ? null : evaluation.lessonSessionId,
					maxScore: numericMax,
					coefficient: numericCoef,
					successMessage: get(t)('eval.updateSuccess', { title: title.trim() }),
				});
				if (ok) {
					open = false;
				}
				return;
			}
			const assessmentId = await evaluationsPage.createEvaluation({
				classGroupId: effectiveClassId,
				classSubjectId,
				title,
				description,
				attachments,
				maxScore: numericMax,
				coefficient: numericCoef,
				kind,
				dueAt: isHomework ? dueDate : undefined,
				startsAt: isHomework ? undefined : civilDateTimeInTimeZoneToIso(occurrenceDate, startTime, timeZone),
				endsAt: isHomework ? undefined : civilDateTimeInTimeZoneToIso(occurrenceDate, endTime, timeZone),
				successMessage: get(t)('eval.createSuccess', { title: title.trim() }),
			});
			if (assessmentId) {
				open = false;
				classSwitch?.applyMenuSwitchIfRequested();
				resetForm();
				if (effectiveClassId === classId) {
					onCreated?.(assessmentId);
				}
			}
		}
		finally {
			busy = false;
		}
	}
</script>

<FormModal
	bind:open
	title={isEdit ? $t('eval.editTitle') : $t('eval.createTitle')}
	description={isEdit ? evaluation?.title : $t('eval.createDescription')}
	submitLabel={$t('common.save')}
	busy={busy}
	submitDisabled={!canSubmit || attachments.some(row => !row.name.trim() || !row.size.trim())}
	onCancel={resetForm}
	onSubmit={submit}
>
	{#if !isEdit}
		<ClassContextSelector
			bind:this={classSwitch}
			bind:value={selectedClassId}
			routeClassId={classId}
			permission="ASSESSMENT_MANAGE"
			disabled={busy}
			onClassChange={handleClassChange}
		/>
	{/if}
	{#if loadingClassSubjects}
		<p role="status" class="text-sm text-muted-foreground">{$t('dataState.loading')}</p>
	{:else if classSubjects.length === 0}
		<p class="rounded-collection bg-secondary/40 p-3 text-sm text-muted-foreground">
			{$t('dataState.emptyDescription')}
		</p>
	{:else}
		<div class="space-y-1.5">
			<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
				{$t('eval.kind')}
			</Label>
			{#if isEdit}
				<div class="min-h-10 rounded-md border border-input bg-secondary/30 px-3 py-2 text-sm">
					{kindLabel}
				</div>
			{:else}
				<Select.Root
					type="single"
					value={kind}
					onValueChange={value => value && (kind = value as (typeof ASSESSMENT_KINDS)[number])}
				>
					<Select.Trigger>
						<Select.Value placeholder={$t('eval.kind')}>
							{kindLabel}
						</Select.Value>
					</Select.Trigger>
					<Select.Content class="z-[100]">
						{#each ASSESSMENT_KINDS as entry (entry)}
							<Select.Item value={entry} label={$t(`eval.kind.${entry}`)}>{$t(`eval.kind.${entry}`)}</Select.Item>
						{/each}
					</Select.Content>
				</Select.Root>
			{/if}
		</div>

		<div class="space-y-1.5">
			<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
				{$t('reportCards.subjects')}
			</Label>
			<Select.Root type="single" value={classSubjectId} onValueChange={value => value && (classSubjectId = value)}>
				<Select.Trigger data-testid="assessment-subject-select">
					<Select.Value placeholder={$t('reportCards.subjects')}>
						{selectedSubjectName || $t('reportCards.subjects')}
					</Select.Value>
				</Select.Trigger>
				<Select.Content class="z-[100]">
					{#each classSubjects as subject (subject.id)}
						<Select.Item data-testid={`assessment-subject-${subject.id}`} value={subject.id} label={catalogSubjectName(subject.name, $lang, subject.shortName)}>
							{catalogSubjectName(subject.name, $lang, subject.shortName)}
						</Select.Item>
					{/each}
				</Select.Content>
			</Select.Root>
		</div>

		<div class="space-y-1.5">
			<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
				{$t('hw.titleField')}
			</Label>
			<Input bind:value={title} />
		</div>

		<div class="space-y-1.5">
			<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
				{$t('hw.descriptionField')}
			</Label>
			<Textarea bind:value={description} rows={3} />
		</div>

		{#if isHomework}
			<div class="space-y-1.5">
				<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
					{$t('hw.due')}
				</Label>
				<Input type="date" bind:value={dueDate} />
			</div>
		{:else}
			<div class="space-y-1.5">
				<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
					{$t('eval.date')}
				</Label>
				<Input type="date" bind:value={occurrenceDate} />
			</div>
			<div class="grid gap-3 sm:grid-cols-2">
				<div class="space-y-1.5">
					<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
						{$t('eval.startTime')}
					</Label>
					<Input type="time" bind:value={startTime} />
				</div>
				<div class="space-y-1.5">
					<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
						{$t('eval.endTime')}
					</Label>
					<Input type="time" bind:value={endTime} />
				</div>
			</div>
		{/if}

		<div class="grid gap-3 sm:grid-cols-2">
			<div class="space-y-1.5">
				<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
					{$t('eval.maxScore')}
				</Label>
				<Input type="number" min="1" step="1" bind:value={maxScore} />
			</div>
			<div class="space-y-1.5">
				<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
					{$t('eval.coefficient')}
				</Label>
				<Input type="number" min="0.25" step="0.25" bind:value={coefficient} />
			</div>
		</div>
	{/if}

	<details><summary>{$t('profile.attachments')}</summary><AssessmentAttachmentsFields bind:attachments /></details>
</FormModal>
