import { MediaQuery } from 'svelte/reactivity';

function remember(key: string, value: string) {
	try {
		localStorage.setItem(key, value);
	}
	catch { /* Keep the in-memory preference when storage is unavailable. */ }
}

export function createTheme() {
	const device = new MediaQuery('(prefers-color-scheme: dark)');
	const root = document.documentElement;
	let choice = $state(root.dataset.mode ?? 'system');
	let palette = $state(root.dataset.palette ?? 'edaya');
	const dark = $derived(choice === 'dark' || (choice === 'system' && device.current));

	$effect.pre(() => {
		const mode = dark ? 'dark' : 'light';
		root.dataset.mode = choice;
		root.dataset.palette = palette;
		root.dataset.theme = palette === 'edaya' ? `edaya-${mode}` : mode;
	});

	return {
		get dark() { return dark; },
		get choice() { return choice; },
		get palette() { return palette; },
		selectPalette(next: string) {
			if (next !== 'edaya' && next !== 'default')
				return;
			palette = next;
			remember('edaya-admin-palette', palette);
		},
		select(next: string) {
			if (!['system', 'light', 'dark'].includes(next))
				return;
			choice = next;
			remember('edaya-admin-theme', choice);
		},
	};
}
