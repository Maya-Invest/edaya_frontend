<script lang="ts">
	import type { PlanningEvent, Subject, TimetableSchedule, TimetableScheduleKind } from '$lib/types/school';
	import ClassContextSelector from '$lib/components/school/shared/ClassContextSelector.svelte';
	import Button from '$lib/components/ui/button/button.svelte';
	import DateInput from '$lib/components/ui/DateInput.svelte';
	import FormModal from '$lib/components/ui/FormModal.svelte';
	import Input from '$lib/components/ui/input/input.svelte';
	import Label from '$lib/components/ui/label/label.svelte';
	import * as Select from '$lib/components/ui/select';
	import { lang, t } from '$lib/i18n';
	import { catalogSubjectName } from '$lib/i18n/catalog-label';
	import { get } from 'svelte/store';
	import { getPlanningTimetableState } from '../planning-timetable-state.svelte';

	const actionState = getPlanningTimetableState();
	const DAYS: PlanningEvent['day'][] = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
	let { classId, weekStart, schedule, defaultScheduleKind = 'lesson', open = $bindable(false), disabled = false, title, hideTrigger = false, onSaved, subjects }: {
		classId: string;
		weekStart: Date;
		schedule?: TimetableSchedule;
		defaultScheduleKind?: TimetableScheduleKind;
		open?: boolean;
		disabled?: boolean;
		title?: string;
		hideTrigger?: boolean;
		onSaved?: () => Promise<void>;
		subjects: Subject[];
	} = $props();
	let busy = $state(false);
	let selectedClassId = $state('');
	let overrideSubjects = $state<Subject[] | null>(null);
	let loadingClassSubjects = $state(false);
	let classSwitch = $state<ClassContextSelector | null>(null);
	let isRecurring = $state(true);
	let specificDate = $state('');
	let wasOpen = $state(false);
	let scheduleTitle = $state('');
	let scheduleKind = $state<TimetableScheduleKind>('lesson');
	let classSubjectId = $state('');
	let day = $state<PlanningEvent['day']>('Mon');
	let startTime = $state('08:00');
	let endTime = $state('09:00');
	const isEdit = $derived(schedule !== undefined);
	const effectiveClassId = $derived(isEdit ? classId : (selectedClassId || classId));
	const routeSubjects = $derived(subjects.filter(subject => subject.classId === classId));
	const classSubjects = $derived(
		!isEdit && effectiveClassId !== classId ? (overrideSubjects ?? []) : routeSubjects,
	);
	const selectedSubjectName = $derived.by(() => {
		const subject = classSubjects.find(entry => entry.id === classSubjectId);
		return subject ? catalogSubjectName(subject.name, $lang, subject.shortName) : '';
	});
	const canSubmit = $derived.by(() => {
		return !loadingClassSubjects
			&& (isRecurring || Boolean(specificDate)) && scheduleTitle.trim().length > 0
			&& startTime.length > 0
			&& endTime.length > 0
			&& startTime < endTime
			&& classSubjectId.length > 0;
	});
	let subjectLoadSeq = 0;
	async function handleClassChange(nextClassId: string) {
		classSubjectId = '';
		if (nextClassId === classId) {
			overrideSubjects = null;
			loadingClassSubjects = false;
			classSubjectId = routeSubjects[0]?.id ?? '';
			return;
		}
		const seq = ++subjectLoadSeq;
		loadingClassSubjects = true;
		overrideSubjects = [];
		try {
			const loaded = await actionState.loadSubjectsForClass(nextClassId);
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
		if (schedule) {
			scheduleTitle = schedule.title;
			isRecurring = schedule.isRecurring;
			specificDate = schedule.specificDate?.slice(0, 10) ?? '';
			scheduleKind = schedule.scheduleKind;
			day = schedule.day;
			startTime = schedule.startTime;
			endTime = schedule.endTime;
			classSubjectId = schedule.classSubjectId ?? routeSubjects[0]?.id ?? '';
		}
		else {
			scheduleTitle = '';
			isRecurring = true;
			specificDate = '';
			scheduleKind = defaultScheduleKind;
			day = 'Mon';
			startTime = '08:00';
			endTime = '09:00';
			classSubjectId = routeSubjects[0]?.id ?? '';
		}
	}
	$effect(() => {
		if (open && !wasOpen) {
			resetForm();
		}
		wasOpen = open;
	});
	async function submit() {
		if (!canSubmit) {
			return;
		}
		busy = true;
		if (schedule) {
			const ok = await actionState.performUpdateSchedule({
				scheduleId: schedule.id,
				classGroupId: classId,
				scheduleKind,
				weekStart,
				isRecurring,
				specificDate,
				title: scheduleTitle,
				classSubjectId,
				day,
				startTime,
				endTime,
				successMessage: get(t)('planning.schedule.updateSuccess', { title: scheduleTitle.trim() }),
			});
			busy = false;
			if (ok) {
				await onSaved?.();
				open = false;
			}
		}
		else {
			const targetClassId = effectiveClassId;
			const scheduleId = await actionState.performCreateSchedule({
				classGroupId: targetClassId,
				scheduleKind,
				weekStart,
				isRecurring,
				specificDate,
				title: scheduleTitle,
				classSubjectId,
				day,
				startTime,
				endTime,
				successMessage: get(t)('planning.schedule.createSuccess', { title: scheduleTitle.trim() }),
			});
			busy = false;
			if (scheduleId) {
				if (targetClassId === classId) {
					await onSaved?.();
				}
				open = false;
				classSwitch?.applyMenuSwitchIfRequested();
				resetForm();
			}
		}
	}
</script>

{#if isEdit && !hideTrigger}
	<Button
		variant="outline"
		size="sm"
		class="text-xs"
		{disabled}
		{title}
		onclick={() => (open = true)}
	>
		{$t('common.edit')}
	</Button>
{/if}

<FormModal
	bind:open
	title={isEdit ? $t('planning.schedule.editTitle') : $t('planning.schedule.createTitle')}
	description={isEdit ? schedule?.title : $t('planning.schedule.createDescription')}
	submitLabel={$t('common.save')}
	busy={busy}
	submitDisabled={!canSubmit}
	onCancel={resetForm}
	onSubmit={submit}
>
	{#if !isEdit}
		<ClassContextSelector
			bind:this={classSwitch}
			bind:value={selectedClassId}
			routeClassId={classId}
			permission="TIMETABLE_MANAGE"
			onClassChange={handleClassChange}
		/>
	{/if}
	<label class="flex items-center gap-2"><input type="checkbox" bind:checked={isRecurring} />{$t('profile.isRecurring')}</label>
	{#if !isRecurring}
		<div class="space-y-1.5">
			<Label required class="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">{$t('profile.specificDate')}</Label>
			<DateInput bind:value={specificDate} required />
		</div>
	{/if}

	<div class="space-y-1.5">
		<Label class="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">
			{$t('drawer.title')}
		</Label>
		<Input bind:value={scheduleTitle} />
	</div>
	{#if classSubjects.length > 0}
		<div class="space-y-1.5">
			<Label class="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">
				{$t('drawer.subject')}
			</Label>
			<Select.Root type="single" value={classSubjectId} onValueChange={v => v && (classSubjectId = v)}>
				<Select.Trigger>
					<Select.Value placeholder={$t('drawer.subject')}>
						{selectedSubjectName}
					</Select.Value>
				</Select.Trigger>
				<Select.Content class="z-[100]">
					{#each classSubjects as subject (subject.id)}
						<Select.Item value={subject.id} label={catalogSubjectName(subject.name, $lang, subject.shortName)}>
							{catalogSubjectName(subject.name, $lang, subject.shortName)}
						</Select.Item>
					{/each}
				</Select.Content>
			</Select.Root>
		</div>
	{/if}
	<div class="space-y-1.5">
		<Label class="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">
			{$t('planning.day')}
		</Label>
		<Select.Root type="single" value={day} onValueChange={v => v && (day = v as PlanningEvent['day'])}>
			<Select.Trigger>
				<Select.Value placeholder={$t('planning.day')}>
					{$t(`day.full.${day}`)}
				</Select.Value>
			</Select.Trigger>
			<Select.Content class="z-[100]">
				{#each DAYS as d (d)}
					<Select.Item value={d} label={$t(`day.full.${d}`)}>{$t(`day.full.${d}`)}</Select.Item>
				{/each}
			</Select.Content>
		</Select.Root>
	</div>
	<div class="grid gap-3 sm:grid-cols-2">
		<div class="space-y-1.5">
			<Label class="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">
				{$t('drawer.start')}
			</Label>
			<Input type="time" bind:value={startTime} />
		</div>
		<div class="space-y-1.5">
			<Label class="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">
				{$t('drawer.end')}
			</Label>
			<Input type="time" bind:value={endTime} />
		</div>
	</div>
</FormModal>
