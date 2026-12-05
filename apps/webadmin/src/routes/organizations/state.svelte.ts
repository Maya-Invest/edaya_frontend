import type { components } from '@maya-invest/edaya-api-client/schema';
import { platform } from '$lib/api/client';
import { createAdministrationList, createAdministrationMutation } from '$lib/state/administration.svelte';

type Organization = components['schemas']['ListOrganizationsResponse']['items'][number];
export function createOrganizationsState() {
	const list = createAdministrationList('PLATFORM_ORGANIZATION_READ', input => platform.platformUsers.listOrganizations(input));
	const mutation = createAdministrationMutation(list.refresh);
	let draft = $state({ id: '', revision: 0, name: '', email: '', phone: '', address: '', archived: false });
	let editing = $state(false);
	return { list, mutation, get draft() {
			return draft;
		}, get editing() {
			return editing;
		}, edit(row?: Organization) {
			mutation.reset();
			draft = row ? { ...row, email: row.email ?? '', phone: row.phone ?? '', address: row.address ?? '' } : { id: crypto.randomUUID(), revision: 0, name: '', email: '', phone: '', address: '', archived: false };
			editing = true;
		}, close() {
			if (!mutation.saving)
				editing = false;
		}, async save() {
			const result = await mutation.run('organization', { id: draft.id, revision: draft.revision, organization: { name: draft.name, email: draft.email || null, phone: draft.phone || null, address: draft.address || null, archived: draft.archived } }, input => platform.platformUsers.saveOrganization(input));
			if (result)
				editing = false;
		} };
}
