import type { components } from '@maya-invest/edaya-api-client/schema';
import { page } from '$app/state';
import { platform, errorMessage } from '$lib/api/client';
import { can } from '$lib/auth/platform-session';
import { createAdministrationList, createAdministrationMutation } from '$lib/state/administration.svelte';
import { SvelteDate } from 'svelte/reactivity';

type Integration = components['schemas']['ListIntegrationsResponse']['items'][number];
type Action = Integration['actionScopes'][number];
export function createIntegrationsState() {
	const list = createAdministrationList('S2S_CLIENT_READ', input => platform.platformUsers.listIntegrations({ ...input, ...(page.url.searchParams.get('schoolId') ? { schoolId: page.url.searchParams.get('schoolId')! } : {}) }));
	const mutation = createAdministrationMutation(list.refresh);
	let catalog = $state<components['schemas']['PermissionCatalogEntry'][]>([]);
	let catalogError = $state('');
	let editing = $state<'' | 'create' | 'update' | 'rotate' | 'revoke'>('');
	let target = $state<Integration>();
	let secret = $state('');
	let draft = $state({ schoolId: '', clientId: '', accessClass: 'read' as 'read' | 'write', actionScopes: [] as Action[], expiresAt: '', reason: '' });
	$effect(() => {
		const me = list.admission.me;
		let current = true;
		catalog = [];
		catalogError = '';
		if (can(me, 'S2S_CLIENT_MANAGE')) {
			void platform.authorization.permissionCatalog().then((result) => {
				if (current)
					catalog = result.items;
			}).catch((error) => {
				if (current)
					catalogError = errorMessage(error);
			});
		}
		return () => {
			current = false;
		};
	});
	$effect(() => {
		if (!can(list.admission.me, 'S2S_CLIENT_MANAGE')) {
			secret = '';
			editing = '';
		}
	});
	return { list, mutation, get catalogError() {
			return catalogError;
		}, get editing() {
			return editing;
		}, get target() {
			return target;
		}, get draft() {
			return draft;
		}, get secret() {
			return secret;
		}, get scopes() {
			return catalog.filter(item => item.s2sAccess !== 'none' && (draft.accessClass === 'write' || item.s2sAccess === 'read'));
		}, edit(action: typeof editing, row?: Integration) {
			mutation.reset();
			target = row;
			secret = '';
			editing = action;
			draft = { schoolId: row?.schoolId ?? '', clientId: row?.clientId ?? '', accessClass: row?.accessClass ?? 'read', actionScopes: [...(row?.actionScopes ?? [])], expiresAt: row?.expiresAt ? new SvelteDate(Date.parse(row.expiresAt) - new SvelteDate().getTimezoneOffset() * 60000).toISOString().slice(0, 16) : '', reason: '' };
		}, changeClass(value: 'read' | 'write') {
			draft.accessClass = value;
			draft.actionScopes = draft.actionScopes.filter(action => catalog.some(item => item.permission === action && (value === 'write' || item.s2sAccess === 'read')));
		}, close() {
			if (!mutation.saving) {
				editing = '';
				secret = '';
			}
		}, clearSecret() {
			secret = '';
		}, async save() {
			const common = { accessClass: draft.accessClass, actionScopes: draft.actionScopes, expiresAt: draft.expiresAt ? new SvelteDate(draft.expiresAt).toISOString() : null };
			let result: Integration | (Integration & {
				apiKey: string;
			}) | undefined;
			if (editing === 'create')
				result = await mutation.run('integration.create', { ...common, schoolId: draft.schoolId, clientId: draft.clientId }, input => platform.platformUsers.createIntegration(input));
			else if (target && editing === 'update')
				result = await mutation.run('integration.update', { ...common, id: target.id, revision: target.revision, reason: draft.reason }, input => platform.platformUsers.updateIntegration(input));
			else if (target && editing === 'rotate')
				result = await mutation.run('integration.rotate', { id: target.id, revision: target.revision, reason: draft.reason }, input => platform.platformUsers.rotateIntegration(input));
			else if (target && editing === 'revoke')
				result = await mutation.run('integration.revoke', { id: target.id, revision: target.revision, reason: draft.reason }, input => platform.platformUsers.revokeIntegration(input));
			if (result) {
				secret = 'apiKey' in result ? result.apiKey : '';
				editing = '';
			}
		} };
}
