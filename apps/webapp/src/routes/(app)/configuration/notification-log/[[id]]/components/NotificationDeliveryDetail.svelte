<script lang="ts">
	import type { NotificationDeliveryInspection } from '../../notification-log-page.svelte';
	import { locale, t } from '$lib/i18n';
	import { Info } from '$lib/icons';
	import ConfirmationBadge from '../../components/ConfirmationBadge.svelte';
	import { NOTIFICATION_LOG_CHANNELS } from '../../lib/notification-log-filters';
	import { eventLabelKey, failureCodeKey } from '../../lib/notification-log-labels';

	const { inspection }: { inspection: NotificationDeliveryInspection } = $props();

	const delivery = $derived(inspection.delivery);
	const summaryOnly = $derived(inspection.detail === 'summary_only');
	const snapshot = $derived(inspection.snapshot);
	const whatsappParameters = $derived(Object.entries(snapshot?.whatsapp.parameters ?? {}));

	const TRANSPORT_STATUSES = ['pending', 'sending', 'sent', 'delivered', 'read', 'failed', 'rejected', 'uncertain', 'cancelled'] as const;
	const LANGUAGES = ['fr', 'en'] as const;

	function fmtTime(value: string | undefined) {
		if (!value)
			return $t('notificationLog.notRecorded');
		const date = new Date(value);
		return Number.isNaN(date.getTime())
			? value
			: date.toLocaleString($locale, { day: '2-digit', month: 'short', year: 'numeric', hour: '2-digit', minute: '2-digit', second: '2-digit' });
	}

	function methodLabel(method: string | undefined) {
		if (!method)
			return $t('notificationLog.notRecorded');
		return (NOTIFICATION_LOG_CHANNELS as readonly string[]).includes(method) ? $t(`notificationLog.channel.${method}`) : method;
	}

	function transportLabel(status: string) {
		return (TRANSPORT_STATUSES as readonly string[]).includes(status) ? $t(`notificationLog.transport.${status}`) : status;
	}

	function languageLabel(language: string | undefined) {
		if (!language)
			return $t('notificationLog.notRecorded');
		return (LANGUAGES as readonly string[]).includes(language) ? $t(`notificationTemplates.language.${language}`) : language;
	}

	const eventKey = $derived(eventLabelKey(delivery.eventKey));
</script>

<article class="min-w-0 space-y-8" data-testid="notification-delivery-detail">
	<header class="space-y-2">
		<h2 class="break-words text-2xl font-semibold">{delivery.title}</h2>
		<p class="text-sm text-muted-foreground">
			{eventKey ? $t(eventKey) : $t('notificationLog.eventUnknown')}
			· {delivery.recipientKind ? $t(`notificationLog.recipient.${delivery.recipientKind}`) : $t('notificationLog.notRecorded')}
			· <time datetime={delivery.createdAt}>{fmtTime(delivery.createdAt)}</time>
		</p>
		<ul class="flex flex-wrap gap-1.5" aria-label={$t('notificationLog.column.channels')}>
			{#each inspection.channels as channel, index (`${channel.adapterChannel}-${index}`)}
				<li><ConfirmationBadge channel={channel.channel} level={channel.confirmation} compact /></li>
			{/each}
		</ul>
	</header>

	{#if summaryOnly}
		<div role="note" data-testid="notification-summary-only" class="flex gap-3 rounded-collection border border-border bg-secondary/60 p-4 text-sm">
			<Info class="mt-0.5 h-4 w-4 shrink-0" aria-hidden="true" />
			<div class="space-y-1">
				<p class="font-medium">{$t('notificationLog.summaryOnlyTitle')}</p>
				<p class="text-muted-foreground">{$t('notificationLog.summaryOnlyDescription')}</p>
			</div>
		</div>
	{/if}

	<section class="space-y-4" aria-labelledby="notification-snapshot-heading">
		<h3 id="notification-snapshot-heading" class="text-lg font-semibold">{$t('notificationLog.snapshot')}</h3>
		{#if snapshot}
			<dl class="grid gap-x-6 gap-y-3 text-sm sm:grid-cols-[minmax(8rem,max-content)_minmax(0,1fr)]">
				<dt class="text-muted-foreground">{$t('notificationLog.language')}</dt>
				<dd>{languageLabel(snapshot.language)}</dd>
				<dt class="text-muted-foreground">{$t('notificationLog.content.emailSubject')}</dt>
				<dd class="break-words font-medium">{snapshot.content.email.subject}</dd>
				<dt class="text-muted-foreground">{$t('notificationLog.content.emailBody')}</dt>
				<dd class="whitespace-pre-wrap break-words">{snapshot.content.email.body}</dd>
				<dt class="text-muted-foreground">{$t('notificationLog.content.pushTitle')}</dt>
				<dd class="break-words font-medium">{snapshot.content.push.title}</dd>
				<dt class="text-muted-foreground">{$t('notificationLog.content.pushBody')}</dt>
				<dd class="whitespace-pre-wrap break-words">{snapshot.content.push.body}</dd>
				<dt class="text-muted-foreground">{$t('notificationLog.content.smsBody')}</dt>
				<dd class="whitespace-pre-wrap break-words">{snapshot.content.sms.body}</dd>
				{#if whatsappParameters.length}
					<dt class="text-muted-foreground">{$t('notificationLog.content.whatsappParameters')}</dt>
					<dd>
						<ul class="space-y-1">
							{#each whatsappParameters as [name, value] (name)}
								<li class="break-words"><span class="text-muted-foreground">{name}:</span> {value}</li>
							{/each}
						</ul>
					</dd>
				{/if}
			</dl>
		{:else}
			<p class="text-sm text-muted-foreground">{$t('notificationLog.snapshotNotRecorded')}</p>
		{/if}
	</section>

	<section class="space-y-4" aria-labelledby="notification-channels-heading">
		<h3 id="notification-channels-heading" class="text-lg font-semibold">{$t('notificationLog.channels')}</h3>
		{#each inspection.channels as channel, index (`${channel.adapterChannel}-${index}`)}
			<section class="space-y-3 border-t border-border pt-4" data-testid="notification-channel" data-channel={channel.channel}>
				<div class="flex flex-wrap items-center gap-2">
					<h4 class="text-base font-semibold">{$t(`notificationLog.channel.${channel.channel}`)}</h4>
					<ConfirmationBadge level={channel.confirmation} />
				</div>
				<dl class="grid gap-x-6 gap-y-2 text-sm sm:grid-cols-[minmax(8rem,max-content)_minmax(0,1fr)]">
					<dt class="text-muted-foreground">{$t('notificationLog.destination')}</dt>
					<dd class="break-all">{channel.destination ?? $t('notificationLog.notRecorded')}</dd>
					<dt class="text-muted-foreground">{$t('notificationLog.method')}</dt>
					<dd>{methodLabel(channel.method)}</dd>
					{#if channel.skipReason}
						<dt class="text-muted-foreground">{$t('notificationLog.skipReason')}</dt>
						<dd>{$t(failureCodeKey(channel.skipReason))}</dd>
					{/if}
					{#if channel.failureCode}
						<dt class="text-muted-foreground">{$t('notificationLog.failureCode')}</dt>
						<dd><span>{$t(failureCodeKey(channel.failureCode))}</span> <code class="break-all text-xs text-muted-foreground">{channel.failureCode}</code></dd>
					{/if}
				</dl>

				<h5 class="text-sm font-medium">{$t('notificationLog.attempts')}</h5>
				{#if channel.attempts.length}
					<ol class="space-y-3">
						{#each channel.attempts as attempt (attempt.attemptId)}
							<li class="space-y-2 rounded-collection border border-border p-3 text-sm" data-testid="notification-attempt">
								<div class="flex flex-wrap items-baseline justify-between gap-2">
									<time datetime={attempt.createdAt} class="font-medium tabular-nums">{fmtTime(attempt.createdAt)}</time>
									<span>{transportLabel(attempt.status)}</span>
								</div>
								<dl class="grid gap-x-4 gap-y-1 sm:grid-cols-[minmax(8rem,max-content)_minmax(0,1fr)]">
									<dt class="text-muted-foreground">{$t('notificationLog.method')}</dt>
									<dd>{methodLabel(attempt.method)}</dd>
									<dt class="text-muted-foreground">{$t('notificationLog.providerMessageId')}</dt>
									<dd class="min-w-0">{#if attempt.providerMessageId}<code class="break-all text-xs">{attempt.providerMessageId}</code>{:else}{$t('notificationLog.notRecorded')}{/if}</dd>
									{#if attempt.failureCode}
										<dt class="text-muted-foreground">{$t('notificationLog.failureCode')}</dt>
										<dd><span>{$t(failureCodeKey(attempt.failureCode))}</span> <code class="break-all text-xs text-muted-foreground">{attempt.failureCode}</code></dd>
									{/if}
									<dt class="text-muted-foreground">{$t('notificationLog.receipts')}</dt>
									<dd>
										{#if attempt.receipts.length}
											<ul class="space-y-1">
												{#each attempt.receipts as receipt, receiptIndex (`${receipt.providerMessageId}-${receiptIndex}`)}
													<li>{transportLabel(receipt.status)} · <time datetime={receipt.occurredAt}>{fmtTime(receipt.occurredAt)}</time></li>
												{/each}
											</ul>
										{:else}
											<span class="text-muted-foreground">{$t('notificationLog.noReceipts')}</span>
										{/if}
									</dd>
								</dl>
							</li>
						{/each}
					</ol>
				{:else}
					<p class="text-sm text-muted-foreground">{summaryOnly ? $t('notificationLog.attemptsAgedOut') : $t('notificationLog.noAttempts')}</p>
				{/if}
			</section>
		{:else}
			<p class="text-sm text-muted-foreground">{$t('notificationLog.noChannels')}</p>
		{/each}
	</section>

	<details class="text-sm">
		<summary class="cursor-pointer font-medium">{$t('notificationLog.technical')}</summary>
		<dl class="mt-3 grid gap-x-6 gap-y-2 sm:grid-cols-[minmax(8rem,max-content)_minmax(0,1fr)]">
			<dt class="text-muted-foreground">{$t('notificationLog.deliveryId')}</dt>
			<dd class="break-all font-mono text-xs">{delivery.id}</dd>
			<dt class="text-muted-foreground">{$t('notificationLog.sourceKey')}</dt>
			<dd class="min-w-0">{#if delivery.sourceKey}<code class="break-all text-xs">{delivery.sourceKey}</code>{:else}{$t('notificationLog.notRecorded')}{/if}</dd>
			{#if delivery.eventKey}
				<dt class="text-muted-foreground">{$t('notificationLog.eventKey')}</dt>
				<dd class="break-all font-mono text-xs">{delivery.eventKey}</dd>
			{/if}
			{#if inspection.job}
				<dt class="text-muted-foreground">{$t('notificationLog.jobStatus')}</dt>
				<dd>{transportLabel(inspection.job.status)}</dd>
			{/if}
		</dl>
	</details>
</article>
