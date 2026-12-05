<script lang="ts">
	import { can } from '$lib/auth/platform-session';
	import DetailDialog from '$lib/components/DetailDialog.svelte';
	import ListStatus from '$lib/components/ListStatus.svelte';
	import MutationDialog from '$lib/components/MutationDialog.svelte';
	import { t } from '$lib/ui.svelte';
	import { createOrganizationsState } from './state.svelte';

	const state = createOrganizationsState();
</script>
<h1>{t('Organizations', 'Organisations')}</h1><p>{t('Group schools for administration. Membership grants no access to schools.', 'Regroupez les écoles pour l’administration. L’appartenance n’accorde aucun accès aux écoles.')}</p>
{#if can(state.list.admission.me, 'PLATFORM_ORGANIZATION_MANAGE')}<button class="primary" onclick={() => state.edit()}>{t('Add organization', 'Ajouter une organisation')}</button>{/if}
<ListStatus allowed={state.list.allowed} loading={state.list.loading} error={state.list.error} empty={!state.list.rows.length} retry={state.list.refresh} />
{#if state.list.allowed && !state.list.loading && !state.list.error}
	<div class="table-wrap" role="region" tabindex="0" aria-label={t('Organizations', 'Organisations')}><table><thead><tr><th>{t('Name', 'Nom')}</th><th>{t('Contact', 'Contact')}</th><th>{t('Status', 'État')}</th><th>{t('Actions', 'Actions')}</th></tr></thead><tbody>{#each state.list.rows as row (row.id)}<tr><td>{row.name}</td><td>{row.email ?? '—'}</td><td>{row.archived ? t('Archived', 'Archivée') : t('Active', 'Active')}</td><td><button onclick={() => state.list.select(row.id)}>{t('View', 'Consulter')}</button>{#if can(state.list.admission.me, 'PLATFORM_ORGANIZATION_MANAGE')}<button onclick={() => state.edit(row)}>{t('Edit', 'Modifier')}</button>{/if}</td></tr>{/each}</tbody></table></div>
	<div class="pagination"><button disabled={state.list.offset === 0} onclick={() => state.list.paginate(-1)}>{t('Previous', 'Précédent')}</button><span>{state.list.offset + 1}–{state.list.offset + state.list.rows.length}</span><button disabled={state.list.rows.length < 25} onclick={() => state.list.paginate(1)}>{t('Next', 'Suivant')}</button></div>
{/if}
{#if state.list.selected}<DetailDialog title={state.list.selected.name} onclose={() => state.list.select()}><dl><dt>{t('Email', 'Courriel')}</dt><dd>{state.list.selected.email ?? '—'}</dd><dt>{t('Phone', 'Téléphone')}</dt><dd>{state.list.selected.phone ?? '—'}</dd><dt>{t('Address', 'Adresse')}</dt><dd>{state.list.selected.address ?? '—'}</dd></dl></DetailDialog>{/if}
{#if state.editing}<MutationDialog title={t('Organization details', 'Coordonnées de l’organisation')} saving={state.mutation.saving} error={state.mutation.error} onclose={state.close}><form onsubmit={(event) => {
	event.preventDefault();
	void state.save();
}}><label>{t('Name', 'Nom')}<input required maxlength="200" bind:value={state.draft.name} /></label><label>{t('Email', 'Courriel')}<input type="email" maxlength="254" bind:value={state.draft.email} /></label><label>{t('Phone', 'Téléphone')}<input type="tel" maxlength="50" bind:value={state.draft.phone} /></label><label>{t('Address', 'Adresse')}<textarea maxlength="1000" bind:value={state.draft.address}></textarea></label><label class="check"><input type="checkbox" bind:checked={state.draft.archived} />{t('Archive this organization', 'Archiver cette organisation')}</label><small>{t('Only organizations without schools can be archived.', 'Seules les organisations sans école peuvent être archivées.')}</small><button class="primary" disabled={state.mutation.saving}>{t('Save', 'Enregistrer')}</button></form></MutationDialog>{/if}
