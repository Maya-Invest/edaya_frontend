import { expect, test } from 'bun:test';

test('admin visual styles stay in daisyUI and its theme configuration', async () => {
	const root = import.meta.dir;
	const css = await Bun.file(`${root}/app.css`).text();
	const configuration = /@import\s[^;]+;|@(?:font-face|theme|plugin\s+"daisyui(?:\/theme)?")\s*\{[^{}]*\}/g;
	expect(css.replace(configuration, '').trim()).toBe('');
	expect(Array.from(new Bun.Glob('**/*.css').scanSync(root))).toEqual(['app.css']);

	const visualUtility = /(?:^|[\s'":])(?:bg-|text-|font-(?!heading\b)|border\b|rounded\b|shadow\b|ring\b|opacity-|outline-|tracking-|leading-|from-|via-|to-|fill-|stroke-|\[[\w-]+:)/;
	for (const path of new Bun.Glob('**/*.{svelte,html}').scanSync(root)) {
		const source = (await Bun.file(`${root}/${path}`).text()).replace('style="display: contents"', '');
		expect(source, path).not.toMatch(/<style\b|\sstyle(=|:[a-z-])|#[\da-f]{6}\b/i);
		for (const match of source.matchAll(/\bclass(?:=("[^"]*"|\{[^}]*\})|:([\w-]+))/g))
			expect(match[1] ?? match[2], path).not.toMatch(visualUtility);
	}
});
