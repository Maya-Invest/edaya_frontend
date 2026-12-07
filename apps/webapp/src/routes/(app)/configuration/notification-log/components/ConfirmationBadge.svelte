<script lang="ts">
	import type { NotificationConfirmationLevel, NotificationInspectionChannel } from '../lib/notification-log-filters';
	import { t } from '$lib/i18n';
	import { cn } from '$lib/utils';
	import { CONFIRMATION_TONE } from '../lib/notification-log-labels';

	const {
		channel,
		level,
		compact = false,
	}: {
		channel?: NotificationInspectionChannel;
		level: NotificationConfirmationLevel;
		compact?: boolean;
	} = $props();

	const label = $derived($t(`notificationLog.confirmation.${level}`));
</script>

<span
	data-testid="notification-confirmation-badge"
	data-level={level}
	class={cn('inline-flex max-w-full items-center gap-1 rounded-full px-2.5 py-1 text-xs font-medium', CONFIRMATION_TONE[level])}
	title={compact && channel ? `${$t(`notificationLog.channel.${channel}`)} · ${label}` : undefined}
>
	{#if channel}<span class="font-semibold">{$t(`notificationLog.channel.${channel}`)}</span><span aria-hidden="true">·</span>{/if}
	<span class={compact ? 'truncate' : 'break-words'} aria-hidden={compact && channel ? 'true' : undefined}>{compact ? $t(`notificationLog.confirmationShort.${level}`) : label}</span>
	{#if compact && channel}<span class="sr-only">{label}</span>{/if}
</span>
