<script lang="ts">
	import type { SchoolNotificationSettings } from '$lib/api/notification-templates-data';
	import FormModal from '$lib/components/ui/FormModal.svelte';
	import { t } from '$lib/i18n';
	import { untrack } from 'svelte';
	import { get } from 'svelte/store';
	import { getNotificationsPageState } from '../notifications-page.svelte';

	let { open = $bindable(false), settings }: { open?: boolean; settings: SchoolNotificationSettings } = $props();
	const pageState = getNotificationsPageState();
	const initial = untrack(() => settings);
	let locale = $state<'fr' | 'en'>(untrack(() => settings.defaultLocale));
	let busy = $state(false);
	const dirty = $derived(locale !== initial.defaultLocale);

	async function save() {
		if (busy || !dirty || pageState.schoolId !== initial.schoolId)
			return;
		busy = true;
		try {
			const result = await pageState.updateSettings({
				defaultLocale: locale,
				expectedUpdatedAt: initial.updatedAt ?? null,
				successMessage: get(t)('notificationTemplates.toastSaved'),
			});
			if (result)
				open = false;
		}
		finally { busy = false; }
	}
</script>

<FormModal bind:open title={$t('notificationTemplates.schoolLanguage')} description={$t('notificationTemplates.schoolLanguageDescription')} submitLabel={$t('common.save')} cancelLabel={$t('common.cancel')} {busy} {dirty} submitDisabled={!dirty} onSubmit={save}>
	<fieldset disabled={busy} class="space-y-2">
		<legend class="text-sm font-semibold">{$t('notificationTemplates.schoolLanguage')}</legend>
		{#each ['fr', 'en'] as const as option (option)}
			<label class="flex min-h-11 items-center gap-2 text-sm">
				<input type="radio" name="school-notification-language" value={option} checked={locale === option} onchange={() => (locale = option)} />
				{$t(`notificationTemplates.language.${option}`)}
			</label>
		{/each}
	</fieldset>
</FormModal>
