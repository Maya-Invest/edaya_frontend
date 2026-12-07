<script lang="ts">
	import type { ClassNode } from '$lib/types/school';
	import PersonProfileFields from '$lib/components/school/shared/PersonProfileFields.svelte';
	import DateInput from '$lib/components/ui/DateInput.svelte';
	import FormModal from '$lib/components/ui/FormModal.svelte';
	import Input from '$lib/components/ui/input/input.svelte';
	import Label from '$lib/components/ui/label/label.svelte';
	import * as Select from '$lib/components/ui/select';
	import { t } from '$lib/i18n';
	import { personFieldDraft } from '$lib/people-profile-fields';
	import IdentifierInput from '$lib/smart-components/human-identifier/IdentifierInput.svelte';
	import { get } from 'svelte/store';
	import { getStudentsPageState } from '../students-page.svelte';

	let { hierarchy, defaultClassGroupId, open = $bindable(false), onOpenChange, onCreated, createStudent }: {
		hierarchy: {
			level: string;
			classes: ClassNode[];
		}[];
		defaultClassGroupId?: string;
		open?: boolean;
		onOpenChange?: (open: boolean) => void;
		onCreated?: (studentId: string) => void;
		createStudent?: (input: {
			firstName: string;
			profile?: Record<string, string>;
			lastName: string;
			classGroupId: string;
			birthDate?: string;
			successMessage?: string;
		}) => Promise<string | null>;
	} = $props();
	const studentsPage = getStudentsPageState();
	let busy = $state(false);
	let additional = $state<Record<string, string>>(personFieldDraft('student'));
	let firstName = $state('');
	let lastName = $state('');
	let birthDate = $state('');
	let classGroupId = $state('');
	let validationError = $state('');
	let wasOpen = $state(false);
	const classOptions = $derived(hierarchy.flatMap(group => group.classes.map((classNode) => {
		const suffix = [classNode.level, group.level]
			.map(part => part?.trim() ?? '')
			.filter((part, idx, list) => part.length > 0 && list.indexOf(part) === idx)
			.join(' · ');
		return {
			id: classNode.id,
			label: suffix ? `${classNode.name} · ${suffix}` : classNode.name,
		};
	})));
	const selectedClassLabel = $derived(classOptions.find(option => option.id === classGroupId)?.label ?? '');
	function defaultClassId() {
		if (defaultClassGroupId && classOptions.some(option => option.id === defaultClassGroupId))
			return defaultClassGroupId;
		return classOptions[0]?.id ?? '';
	}
	function resetForm() {
		additional = personFieldDraft('student');
		firstName = '';
		lastName = '';
		birthDate = '';
		classGroupId = defaultClassId();
		validationError = '';
	}
	function handleClassChange(value: string | undefined) {
		if (value) {
			classGroupId = value;
			validationError = '';
		}
	}
	$effect(() => {
		if (open && !wasOpen)
			resetForm();
		wasOpen = open;
	});
	async function submit() {
		validationError = '';
		if (!firstName.trim() || !lastName.trim()) {
			validationError = get(t)('form.invalid');
			return;
		}
		if (!classGroupId) {
			validationError = get(t)('student.selectClass');
			return;
		}
		busy = true;
		try {
			const fullName = `${firstName.trim()} ${lastName.trim()}`;
			const resolvedCreateStudent = createStudent ?? (input => studentsPage.createStudent(input));
			const studentId = await resolvedCreateStudent({
				profile: additional,
				firstName,
				lastName,
				classGroupId,
				birthDate,
				successMessage: get(t)('student.createSuccess', { name: fullName }),
			});
			if (studentId) {
				open = false;
				onCreated?.(studentId);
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
	title={$t('student.createTitle')}
	description={$t('student.createDescription')}
	submitLabel={$t('students.newStudent')}
	busy={busy}
	onCancel={resetForm}
	onSubmit={submit}
>
	<IdentifierInput bind:profile={additional} />
	<div class="grid gap-3 sm:grid-cols-2">
		<div class="space-y-1.5">
			<Label required class="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">
				{$t('common.firstName')}
			</Label>
			<Input bind:value={firstName} required autocomplete="given-name" aria-label={$t('common.firstName')} />
		</div>
		<div class="space-y-1.5">
			<Label required class="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">
				{$t('common.lastName')}
			</Label>
			<Input bind:value={lastName} required autocomplete="family-name" aria-label={$t('common.lastName')} />
		</div>
	</div>
	<div class="space-y-1.5">
		<Label class="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">
			{$t('drawer.birthDate')}
		</Label>
		<DateInput bind:value={birthDate} aria-label={$t('drawer.birthDate')} />
	</div>
	<div class="space-y-1.5">
		<Label required class="text-[11px] font-medium uppercase tracking-wider text-muted-foreground">
			{$t('students.class')}
		</Label>
		{#if classOptions.length === 0}
			<p class="rounded-md border border-border bg-secondary/30 px-3 py-2 text-sm text-muted-foreground">
				{$t('student.noClassesAvailable')}
			</p>
		{:else}
			<Select.Root type="single" value={classGroupId} onValueChange={handleClassChange}>
				<Select.Trigger aria-label={$t('students.class')}>
					<Select.Value placeholder={$t('student.selectClass')}>
						{selectedClassLabel}
					</Select.Value>
				</Select.Trigger>
				<Select.Content class="z-[100]">
					{#each classOptions as option (option.id)}
						<Select.Item value={option.id} label={option.label}>
							{option.label}
						</Select.Item>
					{/each}
				</Select.Content>
			</Select.Root>
		{/if}
	</div>
	{#if validationError}
		<p role="alert" class="rounded-lg border border-destructive/30 bg-destructive/5 px-3 py-2 text-sm text-destructive">{validationError}</p>
	{/if}
	<details class="space-y-3"><summary class="cursor-pointer text-sm font-medium">{$t('profile.additionalFields')}</summary><PersonProfileFields kind="student" bind:values={additional} exclude={['identifier']} /></details>
</FormModal>
