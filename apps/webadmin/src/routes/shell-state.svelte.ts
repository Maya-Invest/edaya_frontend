import { goto } from '$app/navigation';
import { resolve } from '$app/paths';
import { page } from '$app/state';
import { adminSession } from '$lib/api/client';
import { restoreLocale, t } from '$lib/ui.svelte';
import { onMount } from 'svelte';
import { fromStore } from 'svelte/store';

export function createShellState() {
	const admission = fromStore(adminSession);
	let logoutError = $state('');
	let menu = $state(false);
	onMount(() => {
		restoreLocale();
		void adminSession.restore();
	});
	$effect(() => {
		if (admission.current.status === 'anonymous'
			&& page.url.pathname !== '/login') {
			void goto(resolve(`/login?returnTo=${encodeURIComponent(page.url.pathname + page.url.search)}` as '/login'), { replaceState: true });
		}
	});
	async function signOut() {
		try {
			logoutError = '';
			await adminSession.signOut();
		}
		catch {
			logoutError = t('Sign-out could not be confirmed. Please retry.', 'La déconnexion n’a pas pu être confirmée. Réessayez.');
		}
	}
	return {
		refreshAdmission: () => adminSession.restore(),
		get admission() {
			return admission.current;
		},
		get logoutError() {
			return logoutError;
		},
		get menu() {
			return menu;
		},
		set menu(next: typeof menu) {
			menu = next;
		},
		signOut,
	};
}
