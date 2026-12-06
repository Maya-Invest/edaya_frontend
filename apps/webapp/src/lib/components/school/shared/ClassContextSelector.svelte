<script lang="ts">
	import type { PermissionCode } from '$lib/auth/types';
	import { page } from '$app/stores';
	import { academicContext } from '$lib/academic/context.svelte';
	import Button from '$lib/components/ui/button/button.svelte';
	import * as Dialog from '$lib/components/ui/dialog';
	import Label from '$lib/components/ui/label/label.svelte';
	import SelectField from '$lib/components/ui/SelectField.svelte';
	import { t } from '$lib/i18n';
	import { appGoto } from '$lib/navigation/app-navigation';
	import { replaceClassIdInHref } from '$lib/navigation/class-route-switch';
	import { hasPermission } from '$lib/permissions';

	let {
		value = $bindable(''),
		routeClassId,
		permission,
		disabled = false,
		switchMenuOnSave = $bindable(false),
		onClassChange,
	}: {
		value?: string;
		routeClassId: string;
		permission?: PermissionCode;
		disabled?: boolean;
		switchMenuOnSave?: boolean;
		onClassChange?: (nextClassId: string) => void;
	} = $props();

	let pendingClassId = $state<string | null>(null);
	const confirmOpen = $derived(pendingClassId !== null);

	const selectableClasses = $derived(
		(academicContext.classes ?? []).filter((cls) => {
			if (cls.id === routeClassId || cls.id === value || !permission)
				return true;
			return hasPermission(permission, { classId: cls.id });
		}),
	);

	const pendingClassName = $derived(
		(academicContext.classes ?? []).find(cls => cls.id === pendingClassId)?.name ?? '',
	);
	const selectedClassName = $derived(
		(academicContext.classes ?? []).find(cls => cls.id === value)?.name ?? '',
	);

	function handleSelectChange(event: Event & { currentTarget: HTMLSelectElement }) {
		const nextId = event.currentTarget.value;
		if (!nextId || nextId === value)
			return;
		if (nextId === routeClassId) {
			value = nextId;
			switchMenuOnSave = false;
			onClassChange?.(nextId);
			return;
		}
		// Keep DOM select synced until user confirms in popup
		event.currentTarget.value = value;
		pendingClassId = nextId;
	}

	function confirmFormOnly() {
		if (!pendingClassId)
			return;
		const nextId = pendingClassId;
		pendingClassId = null;
		value = nextId;
		switchMenuOnSave = false;
		onClassChange?.(nextId);
	}

	function confirmWithMenuSwitch() {
		if (!pendingClassId)
			return;
		const nextId = pendingClassId;
		pendingClassId = null;
		value = nextId;
		switchMenuOnSave = true;
		onClassChange?.(nextId);
	}

	function cancelSwitch() {
		pendingClassId = null;
	}

	export function applyMenuSwitchIfRequested() {
		if (switchMenuOnSave && value && value !== routeClassId) {
			const href = replaceClassIdInHref($page.url, value);
			switchMenuOnSave = false;
			void appGoto(href);
		}
	}
</script>

{#if selectableClasses.length > 0}
	<div class="space-y-1.5">
		<Label required class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
			{$t('students.class')}
		</Label>
		<SelectField
			{value}
			disabled={disabled || selectableClasses.length <= 1}
			onchange={handleSelectChange}
			class="w-full border bg-background"
			aria-label={$t('students.class')}
		>
			{#each selectableClasses as cls (cls.id)}
				<option value={cls.id}>{cls.level ? `${cls.name} · ${cls.level}` : cls.name}</option>
			{/each}
		</SelectField>
		{#if value && value !== routeClassId}
			<p class="text-xs text-muted-foreground">
				{$t(switchMenuOnSave ? 'classSwitch.willSwitchMenu' : 'classSwitch.formOnlyActive', { name: selectedClassName })}
			</p>
		{/if}
	</div>
{/if}

<Dialog.Root open={confirmOpen} onOpenChange={open => !open && cancelSwitch()}>
	{#if confirmOpen}
		<Dialog.Content class="z-[110] max-w-md space-y-4 p-5">
			<Dialog.Header>
				<Dialog.Title>{$t('classSwitch.title')}</Dialog.Title>
				<Dialog.Description>
					{$t('classSwitch.description', { name: pendingClassName })}
				</Dialog.Description>
			</Dialog.Header>
			<div class="flex flex-col gap-2 pt-2">
				<Button type="button" onclick={confirmWithMenuSwitch}>
					{$t('classSwitch.switchMenu', { name: pendingClassName })}
				</Button>
				<Button type="button" variant="outline" onclick={confirmFormOnly}>
					{$t('classSwitch.formOnly')}
				</Button>
				<Button type="button" variant="ghost" onclick={cancelSwitch}>
					{$t('common.cancel')}
				</Button>
			</div>
		</Dialog.Content>
	{/if}
</Dialog.Root>
