import { expect, test } from 'bun:test';

import brand from '../../../design-system/tokens.json';
import { adminThemes, design } from './lib/design';

test('both admin palettes and role themes use daisyUI tokens only', () => {
	const themes = adminThemes(brand);
	for (const mode of ['light', 'dark'] as const) {
		const c = brand.colors[mode];
		expect(themes.find(theme => theme.name === `edaya-${mode}`)).toMatchObject({
			'--root-bg': c.background,
			'--color-primary': c.primary,
			'--color-base-100': c.card,
			'--radius-field': `${brand.radius.action}px`,
			'--radius-box': `${brand.radius.collection}px`,
		});
	}
	for (const theme of themes) {
		for (const token of Object.keys(theme))
			expect(token).toMatch(/^(?:name|color-scheme|default|prefersdark|--[a-z0-9-]+)$/);
	}
});

test('admin visual styles stay in daisyUI and its theme configuration', async () => {
	const root = import.meta.dir;
	const css = await Bun.file(`${root}/app.css`).text();
	const configuration = /@import\s[^;]+;|@(?:font-face|theme inline|plugin\s+"daisyui(?:\/theme)?")\s*\{[^{}]*\}/g;
	expect(css.replace('@plugin "../daisy-theme.mjs";', '').replace(configuration, '').trim()).toBe('');
	expect(Array.from(new Bun.Glob('**/*.css').scanSync(root))).toEqual(['app.css']);

	const visualUtility = /(?:^|[\s'":])(?:bg-|text-|font-(?!heading\b)|border\b|rounded\b|shadow\b|ring\b|opacity-|outline-|tracking-|leading-|from-|via-|to-|fill-|stroke-|\[[\w-]+:)/;
	const localComponentStyle = /(?:^|[\s'":])(?:btn|badge|alert|card|input|select(?!-all)|textarea|checkbox|stat|link|font-heading)(?:-[\w-]+)?(?=$|[\s'"])/;
	for (const [name, classes] of Object.entries(design))
		expect(classes, name).not.toMatch(visualUtility);
	for (const path of new Bun.Glob('**/*.{svelte,html}').scanSync(root)) {
		const source = (await Bun.file(`${root}/${path}`).text()).replace('style="display: contents"', '');
		expect(source, path).not.toMatch(/<style\b|\sstyle(=|:[a-z-])|#[\da-f]{6}\b/i);
		for (const match of source.matchAll(/\bclass(?:=("[^"]*"|\{[^}]*\})|:([\w-]+))/g)) {
			const classes = match[1] ?? match[2];
			expect(classes, path).not.toMatch(visualUtility);
			expect(classes, path).not.toMatch(localComponentStyle);
		}
	}
});
