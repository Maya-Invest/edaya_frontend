<script lang="ts">
	import { t } from '$lib/i18n';
	import { getNotificationsPageState } from '../notifications-page.svelte';

	const notificationsPage = getNotificationsPageState();
	const availability = $derived(notificationsPage.availability);
	const purposes = ['business', 'invitation'] as const;

	function channelLabel(channel: string): string {
		return channel === 'sms' ? 'SMS' : channel === 'whatsapp' ? 'WhatsApp' : $t(`notificationTemplates.channel.${channel}`);
	}
</script>

{#if availability}
	<section class="mb-6 space-y-4 rounded-collection border border-border p-4" aria-labelledby="notification-availability-title">
		<div class="space-y-1">
			<h3 id="notification-availability-title" class="text-base font-semibold">{$t('notificationTemplates.availabilityTitle')}</h3>
			<p class="text-xs text-muted-foreground">{$t('notificationTemplates.availabilityDescription')}</p>
		</div>
		<div class="grid gap-4 sm:grid-cols-2">
			{#each purposes as purpose (purpose)}
				<div class="space-y-2">
					<h4 class="text-sm font-semibold">{$t(purpose === 'business' ? 'notificationTemplates.businessMethods' : 'notificationTemplates.invitationMethods')}</h4>
					<ul class="space-y-2 text-sm" data-testid={`notification-availability-${purpose}`}>
						{#each availability.adapters.filter(row => row.purpose === purpose) as row (row.channel)}
							<li class="flex flex-wrap items-baseline justify-between gap-2">
								<span>{channelLabel(row.channel)}</span>
								<span class={row.healthy ? 'text-success' : row.configured ? 'text-destructive' : 'text-muted-foreground'}>
									{$t(row.healthy ? 'notificationTemplates.availabilityHealthy' : row.configured ? 'notificationTemplates.availabilityUnhealthy' : 'notificationTemplates.availabilityDisabled')}
									{#if row.reason && row.configured}· {$t(`notificationTemplates.availabilityReason.${row.reason}`)}{/if}
									{#if row.recentRejections > 0}· {$t('notificationTemplates.recentRejections', { count: row.recentRejections })}{/if}
								</span>
							</li>
						{/each}
					</ul>
				</div>
			{/each}
		</div>
		{#if availability.whatsappVariants.length}
			<details class="text-sm">
				<summary class="cursor-pointer font-medium">{$t('notificationTemplates.whatsappVariants')} ({availability.whatsappVariants.length})</summary>
				<ul class="mt-2 divide-y divide-border">
					{#each availability.whatsappVariants as variant (`${variant.purpose}:${variant.key}:${variant.locale}:${variant.audience ?? ''}`)}
						<!-- Invitation variants are listed once per audience (family, staff); other variants carry none. -->
						<li class="flex flex-wrap justify-between gap-2 py-2">
							<span>{$t(`notificationTemplates.keys.${variant.key}`)}{#if variant.audience} · {$t(`notificationTemplates.audience.${variant.audience}`)}{/if} · {$t(`notificationTemplates.language.${variant.locale}`)}</span>
							<span class={variant.status === 'approved' ? 'text-success' : variant.status === 'unknown' ? 'text-muted-foreground' : 'text-destructive'}>{$t(`notificationTemplates.whatsappStatus.${variant.status}`)}</span>
						</li>
					{/each}
				</ul>
			</details>
		{/if}
	</section>
{/if}
