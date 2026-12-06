<script lang="ts">
	import type { AttendanceDay } from '$lib/types/school';
	import type { SessionAttendanceStatus } from '$lib/types/session-detail';
	import ClassContextSelector from '$lib/components/school/shared/ClassContextSelector.svelte';
	import Button from '$lib/components/ui/button/button.svelte';
	import DataState from '$lib/components/ui/DataState.svelte';
	import DateInput from '$lib/components/ui/DateInput.svelte';
	import FormModal from '$lib/components/ui/FormModal.svelte';
	import Label from '$lib/components/ui/label/label.svelte';
	import { t } from '$lib/i18n';
	import { getDirtyWork } from '$lib/interaction/dirty-work.svelte';
	import { onDestroy, onMount, untrack } from 'svelte';
	import { getAttendancePageState } from '../attendance-page.svelte';
	import { completeRollCall, validRollCallDate } from '../lib/roll-call';
	import AttendanceRosterEditor from './AttendanceRosterEditor.svelte';

	let { open = $bindable(false), onSaved }: { open?: boolean; onSaved: (day: AttendanceDay) => void } = $props();
	const attendancePage = getAttendancePageState();
	const dirtyWork = getDirtyWork();
	let selectedClassId = $state(untrack(() => attendancePage.classId));
	let classSwitch = $state<ClassContextSelector | null>(null);
	let date = $state(untrack(() => attendancePage.today));
	let marks = $state<Record<string, SessionAttendanceStatus>>({});
	let baseline = $state(untrack(() => JSON.stringify([date, marks])));
	let mounted = true;
	const activeClassNode = $derived(attendancePage.classNodeFor(selectedClassId));
	const canCreateForClass = $derived(attendancePage.canCreateFor(selectedClassId));
	const dirty = $derived(JSON.stringify([date, marks]) !== baseline);
	const existing = $derived(attendancePage.existingCreationDay?.date === date && attendancePage.existingCreationDay?.classId === selectedClassId ? attendancePage.existingCreationDay : attendancePage.daysFor(selectedClassId).find(day => day.date === date));
	const dateValid = $derived(validRollCallDate(date, attendancePage.today));
	const marked = $derived(attendancePage.roster.filter(row => marks[row.studentId]).length);
	const disabled = $derived(!canCreateForClass || attendancePage.rosterLoading || attendancePage.rosterError || !dateValid || !!existing || !completeRollCall(attendancePage.roster, marks));

	onMount(() => {
		void attendancePage.loadCreationRoster(selectedClassId);
	});
	onDestroy(() => {
		mounted = false;
		attendancePage.cancelRosterLoad();
	});

	function handleClassChange(nextClassId: string) {
		marks = {};
		baseline = JSON.stringify([date, marks]);
		void attendancePage.loadCreationRoster(nextClassId);
	}

	function openExisting(day: AttendanceDay) {
		if (dirtyWork)
			dirtyWork.request(() => onSaved(day));
		else onSaved(day);
	}

	async function submit() {
		if (disabled || attendancePage.creating) {
			return;
		}
		const submittedDraft = JSON.stringify([date, marks]);
		const saved = await attendancePage.createRollCall(date, marks, selectedClassId);
		if (saved && open && mounted) {
			baseline = submittedDraft;
			if (selectedClassId !== attendancePage.classId) {
				open = false;
				classSwitch?.applyMenuSwitchIfRequested();
			}
			else {
				onSaved(saved);
			}
		}
	}
</script>

<FormModal
	presentation="task"
	{dirty}
	bind:open
	title={$t('attendanceDay.createTitle')}
	description={$t('attendanceDay.createDescription', { name: activeClassNode?.name ?? '' })}
	submitLabel={$t('common.save')}
	cancelLabel={$t('common.cancel')}
	busy={attendancePage.creating}
	submitDisabled={disabled}
	onSubmit={submit}
>
	{#snippet navigation()}
		<div class="flex flex-wrap justify-between gap-2 text-sm">
			<p class="text-muted-foreground">{activeClassNode?.name} · {attendancePage.timeZone}</p>
			{#if attendancePage.rosterStatus === 'ready' && !existing}<p role="status" class="tabular-nums">{$t('attendanceTask.draftSummary', { recorded: marked, total: attendancePage.roster.length })}</p>{/if}
		</div>
	{/snippet}
	{#if attendancePage.creationOutcome === 'failed'}<p role="alert" class="text-sm text-destructive">{$t('attendanceDay.createFailed')}</p>{/if}
	<div class="grid max-w-2xl gap-4 sm:grid-cols-2">
		<ClassContextSelector
			bind:this={classSwitch}
			bind:value={selectedClassId}
			routeClassId={attendancePage.classId}
			permission="ATTENDANCE_RECORD"
			disabled={attendancePage.creating}
			onClassChange={handleClassChange}
		/>
		<div class="space-y-1.5">
			<Label required for="roll-call-date" class="text-xs font-medium uppercase tracking-wider text-muted-foreground">{$t('attendanceDay.date')}</Label>
			<DateInput id="roll-call-date" bind:value={date} max={attendancePage.today} disabled={attendancePage.creating || !canCreateForClass} aria-invalid={!dateValid} />
			{#if !dateValid}
				<p role="alert" class="text-sm text-destructive">{$t('attendanceDay.invalidDate')}</p>
			{/if}
		</div>
	</div>
	{#if !canCreateForClass}
		<DataState status={attendancePage.rosterStatus === 'unavailable' ? 'unavailable' : 'denied'} />
	{:else if existing && !attendancePage.creating}
		<div class="space-y-2 rounded-collection border border-border p-3">
			<p role="status" class="text-sm">{$t('attendanceDay.alreadyExists')}</p>
			<Button variant="outline" onclick={() => { openExisting(existing); }}>{$t('attendanceDay.openExisting')}</Button>
		</div>
	{:else if attendancePage.rosterStatus !== 'ready'}
		<DataState status={attendancePage.rosterStatus} errorMessage={$t('attendanceDay.rosterFailed')}
			emptyTitle={$t('planning.session.noStudents')} onRetry={() => void attendancePage.loadCreationRoster(selectedClassId)} />
	{:else}
		<AttendanceRosterEditor rows={attendancePage.roster} bind:marks disabled={attendancePage.creating} />
	{/if}
	{#snippet footer({ close, submit, busy, submitDisabled })}
		<Button data-testid="form-modal-cancel" variant="outline" onclick={close}>{$t('common.close')}</Button>
		<Button data-testid="form-modal-submit" onclick={submit} aria-busy={busy} pendingLabel={$t('form.saving')} disabled={busy || submitDisabled}>{$t('common.save')}</Button>
	{/snippet}
</FormModal>
