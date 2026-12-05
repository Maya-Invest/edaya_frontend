import { MediaQuery } from 'svelte/reactivity';

export function createTheme() {
	const device = new MediaQuery('(prefers-color-scheme: dark)');
	const root = document.documentElement;
	let choice = $state(root.dataset.theme?.replace('edaya-', '') ?? 'system');

	return {
		get dark() { return choice === 'dark' || (choice === 'system' && device.current); },
		get choice() { return choice; },
		select(next: string) {
			if (!['system', 'light', 'dark'].includes(next))
				return;
			choice = next;
			if (choice === 'system')
				delete root.dataset.theme;
			else
				root.dataset.theme = `edaya-${choice}`;
			try {
				localStorage.setItem('edaya-admin-theme', choice);
			}
			catch { /* Keep the in-memory preference when storage is unavailable. */ }
		},
	};
}
