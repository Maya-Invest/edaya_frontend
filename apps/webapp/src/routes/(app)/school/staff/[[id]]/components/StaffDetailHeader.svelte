<script lang="ts">
	import type { StaffMember } from '$lib/types/school';
	import { page } from '$app/stores';
	import DrawerEntityHeader from '$lib/components/school/shared/DrawerEntityHeader.svelte';
	import PersonAvatar from '$lib/components/school/shared/PersonAvatar.svelte';
	import ProfilePhotoPicker from '$lib/components/school/shared/ProfilePhotoPicker.svelte';
	import ConfirmModal from '$lib/components/ui/ConfirmModal.svelte';
	import PermissionGate from '$lib/components/ui/PermissionGate.svelte';
	import RowActionMenuItem from '$lib/components/ui/RowActionMenuItem.svelte';
	import { t } from '$lib/i18n';
	import { setDrawerUrlModals } from '$lib/modal/drawer-url-modals.svelte';
	import { bindUrlModal, createUrlSyncedModals } from '$lib/modal/modal-state.svelte';
	import { canUploadProfilePhoto } from '$lib/permissions';
	import { formatStaffRoleLabel } from '$lib/staff/staff-profile-roles';
	import { get } from 'svelte/store';
	import { getStaffPageState } from '../../staff-page.svelte';
	import StaffProfileEditModal from './StaffProfileEditModal.svelte';

	const {
		staff,
		onDeleted,
	}: {
		staff: StaffMember;
		onDeleted?: () => void;
	} = $props();

	const staffPage = getStaffPageState();

	const modals = createUrlSyncedModals({
		allowed: ['edit-profile', 'delete'],
		getUrl: () => $page.url,
	});
	setDrawerUrlModals(modals);
	$effect(() => {
		modals.hydrate();
	});
	const editProfileOpen = bindUrlModal(modals, 'edit-profile');
	const deleteOpen = bindUrlModal(modals, 'delete');

	const canChangePhoto = $derived(canUploadProfilePhoto('STAFF_MANAGE'));
	let deleteBusy = $state(false);

	async function handlePhotoChange(file: File) {
		return staffPage.updateProfilePhoto({
			staffId: staff.id,
			file,
			successMessage: get(t)('profilePhoto.updateSuccess'),
		});
	}

	async function confirmDelete() {
		deleteBusy = true;
		try {
			const ok = await staffPage.deleteStaff(staff.id, {
				successMessage: get(t)('staff.toastDeleted', { name: staff.name }),
			});
			if (ok) {
				deleteOpen.open = false;
				onDeleted?.();
			}
		}
		finally {
			deleteBusy = false;
		}
	}
</script>

<DrawerEntityHeader
	name={staff.name}
	summary={`${formatStaffRoleLabel(staff.role, $t)} · ${staff.department}`}
>
	{#snippet avatar()}
		{#if canChangePhoto}
			<ProfilePhotoPicker
				name={staff.name}
				initials={staff.initials}
				photoUrl={staff.photoUrl}
				size="lg"
				onChange={handlePhotoChange}
			/>
		{:else}
			<PersonAvatar name={staff.name} initials={staff.initials} photoUrl={staff.photoUrl} size="lg" />
		{/if}
	{/snippet}
	{#snippet actions()}
		<PermissionGate permission="STAFF_MANAGE" mode="disable" tooltip={$t('staff.permissionUpdate')}>
			{#snippet children({ disabled, title })}
				<StaffProfileEditModal s={staff} {disabled} {title} bind:open={editProfileOpen.open} />
			{/snippet}
		</PermissionGate>

	{/snippet}
	{#snippet overflow()}
		<PermissionGate permission="STAFF_MANAGE" mode="disable" tooltip={$t('staff.permissionUpdate')}>
			{#snippet children({ disabled, title })}
				<RowActionMenuItem
					{disabled}
					{title}
					destructive
					onclick={() => (deleteOpen.open = true)}
				>
					{$t('common.delete')}
				</RowActionMenuItem>
			{/snippet}
		</PermissionGate>
	{/snippet}
</DrawerEntityHeader>

<ConfirmModal
	bind:open={deleteOpen.open}
	title={$t('common.deleteConfirmTitle')}
	description={$t('staff.deleteConfirm', { name: staff.name })}
	confirmLabel={$t('common.delete')}
	busy={deleteBusy}
	onConfirm={confirmDelete}
/>
