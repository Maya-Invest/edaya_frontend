<script lang="ts">
	import { page } from '$app/stores';
	import { getNotificationLogPageState } from '../notification-log-page.svelte';
	import NotificationDeliveryDetail from './components/NotificationDeliveryDetail.svelte';

	const logPage = getNotificationLogPageState();
	const inspection = $derived(logPage.detail?.delivery.id === $page.params.id ? logPage.detail : null);
</script>

{#if inspection}
	<NotificationDeliveryDetail {inspection} />
{/if}
