<script lang="ts">
	import type { StudentBloodType } from '$lib/api/mutations/student-ops.payload';
	import type { Student } from '$lib/types/school';
	import { mapHealthProfiles } from '$lib/api/student-360-data';
	import FormModal from '$lib/components/ui/FormModal.svelte';
	import Label from '$lib/components/ui/label/label.svelte';
	import SelectField from '$lib/components/ui/SelectField.svelte';
	import Textarea from '$lib/components/ui/textarea/textarea.svelte';
	import { t } from '$lib/i18n';
	import { onMount, untrack } from 'svelte';
	import { get } from 'svelte/store';
	import { getStudentProfileTabState } from '../student-profile-tab.svelte';

	let { s, open = $bindable(false) }: {
		s: Student;
		open?: boolean;
	} = $props();
	const uid = $props.id();
	const profileTab = getStudentProfileTabState();
	const captured = untrack(() => profileTab.identity(s.id));
	const health = $derived(profileTab.healthFor(s.id));
	const BLOOD_TYPES: readonly StudentBloodType[] = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];
	let busy = $state(false);
	let bloodType = $state<StudentBloodType | ''>('');
	let allergiesText = $state('');
	let emergencyProtocols = $state('');
	function isBloodType(value: string): value is StudentBloodType {
		return BLOOD_TYPES.includes(value as StudentBloodType);
	}
	function resetForm() {
		const current = health?.bloodType?.trim() ?? '';
		bloodType = isBloodType(current) ? current : '';
		allergiesText = health?.allergiesText ?? health?.allergies?.join(', ') ?? '';
		emergencyProtocols = health?.emergencyProtocols ?? '';
	}
	onMount(resetForm);
	async function submit() {
		if (busy || captured !== profileTab.identity(s.id)) {
			return;
		}
		busy = true;
		try {
			const saved = await profileTab.performUpsertStudentHealthProfile({
				id: health?.id,
				studentId: s.id,
				bloodType: bloodType || null,
				allergies: allergiesText.trim() || null,
				emergencyProtocols: emergencyProtocols.trim() || null,
				successMessage: get(t)('student.healthSaved'),
			});
			if (!saved || captured !== profileTab.identity(s.id)) {
				return;
			}
			profileTab.seed(s.id, { health: mapHealthProfiles([saved])[s.id] });
			open = false;
		}
		finally {
			busy = false;
		}
	}
</script>

<FormModal
	bind:open
	contentClass="max-w-3xl"
	bodyClass="ui-student-health-form"
	title={$t('student.editHealth')}
	submitLabel={$t('common.save')}
	cancelLabel={$t('common.cancel')}
	{busy}
	onCancel={resetForm}
	onSubmit={submit}
>
	<div class="ui-student-health-fields grid gap-3">
		<div class="space-y-1.5">
			<Label for={`${uid}-bloodType`}>{$t('student.bloodType')}</Label>
			<SelectField id={`${uid}-bloodType`} bind:value={bloodType} class="w-full border bg-background">
				<option value="">{$t('profile.notProvided')}</option>
				{#each BLOOD_TYPES as type (type)}
					<option value={type}>{type}</option>
				{/each}
			</SelectField>
		</div>
		<div class="space-y-1.5">
			<Label for={`${uid}-allergiesText`}>{$t('student.allergies')}</Label>
			<Textarea id={`${uid}-allergiesText`} bind:value={allergiesText} rows={3} />
		</div>
		<div class="space-y-1.5">
			<Label for={`${uid}-emergencyProtocols`}>{$t('profile.health.emergencyProtocols')}</Label>
			<Textarea id={`${uid}-emergencyProtocols`} bind:value={emergencyProtocols} rows={4} />
		</div>
	</div>
</FormModal>
