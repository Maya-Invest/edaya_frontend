<script lang="ts">
	import type { PersonKind } from '$lib/people-profile-fields';
	import DateInput from '$lib/components/ui/DateInput.svelte';
	import Input from '$lib/components/ui/input/input.svelte';
	import Label from '$lib/components/ui/label/label.svelte';
	import SelectField from '$lib/components/ui/SelectField.svelte';
	import { t } from '$lib/i18n';
	import { PERSON_PROFILE_FIELDS } from '$lib/people-profile-fields';
	import IdentifierCorrection from '$lib/smart-components/human-identifier/IdentifierCorrection.svelte';

	let { kind, values = $bindable({}), exclude = [], entityId }: {
		kind: PersonKind;
		values?: Record<string, string>;
		exclude?: string[];
		entityId?: string;
	} = $props();

	const STANDARD_GENDERS = ['M', 'F'] as const;
</script>
<div class="grid gap-3 sm:grid-cols-2">
	{#each PERSON_PROFILE_FIELDS[kind].filter(field => !exclude.includes(field.key)) as field (field.key)}
		<div class="space-y-1.5">
			<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">{$t(field.labelKey)}</Label>
			{#if field.key === 'gender'}
				{@const currentGender = values.gender ?? ''}
				<SelectField
					value={currentGender}
					onchange={event => values.gender = event.currentTarget.value}
					class="w-full border bg-background"
					aria-label={$t(field.labelKey)}
				>
					<option value="">{$t('profile.gender.unspecified')}</option>
					<option value="M">{$t('profile.gender.male')}</option>
					<option value="F">{$t('profile.gender.female')}</option>
					{#if currentGender && !STANDARD_GENDERS.includes(currentGender as 'M' | 'F')}
						<option value={currentGender}>{currentGender}</option>
					{/if}
				</SelectField>
			{:else if field.type === 'date'}
				<DateInput
					value={values[field.key] ?? ''}
					oninput={next => values[field.key] = next}
					onchange={next => values[field.key] = next}
					aria-label={$t(field.labelKey)}
				/>
			{:else}
				<Input readonly={field.key === 'identifier'} type={field.type ?? 'text'} value={values[field.key] ?? ''} oninput={event => values[field.key] = event.currentTarget.value} />
			{/if}
		</div>
		{#if field.key === 'identifier' && entityId}<IdentifierCorrection {kind} {entityId} identifier={values.identifier ?? ''} onCorrected={value => values.identifier = value} />{/if}
	{/each}
</div>
