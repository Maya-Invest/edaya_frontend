<script lang="ts">
	import { t } from '$lib/ui.svelte';
	import TestOtpPanel from '$testOtpPanel';
	import { createLoginState } from './state.svelte';

	const state = createLoginState();
</script>

<section data-theme="edaya-surface" class="card card-border gap-5 p-5 sm:p-8">
	<div class="card-xl"><h1 class="card-title font-heading">{t('Platform sign in', 'Connexion plateforme')}</h1></div>
	<p>
		{t(
			'Use the account associated with your operator access.',
			'Utilisez le compte associé à votre accès opérateur.',
		)}
	</p>
	{#if state.error}<p role="alert" class="alert alert-error alert-soft">{state.error}</p>
		{#if !state.loaded}<button class="btn h-auto min-h-10 max-w-full py-2" onclick={state.retry}>
			{t('Retry', 'Réessayer')}
		</button>{/if}{/if}
	{#if state.recoveryCodes.length}
		<h2 class="card-title font-heading">
			{t('Save your recovery codes', 'Conservez vos codes de récupération')}
		</h2>
		<p>
			{t(
				'Keep these codes in a secure place. Each can be used once.',
				'Conservez ces codes en lieu sûr. Chaque code est à usage unique.',
			)}
		</p>
		<ul class="list">
			{#each state.recoveryCodes as item (item)}<li class="list-row flex flex-wrap gap-2 py-2">
				<code data-sensitive>{item}</code>
			</li>{/each}
		</ul>
		<button class="btn h-auto min-h-10 max-w-full py-2 btn-primary" onclick={state.finishRecovery}>
			{t('I saved my codes', 'J’ai conservé mes codes')}
		</button>
	{:else if state.outcome?.state === 'registration_required'}
		<p role="status" class="alert alert-soft">
			{t(
				'An existing account is required for platform access. Contact your administrator to set up your identity.',
				'Un compte existant est nécessaire pour accéder à la plateforme. Contactez votre administrateur pour créer votre identité.',
			)}
		</p>
		<button class="btn h-auto min-h-10 max-w-full py-2" onclick={() => (state.outcome = null)}>
			{t('Use another account', 'Utiliser un autre compte')}
		</button>
	{:else}
		<form class="grid gap-4 min-w-0" onsubmit={state.submit}>
			{#if !state.outcome}
				<label class="flex min-w-0 flex-col gap-1">
					{t('Sign-in method', 'Méthode de connexion')}
					<select
						class="select focus-within:select-primary w-full min-w-0"
						bind:value={state.kind}
						disabled={state.busy || !state.loaded}
					>
						{#each state.methods?.methods.filter(m => m.available !== false) ?? [] as method (method.kind)}<option
							value={method.kind}
						>
							{method.kind === 'email' ? t('Email', 'Courriel') : t('Phone', 'Téléphone')}
						</option>{/each}
					</select>
				</label>
				<label class="flex min-w-0 flex-col gap-1">
					{state.kind === 'email'
						? t('Email address', 'Adresse courriel')
						: t('Phone number', 'Numéro de téléphone')}
					<input
						class="input focus-within:input-primary w-full min-w-0"
						type={state.kind === 'email' ? 'email' : 'tel'}
						bind:value={state.value}
						autocomplete="username"
						required
						disabled={state.busy}
					/>
				</label>
				{#if state.terms?.enforced && state.terms.document}<details>
					<summary class="link link-primary">{state.terms.document.title}</summary>
					{#each state.terms.document.sections as section, index (index)}<h2
						class="card-title font-heading"
					>
						{section.heading}
					</h2>
						{#each section.paragraphs as paragraph, index (index)}<p>{paragraph}</p>{/each}{/each}
				</details>
					<label class="flex items-start gap-2 py-1">
						<input
							class="checkbox checkbox-primary shrink-0"
							type="checkbox"
							bind:checked={state.accepted}
							required
						/>
						{t('I accept these terms', 'J’accepte ces conditions')}
					</label>{/if}
			{:else}
				{#if state.outcome.state === 'enrollment_required' && state.outcome.secret}<p>
					{t(
						'Add this setup key to your authenticator, then enter its code.',
						'Ajoutez cette clé à votre application d’authentification, puis saisissez son code.',
					)}
				</p>
					<code
						data-sensitive
						data-testid="one-time-secret"
						class="alert alert-warning block break-all select-all"
					>
						{state.outcome.secret}
					</code>{/if}
				<label class="flex min-w-0 flex-col gap-1">
					{state.recovery
						? t('Recovery code', 'Code de récupération')
						: t('Verification code', 'Code de vérification')}
					<input
						class="input focus-within:input-primary w-full min-w-0"
						data-testid="auth-code"
						data-sensitive
						bind:value={state.code}
						autocomplete="one-time-code"
						inputmode={state.recovery ? 'text' : 'numeric'}
						required
						disabled={state.busy}
					/>
				</label>
			{/if}
			<button
				class="btn h-auto min-h-10 max-w-full py-2 btn-primary"
				disabled={state.busy
					|| !state.loaded
					|| (!state.outcome && state.terms?.enforced && !state.accepted)
					|| (state.primary !== null && state.primary.lifecycle !== 'pending')}
			>
				{state.busy ? t('Please wait…', 'Veuillez patienter…') : t('Continue', 'Continuer')}
			</button>
		</form>
		<TestOtpPanel
			primary={state.primary}
			busy={state.busy}
			now={state.now}
			onCode={code => (state.code = code)}
			onClear={(code) => {
				if (state.code === code)
					state.code = '';
			}}
		/>
		{#if state.primary}<p role="status" class="alert alert-soft">
			{t('Delivery', 'Envoi')}: {state.primary.delivery} · {state.primary.lifecycle}
		</p>
			<div class="flex flex-wrap items-center gap-2">
				<button
					class="btn h-auto min-h-10 max-w-full py-2"
					disabled={state.busy || !state.resendAllowed}
					onclick={state.resend}
				>
					{t('Resend code', 'Renvoyer le code')}
				</button>
				<button
					class="btn h-auto min-h-10 max-w-full py-2"
					disabled={state.busy}
					onclick={state.updateStatus}
				>
					{t('Check delivery', 'Vérifier l’envoi')}
				</button>
			</div>{/if}
		{#if state.outcome?.state === 'totp_required'}<button
			class="btn h-auto min-h-10 max-w-full py-2"
			disabled={state.busy}
			onclick={state.toggleRecovery}
		>
			{state.recovery
				? t('Use authenticator', 'Utiliser l’application')
				: t('Use a recovery code', 'Utiliser un code de récupération')}
		</button>{/if}
		{#if state.outcome}<button
			class="btn h-auto min-h-10 max-w-full py-2"
			disabled={state.busy}
			onclick={state.restart}
		>
			{t('Start again', 'Recommencer')}
		</button>{/if}
	{/if}
	{#if !state.loaded && !state.error}<p role="status" class="alert alert-soft">
		{t('Loading sign-in options…', 'Chargement des options…')}
	</p>{/if}
</section>
