<script lang="ts">
	import type { SchoolYearEvent } from '$lib/types/school';
	import { academicContext } from '$lib/academic/context.svelte';
	import { Checkbox } from '$lib/components/ui/checkbox';
	import DateInput from '$lib/components/ui/DateInput.svelte';
	import FormModal from '$lib/components/ui/FormModal.svelte';
	import Input from '$lib/components/ui/input/input.svelte';
	import Label from '$lib/components/ui/label/label.svelte';
	import * as Select from '$lib/components/ui/select';
	import Textarea from '$lib/components/ui/textarea/textarea.svelte';
	import { clampDateInput, formatDateInput, todayDateInput } from '$lib/date/format';
	import { t } from '$lib/i18n';
	import { get } from 'svelte/store';
	import { getCalendarPageState } from '../calendar-page.svelte';

	const calendarPage = getCalendarPageState();

	const EVENT_TYPES: SchoolYearEvent['type'][] = ['holiday', 'vacation', 'closure', 'ceremony'];

	let {
		event,
		open = $bindable(false),
		onOpenChange,
	}: {
		event?: SchoolYearEvent;
		open?: boolean;
		onOpenChange?: (open: boolean) => void;
	} = $props();

	let busy = $state(false);
	let validationError = $state('');
	let eventTitle = $state('');
	let description = $state('');
	let date = $state('');
	let endDate = $state('');
	let startTime = $state('');
	let endTime = $state('');
	let location = $state('');
	let type = $state<SchoolYearEvent['type']>('holiday');
	let blocksTimetable = $state(true);
	let scoped = $state(false);
	let selectedClasses = $state<string[]>([]);

	const showBlocksTimetable = $derived(type !== 'ceremony');
	const yearStart = $derived(formatDateInput(academicContext.year?.startDate));
	const yearEnd = $derived(formatDateInput(academicContext.year?.endDate));
	const defaultEventDate = $derived(clampDateInput(todayDateInput(), yearStart, yearEnd));
	const resolvedDate = $derived(clampDateInput(date, yearStart, yearEnd));
	const resolvedEndDate = $derived(clampDateInput(endDate || date, yearStart, yearEnd));

	function dateInAcademicYear(value: string): boolean {
		const civil = formatDateInput(value);
		if (!civil) {
			return false;
		}
		if (yearStart && civil < yearStart) {
			return false;
		}
		if (yearEnd && civil > yearEnd) {
			return false;
		}
		return true;
	}

	function defaultBlocksTimetable(eventType: SchoolYearEvent['type']): boolean {
		return eventType !== 'ceremony';
	}

	const isEdit = $derived(event !== undefined);
	const timeRangeValid = $derived.by(() => {
		if (endTime && !startTime)
			return false;
		if (startTime && endTime && resolvedDate === resolvedEndDate && endTime <= startTime)
			return false;
		return true;
	});
	const canSubmit = $derived.by(() => {
		if (eventTitle.trim().length === 0) {
			return false;
		}
		if (!yearStart || !yearEnd) {
			return false;
		}
		if (!dateInAcademicYear(resolvedDate) || !dateInAcademicYear(resolvedEndDate)) {
			return false;
		}
		if (!timeRangeValid) {
			return false;
		}
		return !scoped || selectedClasses.length > 0;
	});

	function resetForm() {
		validationError = '';
		if (event) {
			eventTitle = event.title;
			description = event.description;
			date = event.date;
			endDate = event.endDate ?? event.date;
			startTime = event.startTime ?? '';
			endTime = event.endTime ?? '';
			location = event.location ?? '';
			type = event.type;
			blocksTimetable = event.blocksTimetable ?? defaultBlocksTimetable(event.type);
			scoped = event.scope !== 'all';
			selectedClasses = event.scope === 'all' ? [] : [...event.scope];
		}
		else {
			eventTitle = '';
			description = '';
			date = defaultEventDate;
			endDate = defaultEventDate;
			startTime = '';
			endTime = '';
			location = '';
			type = 'holiday';
			blocksTimetable = true;
			scoped = false;
			selectedClasses = [];
		}
	}

	let wasOpen = false;

	$effect(() => {
		if (open && !wasOpen) {
			resetForm();
		}
		wasOpen = open;
	});

	function toggleClass(id: string) {
		selectedClasses = selectedClasses.includes(id)
			? selectedClasses.filter(c => c !== id)
			: [...selectedClasses, id];
	}

	function scopeValue(): SchoolYearEvent['scope'] {
		if (!scoped) {
			return 'all';
		}
		return selectedClasses;
	}

	async function submit() {
		validationError = '';
		if (!timeRangeValid) {
			validationError = get(t)('calendar.invalidTimeRange');
			return;
		}
		if (!canSubmit) {
			validationError = get(t)('form.invalid');
			return;
		}

		busy = true;
		try {
			if (event) {
				const ok = await calendarPage.updateCalendarEvent({
					eventId: event.id,
					linkedIds: event.linkedIds,
					title: eventTitle,
					description,
					date: resolvedDate,
					endDate: resolvedEndDate,
					startTime: startTime.trim() || null,
					endTime: endTime.trim() || null,
					location: location.trim() || null,
					type,
					blocksTimetable,
					scope: scopeValue(),
					successMessage: get(t)('calendar.updateSuccess', { title: eventTitle.trim() }),
				});
				if (ok) {
					open = false;
					onOpenChange?.(false);
				}
			}
			else {
				const eventId = await calendarPage.createCalendarEvent({
					title: eventTitle,
					description,
					date: resolvedDate,
					endDate: resolvedEndDate,
					startTime: startTime.trim() || null,
					endTime: endTime.trim() || null,
					location: location.trim() || null,
					type,
					blocksTimetable,
					scope: scopeValue(),
					successMessage: get(t)('calendar.createSuccess', { title: eventTitle.trim() }),
				});
				if (eventId) {
					open = false;
					onOpenChange?.(false);
					resetForm();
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
	{onOpenChange}
	title={isEdit ? $t('calendar.editTitle') : $t('calendar.createTitle')}
	description={isEdit ? event?.title : $t('calendar.createDescription')}
	submitLabel={$t('common.save')}
	busy={busy}
	onCancel={resetForm}
	onSubmit={submit}
>
	<div class="space-y-1.5">
		<Label required class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
			{$t('drawer.title')}
		</Label>
		<Input bind:value={eventTitle} required />
	</div>
	<div class="grid gap-3 sm:grid-cols-2">
		<div class="space-y-1.5">
			<Label required class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
				{$t('drawer.start')}
			</Label>
			<DateInput
				min={yearStart || undefined}
				max={yearEnd || undefined}
				bind:value={() => resolvedDate, next => (date = next)}
			/>
		</div>
		<div class="space-y-1.5">
			<Label required class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
				{$t('drawer.end')}
			</Label>
			<DateInput
				min={yearStart || undefined}
				max={yearEnd || undefined}
				bind:value={() => resolvedEndDate, next => (endDate = next)}
			/>
		</div>
	</div>
	<div class="grid gap-3 sm:grid-cols-2">
		<div class="space-y-1.5">
			<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
				{$t('calendar.startTimeOptional')}
			</Label>
			<Input type="time" bind:value={startTime} />
		</div>
		<div class="space-y-1.5">
			<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
				{$t('calendar.endTimeOptional')}
			</Label>
			<Input type="time" bind:value={endTime} />
		</div>
	</div>
	<div class="space-y-1.5">
		<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
			{$t('calendar.locationOptional')}
		</Label>
		<Input bind:value={location} maxlength={200} placeholder={$t('calendar.locationPlaceholder')} />
	</div>
	{#if validationError}
		<p role="alert" class="rounded-lg border border-destructive/30 bg-destructive/5 px-3 py-2 text-sm text-destructive">{validationError}</p>
	{/if}
	<div class="space-y-1.5">
		<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
			{$t('cal.typeLabel')}
		</Label>
		<Select.Root
			type="single"
			value={type}
			onValueChange={(v) => {
				if (!v) {
					return;
				}
				const nextType = v as SchoolYearEvent['type'];
				type = nextType;
				if (nextType === 'ceremony') {
					blocksTimetable = false;
				}
			}}
		>
			<Select.Trigger>
				<Select.Value>
					{$t(`calType.${type}`)}
				</Select.Value>
			</Select.Trigger>
			<Select.Content class="z-[100]">
				{#each EVENT_TYPES as eventType (eventType)}
					<Select.Item value={eventType} label={$t(`calType.${eventType}`)}>
						{$t(`calType.${eventType}`)}
					</Select.Item>
				{/each}
			</Select.Content>
		</Select.Root>
	</div>

	{#if showBlocksTimetable}
		<div class="space-y-3 rounded-collection border border-border bg-secondary/30 p-3">
			<label class="flex cursor-pointer items-center gap-2 text-sm font-medium">
				<Checkbox
					checked={blocksTimetable}
					onCheckedChange={v => (blocksTimetable = v === true)}
				/>
				{$t('calendar.blocksTimetableLabel')}
			</label>
			<p class="text-xs text-muted-foreground">
				{$t('calendar.blocksTimetableHint')}
			</p>
		</div>
	{:else}
		<p class="text-xs text-muted-foreground">
			{$t('calendar.blocksTimetableCeremonyHint')}
		</p>
	{/if}

	<div class="space-y-3 rounded-collection border border-border bg-secondary/30 p-3">
		<label class="flex cursor-pointer items-center gap-2 text-sm font-medium">
			<Checkbox checked={scoped} onCheckedChange={v => (scoped = v === true)} />
			{$t('calendar.scopedLabel')}
		</label>
		<p class="text-xs text-muted-foreground">
			{scoped ? $t('calendar.scopedHint') : $t('calendar.allClassesHint')}
		</p>
		{#if scoped}
			<div class="grid grid-cols-2 gap-2 pt-1">
				{#each academicContext.classes as c (c.id)}
					<label
						class="flex cursor-pointer items-center gap-2 rounded-collection border border-border bg-card px-2.5 py-1.5 text-xs"
					>
						<Checkbox
							checked={selectedClasses.includes(c.id)}
							onCheckedChange={() => toggleClass(c.id)}
						/>
						<span class="font-medium">{c.name}</span>
						<span class="text-muted-foreground">· {c.level}</span>
					</label>
				{/each}
			</div>
		{/if}
	</div>

	<div class="space-y-1.5">
		<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
			{$t('drawer.notes')}
		</Label>
		<Textarea bind:value={description} rows={4} />
	</div>
</FormModal>
