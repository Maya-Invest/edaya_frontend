<script lang="ts">
	import { can } from '$lib/auth/platform-session';
	import ListStatus from '$lib/components/ListStatus.svelte';
	import MutationDialog from '$lib/components/MutationDialog.svelte';
	import { t, ui } from '$lib/ui.svelte';
	import { settingsTabs } from './sections';
	import { createSettingsState } from './state.svelte';

	const state = createSettingsState();
</script>
<h1>{t('Settings', 'Paramètres')}</h1>
<p>{t('Manage platform operations and the defaults and limits that apply to schools.', 'Gérez les opérations de la plateforme ainsi que les valeurs par défaut et les limites applicables aux écoles.')}</p>
<nav class="tabs" aria-label={t('Settings views', 'Vues des paramètres')}>
	{#each settingsTabs as tab (tab.id)}<a href={tab.id === 'platform' ? '/settings' : '/settings?tab=schools'} aria-current={state.tab === tab.id ? 'page' : undefined}>{t(...tab.title)}</a>{/each}
</nav>
<ListStatus allowed={can(state.admission.me, 'PLATFORM_SETTINGS_READ')} loading={state.loading} error={state.error} empty={false} retry={state.refresh} />
{#if state.snapshot}
	{#if state.saved}<p role="status">{t('Settings saved.', 'Paramètres enregistrés.')}</p>{/if}
	{#if state.tab === 'schools'}
		<aside class="scope-note" aria-label={t('School policy scope', 'Portée des règles des écoles')}>
			<p>{t('Limits apply to every school. Defaults apply to all schools that inherit them, including existing schools.', 'Les limites s’appliquent à toutes les écoles. Les valeurs par défaut s’appliquent aux écoles qui en héritent, y compris les écoles existantes.')}</p>
			<p>{t('School-specific preferences are managed in the school app: School administration → Preferences. Schools can inherit, enable when allowed, or disable automatic invitations and teacher codes.', 'Les préférences propres à une école se gèrent dans l’application école : Administration de l’école → Préférences. Les écoles peuvent hériter, activer lorsque permis ou désactiver les invitations automatiques et les codes enseignant.')}</p>
		</aside>
	{/if}
	<div class="settings-sections">
		{#each state.sections as section (section.id)}
			<section class="panel settings-section" aria-labelledby={`settings-${section.id}`}>
				<header>
					<h2 id={`settings-${section.id}`}>{t(...section.title)}</h2>
					{#if can(state.admission.me, 'PLATFORM_SETTINGS_MANAGE')}<button aria-label={t('Edit ', 'Modifier : ') + t(...section.title)} onclick={() => state.edit(section)}>{t('Edit', 'Modifier')}</button>{/if}
				</header>
				<p class="section-scope">{t(...section.description)}</p>
				<dl class="settings-facts">
					{#each section.fields as field (field.key)}
						<div>
							<dt>{t(...field.label)}</dt>
							<dd>
								<strong>{field.kind === 'toggle' ? state.snapshot[field.key] ? t('Enabled', 'Activé') : t('Disabled', 'Désactivé') : state.snapshot[field.key].toLocaleString(ui.locale)}</strong>
								{#if field.key === 'profilePhotoMaxBytes'}<span class="size-summary"> · {(state.snapshot.profilePhotoMaxBytes / 1048576).toLocaleString(ui.locale, { maximumFractionDigits: 3 })} {t('MiB', 'Mio')}</span>{/if}
								<small>{t(...field.description)}</small>
							</dd>
						</div>
					{/each}
				</dl>
			</section>
		{/each}
		<section class="panel spark-notice" aria-labelledby="settings-spark">
			<h2 id="settings-spark">Spark — {t('Blocked', 'Bloqué')}</h2>
			<p>{t('Spark settings cannot be changed until the Spark application enforces these policies and has been verified.', 'Les paramètres Spark ne peuvent pas être modifiés tant que l’application Spark n’applique pas ces règles et n’a pas été vérifiée.')}</p>
		</section>
	</div>
{/if}
{#if state.editing && state.draft}
	<MutationDialog title={t('Edit ', 'Modifier : ') + t(...state.editing.title)} saving={state.mutation.saving} error={state.saveError} onclose={state.close}>
		<p>{t(...state.editing.description)}</p>
		<form onsubmit={(event) => {
			event.preventDefault();
			void state.save();
		}}>
			<fieldset class="settings-fields" disabled={state.mutation.saving}>
				<legend class="sr-only">{t(...state.editing.title)}</legend>
				{#each state.editing.fields as field (field.key)}
					<div>
						{#if field.kind === 'toggle'}
							<label class="check"><input type="checkbox" aria-describedby={`hint-${field.key}`} bind:checked={state.draft[field.key]} />{t(...field.label)}</label>
						{:else}
							<label>{t(...field.label)}<input type="number" min={field.min} max={field.max} step="1" required aria-describedby={`hint-${field.key}`} bind:value={state.draft[field.key]} /></label>
						{/if}
						<small id={`hint-${field.key}`}>{t(...field.description)}</small>
					</div>
				{/each}
				<label>{t('Reason for the change', 'Motif du changement')}<textarea required minlength="3" maxlength="1000" bind:value={state.reason}></textarea></label>
			</fieldset>
			<button class="primary" disabled={state.mutation.saving}>{state.mutation.saving ? t('Saving…', 'Enregistrement…') : t('Save changes', 'Enregistrer les modifications')}</button>
		</form>
	</MutationDialog>
{/if}

<style>
	.settings-sections { display: grid; gap: 24px; max-width: 72rem; }
	.settings-section header { display: flex; justify-content: space-between; align-items: start; flex-wrap: wrap; gap: 16px; }
	.settings-section h2, .spark-notice h2 { margin: 0; }
	.section-scope, .scope-note, .size-summary { color: hsl(var(--muted-foreground)); }
	.scope-note { max-width: 72rem; margin-bottom: 24px; }
	.settings-facts { display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 20rem), 1fr)); gap: 24px; }
	.settings-facts dt { margin: 0 0 8px; }
	.settings-facts small, .settings-fields small { margin-top: 8px; }
	.settings-fields { border: 0; padding: 0; min-width: 0; gap: 24px; }
	.spark-notice { border-style: dashed; }
</style>
