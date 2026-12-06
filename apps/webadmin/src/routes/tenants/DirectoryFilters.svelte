<script lang="ts">
	import { beforeNavigate, goto } from '$app/navigation';
	import { resolve } from '$app/paths';
	import { page } from '$app/state';
	import { design } from '$lib/design';
	import { t } from '$lib/ui.svelte';
	import Search from 'lucide-svelte/icons/search';
	import X from 'lucide-svelte/icons/x';
	import { onDestroy } from 'svelte';
	import { SvelteURL } from 'svelte/reactivity';

	const { schools }: { schools: boolean } = $props();
	const savedQuery = $derived(page.url.searchParams.get('q') ?? '');
	let query = $derived(savedQuery);
	let access = $derived(page.url.searchParams.get('access') ?? '');
	let timer: ReturnType<typeof setTimeout> | undefined;
	function stop() {
		clearTimeout(timer);
	}
	beforeNavigate(({ from, to }) => {
		if (from?.url.href !== to?.url.href)
			stop();
	});
	onDestroy(stop);
	function apply() {
		stop();
		const url = new SvelteURL(page.url);
		for (const [name, value] of [
			['q', query.trim()],
			['access', schools ? access : ''],
		]) {
			if (value)
				url.searchParams.set(name, value);
			else url.searchParams.delete(name);
		}
		url.searchParams.delete('offset');
		url.searchParams.delete('detail');
		if (url.search !== page.url.search) {
			void goto(resolve(`/tenants${url.search}` as '/tenants'), {
				keepFocus: true,
				noScroll: true,
				replaceState: true,
			});
		}
	}
	function clear() {
		query = '';
		access = '';
		apply();
	}
</script>

<form data-theme="edaya-filters"
	class="flex flex-wrap items-center gap-2"
	role="search"
	onsubmit={(event) => {
		event.preventDefault();
		apply();
	}}
>
	<label data-theme="edaya-field" class={[design.input, 'flex-1 basis-48']}>
		<Search size={17} aria-hidden="true" />
		<input
			class="min-w-0"
			type="search"
			name="q"
			maxlength="200"
			bind:value={query}
			aria-label={schools
				? t('Search schools', 'Rechercher des écoles')
				: t('Search invitations', 'Rechercher des invitations')}
			placeholder={schools
				? t('School name or ID', 'Nom ou identifiant de l’école')
				: t('Recipient email', 'Courriel du destinataire')}
			oninput={() => {
				stop();
				timer = setTimeout(apply, 300);
			}}
		/>
	</label>
	{#if schools}
		<select
			data-theme="edaya-field" class={[design.select, 'w-auto']}
			name="access"
			aria-label={t('School access', 'Accès des écoles')}
			value={access}
			onchange={(event) => {
				access = event.currentTarget.value;
				apply();
			}}
		>
			<option value="">{t('All statuses', 'Tous les états')}</option>
			<option value="active">{t('Active', 'Actif')}</option>
			<option value="suspended">{t('Suspended', 'Suspendu')}</option>
		</select>
	{/if}
	{#if access || query}
		<button class={design.secondary} type="button" onclick={clear}>
			<X size={15} aria-hidden="true" />{t('Clear', 'Effacer')}
		</button>
	{/if}
</form>
