<script lang="ts">
	import { t } from '$lib/ui.svelte';
	import { createAccountState } from './state.svelte';

	const state = createAccountState();
</script>

<div class="card-xl"><h1 class="card-title font-heading">{t('My account', 'Mon compte')}</h1></div>
<section data-theme="edaya-surface" class="card card-border min-w-0 gap-3 p-4 sm:p-5">
	<h2 class="card-title font-heading">{state.admission.me?.email}</h2>
	<p>
		{t(
			'This account is signed in to platform administration.',
			'Ce compte est connecté à l’administration de la plateforme.',
		)}
	</p>
	{#if state.error}<p role="alert" class="alert alert-soft alert-error">{state.error}</p>
		<button class="btn h-auto min-h-10 max-w-full py-2" onclick={state.retry}>
			{t('Retry', 'Réessayer')}
		</button>{:else if state.security}<dl class="grid grid-cols-1 gap-x-4 gap-y-2 sm:grid-cols-2">
		<dt class="fieldset-legend block py-0 whitespace-normal">
			{t('Authenticator enabled', 'Application d’authentification activée')}
		</dt>
		<dd class="min-w-0">{state.security.totpEnabled ? t('Yes', 'Oui') : t('No', 'Non')}</dd>
		<dt class="fieldset-legend block py-0 whitespace-normal">
			{t('Authenticator required', 'Application d’authentification obligatoire')}
		</dt>
		<dd class="min-w-0">{state.security.totpRequired ? t('Yes', 'Oui') : t('No', 'Non')}</dd>
	</dl>{:else}<p role="status" class="alert alert-soft">
		{t('Loading security status…', 'Chargement de l’état de sécurité…')}
	</p>{/if}
</section>
