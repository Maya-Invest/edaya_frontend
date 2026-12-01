<script lang="ts">
	import { page } from '$app/stores';
	import { bindUrlModal } from '$lib/modal/modal-state.svelte';
	import { templateKeyFromPathname } from '$lib/notification-templates/catalog';
	import { getNotificationModals } from '../notifications-modals.svelte';
	import { getNotificationsPageState } from '../notifications-page.svelte';
	import NotificationTemplateEditModal from './NotificationTemplateEditModal.svelte';
	import SchoolNotificationLanguageModal from './SchoolNotificationLanguageModal.svelte';
	import SchoolPhonePolicyModal from './SchoolPhonePolicyModal.svelte';

	const notificationsPage = getNotificationsPageState();
	const settings = $derived(notificationsPage.settings);

	const modals = getNotificationModals();

	$effect.pre(() => {
		void $page.url.search;
		modals.hydrate();
	});

	const policyOpen = bindUrlModal(modals, 'phone-policy');
	const editOpen = bindUrlModal(modals, 'edit');
	const languageOpen = bindUrlModal(modals, 'school-language');

	const pathnameKey = $derived(templateKeyFromPathname($page.url.pathname));
</script>

{#if policyOpen.open && settings}
	{#key settings.schoolId}<SchoolPhonePolicyModal bind:open={policyOpen.open} {settings} />{/key}
{/if}

{#if languageOpen.open && settings}
	{#key settings.schoolId}<SchoolNotificationLanguageModal bind:open={languageOpen.open} {settings} />{/key}
{/if}

<NotificationTemplateEditModal
	bind:open={editOpen.open}
	templateKey={pathnameKey}
/>
