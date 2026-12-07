<script lang="ts">
	import type { GuardianRelationshipFields } from '$lib/smart-components/guardian-relationship/guardian-relationship-state.svelte';
	import Checkbox from '$lib/components/ui/checkbox/checkbox.svelte';
	import Label from '$lib/components/ui/label/label.svelte';
	import SelectField from '$lib/components/ui/SelectField.svelte';
	import Textarea from '$lib/components/ui/textarea/textarea.svelte';
	import { t } from '$lib/i18n';
	import { guardianRelationshipDraft } from '$lib/smart-components/guardian-relationship/guardian-relationship-state.svelte';

	let { fields = $bindable(guardianRelationshipDraft()), takenPriorities = [] }: {
		fields?: GuardianRelationshipFields;
		takenPriorities?: readonly number[];
	} = $props();
	const flags = ['isPrimary', 'isBillingContact', 'legalGuardian', 'canPickup', 'receivesAcademicReports', 'receivesAttendanceAlerts'] as const;
	const STANDARD_RELATIONSHIPS = [
		{ value: 'mother', labelKey: 'profile.relationship.mother' },
		{ value: 'father', labelKey: 'profile.relationship.father' },
		{ value: 'legal_guardian', labelKey: 'profile.relationship.legalGuardian' },
		{ value: 'grandparent', labelKey: 'profile.relationship.grandparent' },
		{ value: 'parent', labelKey: 'profile.relationship.parent' },
		{ value: 'other', labelKey: 'profile.relationship.other' },
	] as const;
	const PRIORITY_OPTIONS = [1, 2, 3, 4, 5] as const;
	const currentRelationship = $derived((fields.relationship ?? '').trim());
	const hasCustomRelationship = $derived(
		currentRelationship.length > 0 && !STANDARD_RELATIONSHIPS.some(option => option.value === currentRelationship),
	);
	const currentPriority = $derived(fields.emergencyContactPriority ?? null);
	const priorityChoices = $derived(
		currentPriority && !PRIORITY_OPTIONS.includes(currentPriority as 1 | 2 | 3 | 4 | 5)
			? [...PRIORITY_OPTIONS, currentPriority].sort((a, b) => a - b)
			: [...PRIORITY_OPTIONS],
	);
</script>

<div class="space-y-4">
	<div class="space-y-1.5">
		<Label required class="text-xs font-medium uppercase tracking-wider text-muted-foreground">{$t('profile.relationship')}</Label>
		<SelectField
			value={currentRelationship || 'parent'}
			onchange={event => fields.relationship = event.currentTarget.value}
			class="w-full border bg-background"
			aria-label={$t('profile.relationship')}
		>
			{#each STANDARD_RELATIONSHIPS as option (option.value)}
				<option value={option.value}>{$t(option.labelKey)}</option>
			{/each}
			{#if hasCustomRelationship}
				<option value={currentRelationship}>{currentRelationship}</option>
			{/if}
		</SelectField>
	</div>

	<div class="grid gap-3 rounded-collection border border-border/80 bg-secondary/20 p-3 sm:grid-cols-2">
		{#each flags as field (field)}
			<Label class="flex min-h-8 cursor-pointer items-center gap-2 text-sm font-normal">
				<Checkbox checked={fields[field] ?? false} onCheckedChange={value => fields[field] = value === true} />
				<span>{$t(`profile.${field}`)}</span>
			</Label>
		{/each}
	</div>

	<div class="space-y-1.5">
		<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">{$t('profile.emergencyPriority')}</Label>
		<SelectField
			value={currentPriority === null ? '' : String(currentPriority)}
			onchange={event => fields.emergencyContactPriority = event.currentTarget.value ? Number(event.currentTarget.value) : null}
			class="w-full border bg-background"
			aria-label={$t('profile.emergencyPriority')}
		>
			<option value="">{$t('profile.notProvided')}</option>
			{#each priorityChoices as level (level)}
				{@const taken = takenPriorities.includes(level) && currentPriority !== level}
				<option value={String(level)} disabled={taken}>
					{taken ? `${level} (${$t('profile.priorityTaken')})` : String(level)}
				</option>
			{/each}
		</SelectField>
	</div>

	<div class="space-y-1.5">
		<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">{$t('profile.contactRestrictions')}</Label>
		<Textarea
			value={fields.contactRestrictions ?? ''}
			placeholder={$t('profile.contactRestrictionsPlaceholder')}
			oninput={event => fields.contactRestrictions = event.currentTarget.value || null}
		/>
		<p class="text-xs text-muted-foreground">{$t('profile.contactRestrictionsHint')}</p>
	</div>

	<div class="space-y-1.5">
		<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">{$t('profile.notes')}</Label>
		<Textarea value={fields.notes ?? ''} oninput={event => fields.notes = event.currentTarget.value || null} />
	</div>
</div>
