<script lang="ts">
	import type { ClassNode } from '$lib/types/school';
	import { academicContext } from '$lib/academic/context.svelte';
	import { sortGradeLevels } from '$lib/academic/grade-level-sort';
	import { suggestNextClassName } from '$lib/academic/next-class-name';
	import { formatPersonName } from '$lib/api/teacher-display';
	import ShortNameField from '$lib/components/school/shared/ShortNameField.svelte';
	import FormModal from '$lib/components/ui/FormModal.svelte';
	import Input from '$lib/components/ui/input/input.svelte';
	import SelectField from '$lib/components/ui/SelectField.svelte';
	import { t } from '$lib/i18n';
	import { hasPermission } from '$lib/permissions';
	import StaffPicker from '$lib/smart-components/staff-picker/StaffPicker.svelte';
	import { get } from 'svelte/store';
	import { getClassesPageState } from '../classes-page.svelte';

	let {
		classGroup,
		defaultGradeLevelId,
		open = $bindable(false),
	}: {
		classGroup?: ClassNode;
		defaultGradeLevelId?: string;
		open?: boolean;
	} = $props();

	const classesPage = getClassesPageState();

	let busy = $state(false);
	let name = $state('');
	let shortName = $state('');
	let gradeLevelId = $state(academicContext.gradeLevels[0]?.id ?? 'gl-6');
	let capacity = $state('');
	let attendanceMode = $state<ClassNode['attendanceMode']>('session');
	let homeroomStaffId = $state('');
	let homeroomTeacherId = $state('');
	let initialHomeroomTeacherId = $state('');
	/** Once the user types a name, changing the grade level stops overwriting it. */
	let nameEdited = $state(false);
	let wasOpen = false;

	const isEdit = $derived(classGroup !== undefined);
	const sortedLevels = $derived(sortGradeLevels(academicContext.gradeLevels));
	const staff = $derived(classesPage.staff);
	const teachers = $derived(classesPage.teachers);
	const canAssignTeacher = $derived(hasPermission('STAFF_MANAGE'));
	const canSubmit = $derived(name.trim().length > 0);

	function suggestedNameFor(levelId: string): string {
		const level = academicContext.gradeLevelById(levelId);
		if (!level) {
			return '';
		}
		const siblingNames = academicContext.classes
			.filter(entry => entry.gradeLevelId === levelId)
			.map(entry => entry.name);
		return suggestNextClassName(level.shortName, siblingNames);
	}

	function resetForm() {
		nameEdited = false;
		if (classGroup) {
			name = classGroup.name;
			shortName = classGroup?.shortName ?? classGroup?.name ?? '';
			gradeLevelId = classGroup.gradeLevelId;
			capacity = classGroup.capacity != null ? String(classGroup.capacity) : '';
			attendanceMode = classGroup.attendanceMode;
			homeroomStaffId = classGroup.homeroomStaffId ?? '';
			homeroomTeacherId = '';
			initialHomeroomTeacherId = '';
		}
		else {
			gradeLevelId = defaultGradeLevelId ?? academicContext.gradeLevels[0]?.id ?? '';
			name = suggestedNameFor(gradeLevelId);
			shortName = '';
			capacity = '';
			attendanceMode = 'session';
			homeroomStaffId = '';
			homeroomTeacherId = '';
			initialHomeroomTeacherId = '';
		}
	}

	function onGradeLevelChange(event: Event) {
		gradeLevelId = (event.currentTarget as HTMLSelectElement).value;
		if (!isEdit && !nameEdited) {
			name = suggestedNameFor(gradeLevelId);
			shortName = '';
		}
	}

	$effect(() => {
		if (open && !wasOpen) {
			resetForm();
			if (canAssignTeacher) {
				void classesPage.loadTeachersDirectory();
				if (classGroup) {
					const targetClass = classGroup;
					void classesPage.resolveHomeroomTeacherId(targetClass.id, targetClass.academicYearId).then((id) => {
						homeroomTeacherId = id;
						initialHomeroomTeacherId = id;
					});
				}
			}
		}
		wasOpen = open;
	});

	async function submit() {
		if (!canSubmit || busy) {
			return;
		}

		busy = true;
		try {
			const trimmedName = name.trim();
			const rawCapacity
				= capacity === '' ? null : Number(capacity);
			const parsedCapacity
				= rawCapacity == null || Number.isNaN(rawCapacity) || rawCapacity <= 0
					? null
					: rawCapacity;
			if (classGroup) {
				const ok = await classesPage.updateClassGroup({
					classGroupId: classGroup.id,
					name: trimmedName,
					shortName,
					capacity: parsedCapacity,
					attendanceMode,
					homeroomStaffId: homeroomStaffId || null,
					successMessage: get(t)('classGroups.toastUpdated', { name: trimmedName }),
				});
				if (ok) {
					if (canAssignTeacher && homeroomTeacherId !== initialHomeroomTeacherId) {
						await classesPage.setHomeroomTeacher({
							classGroupId: classGroup.id,
							academicYearId: classGroup.academicYearId,
							teacherId: homeroomTeacherId || null,
						});
					}
					open = false;
				}
			}
			else {
				const ok = await classesPage.createClassGroup({
					name: trimmedName,
					shortName,
					gradeLevelId,
					capacity: parsedCapacity,
					attendanceMode,
					homeroomStaffId: homeroomStaffId || null,
					successMessage: get(t)('classGroups.toastCreated', { name: trimmedName }),
				});
				if (ok) {
					open = false;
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
	title={isEdit ? $t('classGroups.edit') : $t('classGroups.add')}
	description={isEdit ? classGroup?.name : undefined}
	submitLabel={$t('academic.save')}
	cancelLabel={$t('academic.cancel')}
	busy={busy}
	submitDisabled={!canSubmit}
	onCancel={resetForm}
	onSubmit={submit}
>
	<div class="grid gap-4 sm:grid-cols-2">
		<label class="space-y-1.5 text-sm sm:col-span-2">
			<span class="text-muted-foreground">{$t('classGroups.name')}</span>
			<Input
				bind:value={name}
				oninput={() => (nameEdited = true)}
				class="rounded-collection"
				required
			/>
		</label>
		<label class="space-y-1.5 text-sm">
			<span class="text-muted-foreground">{$t('classGroups.gradeLevel')}</span>
			<SelectField
				value={gradeLevelId}
				onchange={onGradeLevelChange}
				disabled={isEdit || Boolean(defaultGradeLevelId)}
				class="control-focus flex w-full border border-input bg-background text-sm shadow-sm disabled:cursor-not-allowed disabled:opacity-60"
			>
				{#each sortedLevels as level (level.id)}
					<option value={level.id}>{level.name}{level.cycle ? ` · ${level.cycle}` : ''}</option>
				{/each}
			</SelectField>
		</label>
		<label class="space-y-1.5 text-sm">
			<span class="text-muted-foreground">{$t('classGroups.capacity')}</span>
			<Input type="number" min="1" bind:value={capacity} />
		</label>
		<label class="space-y-1.5 text-sm sm:col-span-2">
			<span class="text-muted-foreground">{$t('classGroups.attendanceMode')}</span>
			<SelectField
				bind:value={attendanceMode}
				class="control-focus flex w-full border border-input bg-background text-sm shadow-sm"
			>
				<option value="session">{$t('classGroups.attendanceMode.session')}</option>
				<option value="daily">{$t('classGroups.attendanceMode.daily')}</option>
			</SelectField>
		</label>
		{#if isEdit && canAssignTeacher}
			<label class="space-y-1.5 text-sm sm:col-span-2">
				<span class="text-muted-foreground">{$t('classGroups.portalHomeroomTeacher')}</span>
				<SelectField
					bind:value={homeroomTeacherId}
					class="control-focus flex w-full border border-input bg-background text-sm shadow-sm"
				>
					<option value="">{$t('classGroups.noHomeroomTeacher')}</option>
					{#each teachers as teacher (teacher.id)}
						<option value={teacher.id}>{formatPersonName(teacher.firstName, teacher.lastName)}</option>
					{/each}
				</SelectField>
			</label>
		{/if}
		<div class="space-y-1.5 text-sm sm:col-span-2">
			<span class="text-muted-foreground">{$t('classGroups.staffCoordinator')}</span>
			<StaffPicker active bind:value={homeroomStaffId} {staff} class="w-full" />
		</div>
	</div>
	<ShortNameField name={name} bind:value={shortName} creating={!isEdit} />
</FormModal>
