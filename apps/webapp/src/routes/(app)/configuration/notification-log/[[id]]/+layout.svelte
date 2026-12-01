<script lang="ts">
	import type { Snippet } from 'svelte';
	import { page } from '$app/stores';
	import { appPath } from '$lib/navigation/app-navigation';
	import { closeDetailDrawer, listSurfaceHref } from '$lib/navigation/route-surface-navigation';
	import { untrack } from 'svelte';
	import { getNotificationLogPageState } from '../notification-log-page.svelte';
	import NotificationDeliveryDrawer from './components/NotificationDeliveryDrawer.svelte';

	const { children }: { children: Snippet } = $props();

	const logPage = getNotificationLogPageState();
	const deliveryId = $derived($page.params.id);

	function closeDetail() {
		closeDetailDrawer(listSurfaceHref(appPath('/(app)/configuration/notification-log/[[id]]'), $page.url));
	}

	$effect(() => {
		const id = deliveryId;
		void logPage.scopeKey();
		untrack(() => id ? void logPage.loadDetail(id) : logPage.clearDetail());
	});
</script>

{#if deliveryId}
	<NotificationDeliveryDrawer
		title={logPage.detail?.delivery.title ?? logPage.findRow(deliveryId)?.title}
		status={logPage.detailStatus}
		onRetry={() => void logPage.loadDetail(deliveryId)}
		onClose={closeDetail}
	>
		{@render children()}
	</NotificationDeliveryDrawer>
{/if}
