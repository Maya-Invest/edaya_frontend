<script lang="ts">
	import type { NotificationGatedChannel, NotificationTemplateKey } from '$lib/notification-templates/catalog';
	import Checkbox from '$lib/components/ui/checkbox/checkbox.svelte';
	import FormModal from '$lib/components/ui/FormModal.svelte';
	import { t } from '$lib/i18n';
	import {
		gatedChannelsForTemplateKey,
		isInvitationTemplateKey,
		NOTIFICATION_CHANNEL_FLAGS,
		readEventTemplateEntry,
	} from '$lib/notification-templates/catalog';
	import { get } from 'svelte/store';
	import { getNotificationsPageState } from '../notifications-page.svelte';

	let {
		open = $bindable(false),
		templateKey,
	}: {
		open?: boolean;
		templateKey: NotificationTemplateKey | null;
	} = $props();

	const notificationsPage = getNotificationsPageState();
	const settings = $derived(notificationsPage.settings);

	let busy = $state(false);
	let draft = $state<Record<NotificationGatedChannel, boolean>>({ email: true, push: true, sms: false });
	let baseline = $state<Record<NotificationGatedChannel, boolean> | null>(null);
	let openedAt = $state<string | null>(null);
	let hydrated = $state<string | null>(null);

	/** Copy the stored switches once per opening, so a background refresh never overwrites a draft. */
	$effect(() => {
		if (!open || !templateKey) {
			hydrated = null;
			return;
		}
		const entry = readEventTemplateEntry(settings, templateKey);
		const signature = `${settings?.schoolId}:${templateKey}`;
		if (!entry || hydrated === signature)
			return;
		const initial = { email: entry.enable_email, push: entry.enable_push, sms: entry.enable_sms };
		draft = { ...initial };
		baseline = initial;
		openedAt = settings?.updatedAt ?? null;
		hydrated = signature;
	});

	const channels = $derived(templateKey ? gatedChannelsForTemplateKey(templateKey) : []);
	const dirty = $derived(Boolean(baseline) && channels.some(channel => draft[channel] !== baseline?.[channel]));

	async function save() {
		if (busy || !dirty || !templateKey || isInvitationTemplateKey(templateKey))
			return;
		busy = true;
		try {
			const result = await notificationsPage.updateSettings({
				events: { [templateKey]: { email: draft.email, push: draft.push, phone: draft.sms } },
				expectedUpdatedAt: openedAt,
				successMessage: get(t)('notificationTemplates.toastSaved'),
			});
			if (result)
				open = false;
		}
		finally { busy = false; }
	}
</script>

<FormModal
	bind:open
	title={templateKey ? $t(`notificationTemplates.keys.${templateKey}`) : ''}
	description={$t('notificationTemplates.editDescription')}
	submitLabel={$t('common.save')}
	cancelLabel={$t('common.cancel')}
	{busy}
	{dirty}
	submitDisabled={!dirty}
	onSubmit={save}
>
	{#if templateKey && isInvitationTemplateKey(templateKey)}
		<p class="text-sm">{$t('notificationTemplates.invitationChannels')}</p>
	{:else}
		<fieldset disabled={busy} class="space-y-2">
			<legend class="text-sm font-semibold">{$t('notificationTemplates.channelSettings')}</legend>
			{#each channels as channel (channel)}
				<label class="flex min-h-11 items-center gap-2 text-sm" data-flag={NOTIFICATION_CHANNEL_FLAGS[channel]}>
					<Checkbox checked={draft[channel]} onCheckedChange={checked => (draft[channel] = checked)} />
					{$t(`notificationTemplates.channel.${channel}`)}
				</label>
			{/each}
		</fieldset>
	{/if}
</FormModal>
