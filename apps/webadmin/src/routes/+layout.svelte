<script lang="ts">
	import { afterNavigate } from '$app/navigation';
	import { page } from '$app/state';
	import Overlay from '$lib/components/Overlay.svelte';
	import { visibleNavigation } from '$lib/config/navigation';
	import { createTheme } from '$lib/theme.svelte';
	import { selectLocale, t, ui } from '$lib/ui.svelte';
	import Activity from 'lucide-svelte/icons/activity';
	import Building2 from 'lucide-svelte/icons/building-2';
	import CircleUserRound from 'lucide-svelte/icons/circle-user-round';
	import History from 'lucide-svelte/icons/history';
	import KeyRound from 'lucide-svelte/icons/key-round';
	import Languages from 'lucide-svelte/icons/languages';
	import LayoutGrid from 'lucide-svelte/icons/layout-grid';
	import LifeBuoy from 'lucide-svelte/icons/life-buoy';
	import LogOut from 'lucide-svelte/icons/log-out';
	import Menu from 'lucide-svelte/icons/menu';
	import Moon from 'lucide-svelte/icons/moon';
	import Settings2 from 'lucide-svelte/icons/settings-2';
	import Sun from 'lucide-svelte/icons/sun';
	import UsersRound from 'lucide-svelte/icons/users-round';
	import { MediaQuery } from 'svelte/reactivity';
	import { createShellState } from './shell-state.svelte';
	import '../app.css';

	const { children } = $props();
	const state = createShellState();
	const theme = createTheme();
	const desktop = new MediaQuery('(min-width: 64rem)');
	const ready = $derived(page.url.pathname !== '/login' && state.admission.status === 'ready');
	const links = $derived(visibleNavigation(state.admission.me));
	const icons = new Map([
		['/', LayoutGrid],
		['/tenants', Building2],
		['/users', UsersRound],
		['/integrations', KeyRound],
		['/settings', Settings2],
		['/support', LifeBuoy],
		['/operations', Activity],
		['/activity', History],
		['/account', CircleUserRound],
	]);
	const groups = $derived([
		{
			label: t('Workspace', 'Espace de travail'),
			paths: ['/', '/tenants', '/users', '/integrations', '/settings'],
		},
		{ label: t('Operations', 'Opérations'), paths: ['/support', '/operations', '/activity'] },
	]);
	afterNavigate(() => (state.menu = false));
	$effect(() => {
		if (desktop.current || !ready)
			state.menu = false;
	});
</script>

{#snippet navigation()}
	<nav aria-label={t('Platform', 'Plateforme')} class="flex flex-col gap-4">
		{#each groups as group (group.label)}
			{@const items = links.filter(link => group.paths.includes(link.href))}
			{#if items.length}
				<ul class="grid w-full gap-1">
					<li class="px-3 py-1"><small>{group.label}</small></li>
					{#each items as item (item.href)}
						{@const Icon = icons.get(item.href)}
						<li>
							<a
								class="btn h-auto min-h-10 w-full justify-start px-3 py-2"
								class:btn-ghost={page.url.pathname !== item.href}
								class:btn-primary={page.url.pathname === item.href}
								href={item.href}
								aria-current={page.url.pathname === item.href ? 'page' : undefined}
								onclick={() => (state.menu = false)}
							>
								{#if Icon}<Icon class="shrink-0" size={18} aria-hidden="true" />{/if}{t(item.label, item.french)}
							</a>
						</li>
					{/each}
				</ul>
			{/if}
		{/each}
		<div class="divider my-0"></div>
		<a
			class="btn h-auto min-h-10 justify-start px-3 py-2"
			class:btn-ghost={page.url.pathname !== '/account'}
			class:btn-primary={page.url.pathname === '/account'}
			href="/account"
			aria-current={page.url.pathname === '/account' ? 'page' : undefined}
			onclick={() => (state.menu = false)}
		>
			<CircleUserRound size={18} aria-hidden="true" />{t('My account', 'Mon compte')}
		</a>
	</nav>
{/snippet}

<svelte:head><title>EDaya Admin</title></svelte:head>
<a class="btn btn-primary sr-only focus:not-sr-only" href="#main">
	{t('Skip to content', 'Aller au contenu')}
</a>
<div data-theme="edaya-surface">
	<header class="navbar mx-auto max-w-screen-2xl flex-wrap justify-between gap-2 px-3 py-3 sm:px-6">
		<div class="flex items-center gap-2">
			{#if ready}<button
				class="btn btn-ghost btn-square lg:hidden"
				aria-label="Navigation"
				aria-haspopup="dialog"
				aria-expanded={state.menu}
				onclick={() => (state.menu = true)}
			>
				<Menu aria-hidden="true" />
			</button>{/if}
			<a href="/" class="flex items-center gap-3">
				<img
					src={theme.dark ? '/brand/edaya-horizontal-blanc.svg' : '/brand/edaya-horizontal-couleur.svg'}
					alt="EDaya"
					width="105"
					height="36"
				/>
				<span class="badge badge-primary badge-sm">Admin</span>
			</a>
		</div>
		<div class="flex max-w-full flex-wrap items-center gap-2">
			<label class="select focus-within:select-primary select-sm w-auto max-w-full">
				<Languages class="shrink-0" size={16} aria-hidden="true" />
				<select
					aria-label={t('Language', 'Langue')}
					value={ui.locale}
					onchange={event => selectLocale(event.currentTarget.value)}
				>
					<option value="fr">Français</option>
					<option value="en">English</option>
				</select>
			</label>
			<label class="select focus-within:select-primary select-sm w-auto max-w-full">
				{#if theme.dark}<Moon class="shrink-0" size={16} aria-hidden="true" />{:else}<Sun class="shrink-0" size={16} aria-hidden="true" />{/if}
				<select
					aria-label={t('Theme', 'Thème')}
					value={theme.choice}
					onchange={event => theme.select(event.currentTarget.value)}
				>
					<option value="system">{t('System', 'Système')}</option>
					<option value="light">{t('Light', 'Clair')}</option>
					<option value="dark">{t('Dark', 'Sombre')}</option>
				</select>
			</label>
			{#if state.admission.status === 'ready' || state.admission.status === 'restricted'}
				<button
					class="btn btn-ghost btn-sm"
					aria-label={t('Sign out', 'Se déconnecter')}
					onclick={state.signOut}
				>
					<LogOut size={16} aria-hidden="true" />
					<span class="hidden sm:inline">{t('Sign out', 'Se déconnecter')}</span>
				</button>
			{/if}
		</div>
	</header>
</div>
<div class="mx-auto max-w-screen-2xl px-3 sm:px-6 wrap-anywhere">
	{#if state.logoutError}<p role="alert" class="alert alert-error alert-soft">
		{state.logoutError}
		<button class="btn" onclick={state.signOut}>{t('Retry', 'Réessayer')}</button>
	</p>{/if}
	<div class="flex items-start gap-8 py-5 lg:py-8">
		{#if ready}
			<aside data-theme="edaya-surface" class="card card-border p-3 sticky top-4 hidden max-h-[90dvh] w-64 shrink-0 overflow-y-auto lg:block">
				{@render navigation()}
			</aside>
			{#if state.menu}<Overlay title="Navigation" placement="start" onclose={() => (state.menu = false)}>
				{@render navigation()}
			</Overlay>{/if}
		{/if}
		<main
			id="main"
			tabindex="-1"
			class={['flex min-w-0 flex-1 flex-col gap-4 pb-8', !ready && 'mx-auto max-w-md sm:mt-12']}
		>
			{#if page.url.pathname === '/login' || ready}
				{@render children()}
			{:else if state.admission.status === 'restricted'}
				<div class="card-xl"><h1 class="card-title font-heading">{t('Platform access required', 'Accès plateforme requis')}</h1></div>
				<p class="alert alert-warning">
					{t(
						'This account does not have active platform access. Contact your administrator.',
						'Ce compte ne dispose pas d’un accès actif à la plateforme. Contactez votre administrateur.',
					)}
				</p>
				<button class="btn btn-primary" onclick={() => state.refreshAdmission()}>
					{t('Check again', 'Vérifier à nouveau')}
				</button>
			{:else if state.admission.status === 'error'}
				<div class="card-xl"><h1 class="card-title font-heading">
					{t('Unable to verify access', 'Impossible de vérifier l’accès')}
				</h1></div>
				<button class="btn btn-primary" onclick={() => state.refreshAdmission()}>
					{t('Retry', 'Réessayer')}
				</button>
			{:else}
				<p role="status" class="alert">
					<span class="loading loading-spinner"></span>
					{t('Checking access…', 'Vérification de l’accès…')}
				</p>
			{/if}
		</main>
	</div>
</div>
