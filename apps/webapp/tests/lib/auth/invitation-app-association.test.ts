import { existsSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { expect, it } from 'bun:test';

it('exposes the role-scoped invitation link route and mobile app associations', () => {
	const app = resolve(import.meta.dir, '../../..');
	expect(existsSync(resolve(app, 'src/routes/invite/[role]/[token]/+page.svelte'))).toBe(true);
	for (const route of ['invite/[token]', 'teacher/invite/[token]'])
		expect(existsSync(resolve(app, 'src/routes', route, '+page.svelte'))).toBe(false);

	const aasa = JSON.parse(readFileSync(resolve(app, 'static/.well-known/apple-app-site-association'), 'utf8'));
	expect(aasa.applinks.details).toEqual([
		{
			appIDs: ['SQFU4GGCX2.ca.maya-invest.edaya.guardian'],
			components: [{ '/': '/invite/guardian/*' }],
		},
		{
			appIDs: ['SQFU4GGCX2.ca.maya-invest.edaya.teacher'],
			components: [{ '/': '/invite/teacher/*' }],
		},
	]);

	const assetlinks = JSON.parse(readFileSync(resolve(app, 'static/.well-known/assetlinks.json'), 'utf8'));
	expect(assetlinks.map((entry: { target: { package_name: string } }) => entry.target.package_name)).toEqual([
		'ca.mayainvest.edaya.guardian',
		'ca.mayainvest.edaya.teacher',
	]);
	for (const entry of assetlinks)
		expect(entry.target.sha256_cert_fingerprints.length).toBeGreaterThanOrEqual(2);
});
