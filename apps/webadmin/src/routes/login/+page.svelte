<script lang="ts">
	import { t } from '$lib/ui.svelte';
	import TestOtpPanel from '$testOtpPanel';
	import { createLoginState } from './state.svelte';

	const state = createLoginState();
</script>
<section class="panel auth-card">
	<h1>{t('Platform sign in', 'Connexion plateforme')}</h1>
	<p>{t('Use the account associated with your operator access.', 'Utilisez le compte associé à votre accès opérateur.')}</p>
	{#if state.error}<p role="alert" class="error">{state.error}</p>{#if !state.loaded}<button onclick={state.retry}>{t('Retry', 'Réessayer')}</button>{/if}{/if}
	{#if state.recoveryCodes.length}
		<h2>{t('Save your recovery codes', 'Conservez vos codes de récupération')}</h2><p>{t('Keep these codes in a secure place. Each can be used once.', 'Conservez ces codes en lieu sûr. Chaque code est à usage unique.')}</p><ul>{#each state.recoveryCodes as item (item)}<li><code>{item}</code></li>{/each}</ul><button class="primary" onclick={state.finishRecovery}>{t('I saved my codes', 'J’ai conservé mes codes')}</button>
	{:else if state.outcome?.state === 'registration_required'}
		<p role="status">{t('An existing account is required for platform access. Contact your administrator to set up your identity.', 'Un compte existant est nécessaire pour accéder à la plateforme. Contactez votre administrateur pour créer votre identité.')}</p><button onclick={() => state.outcome = null}>{t('Use another account', 'Utiliser un autre compte')}</button>
	{:else}
		<form onsubmit={state.submit}>
			{#if !state.outcome}
				<label>{t('Sign-in method', 'Méthode de connexion')}<select bind:value={state.kind} disabled={state.busy || !state.loaded}>{#each state.methods?.methods.filter(m => m.available !== false) ?? [] as method (method.kind)}<option value={method.kind}>{method.kind === 'email' ? t('Email', 'Courriel') : t('Phone', 'Téléphone')}</option>{/each}</select></label>
				<label>{state.kind === 'email' ? t('Email address', 'Adresse courriel') : t('Phone number', 'Numéro de téléphone')}<input type={state.kind === 'email' ? 'email' : 'tel'} bind:value={state.value} autocomplete="username" required disabled={state.busy} /></label>
				{#if state.terms?.enforced && state.terms.document}<details><summary>{state.terms.document.title}</summary>{#each state.terms.document.sections as section, index (index)}<h2>{section.heading}</h2>{#each section.paragraphs as paragraph, index (index)}<p>{paragraph}</p>{/each}{/each}</details><label class="check"><input type="checkbox" bind:checked={state.accepted} required />{t('I accept these terms', 'J’accepte ces conditions')}</label>{/if}
			{:else}
				{#if state.outcome.state === 'enrollment_required' && state.outcome.secret}<p>{t('Add this setup key to your authenticator, then enter its code.', 'Ajoutez cette clé à votre application d’authentification, puis saisissez son code.')}</p><code class="secret">{state.outcome.secret}</code>{/if}
				<label>{state.recovery ? t('Recovery code', 'Code de récupération') : t('Verification code', 'Code de vérification')}<input data-testid="auth-code" data-sensitive bind:value={state.code} autocomplete="one-time-code" inputmode={state.recovery ? 'text' : 'numeric'} required disabled={state.busy} /></label>
			{/if}
			<button class="primary" disabled={state.busy || !state.loaded || (!state.outcome && state.terms?.enforced && !state.accepted) || (state.primary !== null && state.primary.lifecycle !== 'pending')}>{state.busy ? t('Please wait…', 'Veuillez patienter…') : t('Continue', 'Continuer')}</button>
		</form>
		<TestOtpPanel primary={state.primary} busy={state.busy} now={state.now} onCode={code => state.code = code} onClear={(code) => {
			if (state.code === code)
				state.code = '';
		}} />
		{#if state.primary}<p role="status">{t('Delivery', 'Envoi')}: {state.primary.delivery} · {state.primary.lifecycle}</p><div class="actions"><button disabled={state.busy || !state.resendAllowed} onclick={state.resend}>{t('Resend code', 'Renvoyer le code')}</button><button disabled={state.busy} onclick={state.updateStatus}>{t('Check delivery', 'Vérifier l’envoi')}</button></div>{/if}
		{#if state.outcome?.state === 'totp_required'}<button disabled={state.busy} onclick={state.toggleRecovery}>{state.recovery ? t('Use authenticator', 'Utiliser l’application') : t('Use a recovery code', 'Utiliser un code de récupération')}</button>{/if}
		{#if state.outcome}<button disabled={state.busy} onclick={state.restart}>{t('Start again', 'Recommencer')}</button>{/if}
	{/if}
	{#if !state.loaded && !state.error}<p role="status">{t('Loading sign-in options…', 'Chargement des options…')}</p>{/if}
</section>
