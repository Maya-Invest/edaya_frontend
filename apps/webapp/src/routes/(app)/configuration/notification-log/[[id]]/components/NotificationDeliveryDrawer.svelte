<script lang="ts">
	import type { Snippet } from 'svelte';
	import type { NotificationDetailStatus } from '../../notification-log-page.svelte';
	import Button from '$lib/components/ui/button/button.svelte';
	import DrawerFrame from '$lib/components/ui/DrawerFrame.svelte';
	import { t } from '$lib/i18n';
	import { LoaderCircle, X } from '$lib/icons';

	const {
		title,
		status,
		onRetry,
		onClose,
		children,
	}: {
		title?: string;
		status: NotificationDetailStatus;
		onRetry: () => void;
		onClose: () => void;
		children: Snippet;
	} = $props();
</script>

<DrawerFrame {onClose} label={title ?? $t('notificationLog.delivery')} testId="notification-delivery-drawer">
	<header class="flex items-center justify-between border-b border-border px-6 py-4">
		<span class="rounded-full bg-secondary px-3 py-1 text-xs font-medium uppercase tracking-wider text-foreground/80">
			{$t('notificationLog.delivery')}
		</span>
		<button
			type="button"
			onclick={onClose}
			aria-label={$t('common.close')}
			class="flex min-h-11 min-w-11 items-center justify-center rounded-full text-muted-foreground transition-colors hover:bg-secondary hover:text-foreground"
		>
			<X class="h-4 w-4" />
		</button>
	</header>

	<div class="scrollbar-thin min-h-0 flex-1 overflow-y-auto p-4 md:p-6">
		{#if status === 'ready'}
			{@render children()}
		{:else if status === 'error'}
			<div role="alert" class="space-y-3 text-sm">
				<p>{$t('notificationLog.detailFailed')}</p>
				<Button size="sm" variant="outline" onclick={onRetry}>{$t('common.retry')}</Button>
			</div>
		{:else if status === 'denied'}
			<p role="status" class="text-sm">{$t('notificationLog.detailDenied')}</p>
		{:else if status === 'not_found'}
			<p role="status" class="text-sm">{$t('notificationLog.detailNotFound')}</p>
		{:else}
			<div class="flex min-h-[12rem] items-center justify-center" role="status" aria-live="polite">
				<LoaderCircle class="h-6 w-6 animate-spin text-primary" />
				<span class="sr-only">{$t('notificationLog.detailLoading')}</span>
			</div>
		{/if}
	</div>
</DrawerFrame>
