<script lang="ts">
	import { page } from '$app/state';
	import { can } from '$lib/auth/platform-session';
	import DetailDialog from '$lib/components/DetailDialog.svelte';
	import MutationDialog from '$lib/components/MutationDialog.svelte';
	import { permissionLabel } from '$lib/config/permission-labels';
	import { t } from '$lib/ui.svelte';
	import { createUsersState } from './state.svelte';

	const state = createUsersState();
</script>
<h1>{t('Operators', 'Opérateurs')}</h1>
{#if !can(state.admission.me, 'PLATFORM_USER_READ')}<p role="status">{t('You do not have permission to view operators.', 'Vous n’avez pas l’autorisation de consulter les opérateurs.')}</p>
{:else}
	{#if can(state.admission.me, 'PLATFORM_USER_MANAGE')}<button class="primary" onclick={() => state.edit()}>{t('Add operator', 'Ajouter un opérateur')}</button>{/if}
	<form method="GET" class="toolbar"><label>{t('Search by email', 'Rechercher par courriel')}<input name="q" value={state.search} type="search" /></label><button>{t('Search', 'Rechercher')}</button><button type="button" onclick={() => state.revision++}>{t('Refresh', 'Actualiser')}</button></form>
	{#if state.loading}<p role="status">{t('Loading operators…', 'Chargement des opérateurs…')}</p>
	{:else if state.error}<p role="alert" class="error">{state.error}</p><button onclick={() => state.revision++}>{t('Retry', 'Réessayer')}</button>
	{:else if !state.filtered.length}<p role="status">{t('No operators match your search.', 'Aucun opérateur ne correspond à votre recherche.')}</p>
	{:else}<div class="table-wrap" role="region" tabindex="0" aria-label={t('Operators table', 'Tableau des opérateurs')}><table><thead><tr><th>{t('Email', 'Courriel')}</th><th>{t('Status', 'État')}</th><th>{t('Permissions', 'Autorisations')}</th><th>{t('Details', 'Détails')}</th></tr></thead><tbody>{#each state.filtered as row (row.id)}<tr><td>{row.email}</td><td>{row.isActive ? t('Active', 'Actif') : t('Inactive', 'Inactif')}</td><td>{row.permissions.length}</td><td><button onclick={() => state.select(row.id)} aria-label={`${t('View', 'Consulter')} ${row.email}`}>{t('View', 'Consulter')}</button>{#if can(state.admission.me, 'PLATFORM_USER_MANAGE') && row.id !== state.admission.me?.actorId}<button onclick={() => state.edit(row)}>{t('Edit access', 'Modifier l’accès')}</button>{/if}</td></tr>{/each}</tbody></table></div>{/if}
	{#if state.selected}<DetailDialog title={state.selected.email} onclose={() => state.select()}><dl><dt>{t('Status', 'État')}</dt><dd>{state.selected.isActive ? t('Active', 'Actif') : t('Inactive', 'Inactif')}</dd><dt>{t('Created', 'Création')}</dt><dd>{state.selected.createdAt}</dd><dt>{t('Last updated', 'Dernière modification')}</dt><dd>{state.selected.updatedAt}</dd></dl><h2>{t('Permissions', 'Autorisations')}</h2><ul>{#each state.selected.permissions as permission (permission)}<li>{permissionLabel(permission)}</li>{/each}</ul></DetailDialog>{/if}
	{#if !state.loading && !state.error && page.url.searchParams.has('operator') && !state.selected}<p role="status">{t('This operator is no longer available.', 'Cet opérateur n’est plus disponible.')}</p>{/if}
{/if}

{#if state.editing && can(state.admission.me, 'PLATFORM_USER_MANAGE')}<MutationDialog title={t('Operator access', 'Accès opérateur')} saving={state.mutation.saving} error={state.mutation.error} onclose={state.close}><form onsubmit={(event) => {
	event.preventDefault();
	void state.save();
}}>
	<label>{t('Verified account email', 'Courriel du compte vérifié')}<input type="email" required readonly={!!state.draft.id} bind:value={state.draft.email} /></label><small>{t('An existing account is required. You can grant only your own permissions.', 'Un compte existant est requis. Vous pouvez déléguer uniquement vos propres autorisations.')}</small>
	<fieldset><legend>{t('Permissions', 'Autorisations')}</legend>{#each state.admission.me?.permissions ?? [] as permission (permission)}<label class="check"><input type="checkbox" value={permission} bind:group={state.draft.permissions} />{permissionLabel(permission)}</label>{/each}</fieldset>
	{#if state.draft.id}<label class="check"><input type="checkbox" bind:checked={state.draft.active} />{t('Active operator', 'Opérateur actif')}</label><label>{t('Reason', 'Motif')}<textarea required minlength="3" maxlength="1000" bind:value={state.draft.reason}></textarea></label>{/if}
	<button class="primary" disabled={state.mutation.saving || !state.draft.permissions.length}>{t('Save access', 'Enregistrer l’accès')}</button></form></MutationDialog>{/if}
