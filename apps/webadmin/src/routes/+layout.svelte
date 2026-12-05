<script lang="ts">
	import { page } from '$app/state';
	import { visibleNavigation } from '$lib/config/navigation';
	import { selectLocale, t, ui } from '$lib/ui.svelte';
	import { createShellState } from './shell-state.svelte';
	import '../app.css';

	const { children } = $props();
	const state = createShellState();
</script>

<svelte:head><title>EDaya Admin</title></svelte:head>
<a class="skip" href="#main">{t('Skip to content', 'Aller au contenu')}</a>
<header class="topbar">
	<a href="/" class="brand"><img src="/brand/edaya-horizontal-couleur.svg" alt="EDaya" width="110" height="36" /> <span>Admin</span></a>
	<div class="actions">
		<label class="language"><span class="sr-only">{t('Language', 'Langue')}</span><select value={ui.locale} onchange={event => selectLocale(event.currentTarget.value)}><option value="fr">Français</option><option value="en">English</option></select></label>
		{#if state.admission.status === 'ready' || state.admission.status === 'restricted'}<button onclick={state.signOut}>{t('Sign out', 'Se déconnecter')}</button>{/if}
	</div>
</header>
{#if state.logoutError}<p role="alert">{state.logoutError}<button onclick={state.signOut}>{t('Retry', 'Réessayer')}</button></p>{/if}
{#if page.url.pathname === '/login'}
	<main id="main" class="auth-page">{@render children()}</main>
{:else if state.admission.status === 'loading' || state.admission.status === 'anonymous'}
	<main id="main"><p role="status">{t('Checking access…', 'Vérification de l’accès…')}</p></main>
{:else if state.admission.status === 'restricted'}
	<main id="main"><h1>{t('Platform access required', 'Accès plateforme requis')}</h1><p>{t('This account does not have active platform access. Contact your administrator.', 'Ce compte ne dispose pas d’un accès actif à la plateforme. Contactez votre administrateur.')}</p><button onclick={() => state.refreshAdmission()}>{t('Check again', 'Vérifier à nouveau')}</button></main>
{:else if state.admission.status === 'error'}
	<main id="main"><h1>{t('Unable to verify access', 'Impossible de vérifier l’accès')}</h1><button onclick={() => state.refreshAdmission()}>{t('Retry', 'Réessayer')}</button></main>
{:else}
	<div class="workspace">
		<button class="menu-toggle" aria-expanded={state.menu} onclick={() => state.menu = !state.menu}>{t('Navigation', 'Navigation')}</button>
		<nav class:expanded={state.menu} aria-label={t('Platform', 'Plateforme')}>
			{#each visibleNavigation(state.admission.me) as item (item.href)}<a href={item.href} aria-current={page.url.pathname === item.href ? 'page' : undefined} onclick={() => state.menu = false}>{t(item.label, item.french)}</a>{/each}
		</nav>
		<main id="main">{@render children()}</main>
	</div>
{/if}
