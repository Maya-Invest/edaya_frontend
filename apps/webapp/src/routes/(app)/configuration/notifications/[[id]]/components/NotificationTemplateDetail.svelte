<script lang="ts">
	import type { NotificationSendChannel, NotificationTemplateKey } from '$lib/notification-templates/catalog';
	import DrawerEntityHeader from '$lib/components/school/shared/DrawerEntityHeader.svelte';
	import Button from '$lib/components/ui/button/button.svelte';
	import PermissionGate from '$lib/components/ui/PermissionGate.svelte';
	import { t } from '$lib/i18n';
	import {
		enabledChannelsForTemplateKey,
		isInvitationTemplateKey,
		listChannelsForTemplateKey,
		NOTIFICATION_TEMPLATE_VARIABLES,
	} from '$lib/notification-templates/catalog';
	import { getNotificationModals } from '../../notifications-modals.svelte';
	import { getNotificationsPageState } from '../../notifications-page.svelte';
	import NotificationTemplatePreviewPanel from './NotificationTemplatePreviewPanel.svelte';

	const { templateKey }: { templateKey: NotificationTemplateKey } = $props();

	const notificationsPage = getNotificationsPageState();
	const modals = getNotificationModals();
	const settings = $derived(notificationsPage.settings);
	const invitation = $derived(isInvitationTemplateKey(templateKey));
	const channels = $derived(listChannelsForTemplateKey(templateKey));
	const enabledChannels = $derived(enabledChannelsForTemplateKey(settings, templateKey));
	const variables = $derived(NOTIFICATION_TEMPLATE_VARIABLES[templateKey]);

	function channelState(channel: NotificationSendChannel) {
		if (!enabledChannels)
			return $t('dataState.unavailable');
		return $t(enabledChannels.includes(channel) ? 'notificationTemplates.flagOn' : 'notificationTemplates.flagOff');
	}
</script>

<div class="space-y-6">
	<DrawerEntityHeader
		name={$t(`notificationTemplates.keys.${templateKey}`)}
		summary={templateKey}
	>
		{#snippet actions()}
			{#if !invitation}
				<PermissionGate permission="SCHOOL_LIFECYCLE_MANAGE" mode="disable">
					{#snippet children({ disabled, title })}
						<Button variant="outline"
							disabled={disabled || !settings}
							{title}
							onclick={() => modals.open('edit')}
						>
							{$t('common.edit')}
						</Button>
					{/snippet}
				</PermissionGate>
			{/if}
		{/snippet}
	</DrawerEntityHeader>

	<section class="space-y-4">
		<h2 class="text-xl font-semibold">{$t('notificationTemplates.channelSettings')}</h2>
		<p class="text-sm">{$t('notificationTemplates.trigger')}: {$t(`notificationTemplates.keys.${templateKey}`)}</p>
		{#if invitation}<p class="text-sm text-muted-foreground">{$t('notificationTemplates.invitationChannels')}</p>{/if}
		<dl class="grid gap-4 text-sm sm:grid-cols-2">
			{#each channels as channel (channel)}
				<div><dt class="text-xs text-muted-foreground">{$t(`notificationTemplates.channel.${channel}`)}</dt><dd>{channelState(channel)}</dd></div>
			{/each}
		</dl>
	</section>

	<section class="space-y-4">
		<h2 class="text-xl font-semibold">{$t('notificationTemplates.messagePreviews')}</h2>
		<p class="text-xs text-muted-foreground">{$t('notificationTemplates.sampleNotice')}</p>
		{#if settings}
			{#key `${settings.schoolId}:${templateKey}`}
				<NotificationTemplatePreviewPanel {templateKey} defaultLocale={settings.defaultLocale} />
			{/key}
		{/if}
	</section>

	<section class="space-y-4">
		<h2 class="text-xl font-semibold">{$t('notificationTemplates.variables')}</h2>
		<p class="text-xs text-muted-foreground">{$t('notificationTemplates.variablesNotice')}</p>
		<dl class="divide-y divide-border">
			{#each variables as variable (variable)}
				<div class="space-y-2 py-4">
					<dt class="text-sm font-medium">{$t(`notificationTemplates.variable.${variable}`)}</dt>
					<dd><code class="break-all rounded bg-secondary px-2 py-1 text-xs">{`{{${variable}}}`}</code></dd>
				</div>
			{/each}
		</dl>
	</section>
</div>
