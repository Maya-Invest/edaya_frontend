<script lang="ts">
	import { resolve } from '$app/paths';
	import LanguageSelector from '$lib/components/layout/LanguageSelector.svelte';
	import BrandLogo from '$lib/components/ui/BrandLogo.svelte';
	import { t } from '$lib/i18n';
</script>

<main class="min-h-screen bg-background px-4 py-8">
	<div class="mx-auto min-w-0 max-w-md space-y-5 rounded-collection bg-card p-4 [overflow-wrap:anywhere] sm:p-6">
		<div class="flex flex-wrap items-center justify-between gap-2"><BrandLogo /><LanguageSelector /></div>
		<h1 class="font-display text-2xl font-semibold">{$t('invitation.accept.title')}</h1>
		<p class="text-sm text-muted-foreground">{$t('invitation.openFromMessage')}</p>
		<a href={resolve('/login')} class="inline-block text-sm font-medium text-primary hover:underline">{$t('invitation.accept.goToLogin')}</a>
	</div>
</main>
