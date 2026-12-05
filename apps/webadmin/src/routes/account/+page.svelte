<script lang="ts">
	import { t } from '$lib/ui.svelte';
	import { createAccountState } from './state.svelte';

	const state = createAccountState();
</script>
<h1>{t('My account', 'Mon compte')}</h1>
<section class="panel"><h2>{state.admission.me?.email}</h2><p>{t('This account is signed in to platform administration.', 'Ce compte est connecté à l’administration de la plateforme.')}</p>
	{#if state.error}<p role="alert">{state.error}</p><button onclick={state.retry}>{t('Retry', 'Réessayer')}</button>{:else if state.security}<dl><dt>{t('Authenticator enabled', 'Application d’authentification activée')}</dt><dd>{state.security.totpEnabled ? t('Yes', 'Oui') : t('No', 'Non')}</dd><dt>{t('Authenticator required', 'Application d’authentification obligatoire')}</dt><dd>{state.security.totpRequired ? t('Yes', 'Oui') : t('No', 'Non')}</dd></dl>{:else}<p role="status">{t('Loading security status…', 'Chargement de l’état de sécurité…')}</p>{/if}
</section>
