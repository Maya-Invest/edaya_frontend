<script lang="ts">
	import type { components } from '$lib/api/schema';
	import { resolve } from '$app/paths';
	import { page } from '$app/state';
	import { resetBootstrapSession } from '$lib/auth/bootstrap';
	import { completeAuthSignIn } from '$lib/auth/complete-sign-in';
	import { invitationClaims as api, switchInvitationAccount } from '$lib/auth/invitation-claims';
	import TermsAcceptance from '$lib/components/auth/TermsAcceptance.svelte';
	import LanguageSelector from '$lib/components/layout/LanguageSelector.svelte';
	import BrandLogo from '$lib/components/ui/BrandLogo.svelte';
	import Button from '$lib/components/ui/button/button.svelte';
	import Input from '$lib/components/ui/input/input.svelte';
	import Label from '$lib/components/ui/label/label.svelte';
	import { mobileAppStoreUrls } from '$lib/env/app-env';
	import { lang, t } from '$lib/i18n';
	import { PasswordlessPanelState } from '$lib/smart-components/passwordless-panel/passwordless-panel-state.svelte';
	import PasswordlessPanel from '$lib/smart-components/passwordless-panel/PasswordlessPanel.svelte';
	import { ApiError } from '@maya-invest/edaya-api-client';
	import { onMount, tick, untrack } from 'svelte';

	const terms = new PasswordlessPanelState();
	let review = $state<components['schemas']['InvitationClaimReview'] | null>(null);
	let accepted = $state<components['schemas']['InvitationClaimResult'] | null>(null);
	let signInContact = $state('');
	let contactConfirmed = $state(false);
	let authenticatorCode = $state('');
	let secret = $state('');
	let signIn = $state(false);
	let enroll = $state(false);
	let loading = $state(true);
	let busy = $state(false);
	let error = $state('');
	let copied = $state(false);
	let requestId = '';
	let heading: HTMLHeadingElement;

	const token = $derived(page.params.token?.trim() ?? '');
	const mobileRole = $derived(review && review.kind !== 'staff' ? review.kind : null);
	const storeUrls = $derived(mobileRole ? mobileAppStoreUrls(mobileRole) : null);

	async function focusStep() {
		await tick();
		heading?.focus();
	}

	$effect(() => {
		const locale = $lang;
		if (review?.kind === 'staff' && review.action === 'register')
			untrack(() => void terms.loadTerms(locale));
	});

	function showError(reason: unknown) {
		const key = reason instanceof ApiError ? (reason.body as { code?: string })?.code : undefined;
		if (key === 'terms_version_changed') {
			void terms.loadTerms($lang);
			terms.termsAccepted = false;
		}
		if (key === 'authenticator_required') {
			enroll = true;
			signIn = true;
		}
		if (key === 'invitation_account_mismatch' && review)
			review = { ...review, action: 'switch_account' };
		if (key === 'sign_in_required' && review)
			review = { ...review, action: 'sign_in' };
		if (key === 'terms_version_changed')
			error = 'auth.termsChanged';
		else if (key === 'invitation_account_mismatch' || key === 'sign_in_required')
			error = '';
		else
			error = key === 'rate_limited' ? 'invitation.limited' : key === 'authenticator_required' ? 'invitation.signInAgain' : reason instanceof ApiError && reason.status < 500 ? 'invitation.invalidCode' : 'dataState.error';
	}

	async function verify() {
		if (!token) {
			loading = false;
			error = 'invitation.invalidCode';
			return;
		}
		busy = true;
		loading = true;
		error = '';
		try {
			review = await api.verifyInvitationClaim({ token });
			terms.reset();
			contactConfirmed = false;
			secret = '';
			authenticatorCode = '';
			requestId = crypto.randomUUID();
			signIn = false;
			await focusStep();
		}
		catch (reason) {
			review = null;
			showError(reason);
		}
		finally {
			busy = false;
			loading = false;
		}
	}

	onMount(() => {
		void verify();
	});

	async function authorize() {
		if (!review || review.kind !== 'staff' || busy)
			return;
		busy = true;
		error = '';
		try {
			if (review.action === 'switch_account') {
				await switchInvitationAccount();
				busy = false;
				await verify();
				return;
			}
			if (review.action === 'sign_in') {
				signIn = true;
				await focusStep();
				return;
			}
			const document = terms.terms?.document;
			const response = await api.completeInvitationClaim({
				claim: review.claim,
				requestId,
				...(review.action === 'register' && terms.terms?.enforced && terms.termsAccepted && document ? { termsAcceptance: { accepted: true, version: document.version, locale: document.locale } } : {}),
				...(secret ? { authenticatorCode } : {}),
			});
			if (response.state === 'enrollment_required') {
				secret = response.secret ?? '';
			}
			else {
				accepted = response;
				review = null;
				terms.reset();
				secret = '';
				authenticatorCode = '';
				contactConfirmed = false;
				resetBootstrapSession();
				if (typeof window !== 'undefined')
					window.history.replaceState({}, '', resolve('/invite'));
			}
			await focusStep();
			if (accepted && !accepted.recoveryCodes?.length)
				await loadWorkspace();
		}
		catch (reason) { showError(reason); }
		finally { busy = false; }
	}

	async function resume() {
		if (review)
			review = { ...review, action: 'accept' };
		enroll = false;
		signIn = false;
		error = '';
		await focusStep();
	}

	async function loadWorkspace() {
		try {
			if (!accepted)
				return;
			resetBootstrapSession();
			if (!await completeAuthSignIn(undefined, { replaceState: true }, accepted.schoolId))
				error = 'dataState.error';
		}
		catch { error = 'dataState.error'; }
	}

	async function copyCurrentLink() {
		if (typeof window === 'undefined' || !navigator.clipboard)
			return;
		try {
			await navigator.clipboard.writeText(window.location.href);
			copied = true;
		}
		catch {
			copied = false;
		}
	}
</script>

<main class="min-h-screen bg-background px-4 py-8">
	<div class="mx-auto min-w-0 max-w-md space-y-5 rounded-collection bg-card p-4 [overflow-wrap:anywhere] sm:p-6">
		<div class="flex flex-wrap items-center justify-between gap-2"><BrandLogo /><LanguageSelector /></div>
		<h1 tabindex="-1" bind:this={heading} class="font-display text-2xl font-semibold">{$t('invitation.accept.title')}</h1>
		{#if error}<p role="alert" class="text-sm text-destructive">{$t(error)}</p>{/if}

		{#if loading && !review && !accepted}
			<p role="status" class="text-sm text-muted-foreground">{$t('dataState.loading')}</p>
		{:else if accepted}
			<p role="status">{$t('invitation.accept.success')}</p>
			{#if accepted.recoveryCodes?.length}<p>{$t('invitation.recovery')}</p><pre data-sensitive class="whitespace-pre-wrap break-all">{accepted.recoveryCodes.join('\n')}</pre>{/if}
			<Button class="h-auto min-h-12 max-w-full whitespace-normal" onclick={loadWorkspace}>{$t(error ? 'invitation.refresh' : 'auth.continue')}</Button>
		{:else if signIn}
			<PasswordlessPanel bind:email={signInContact} {enroll} onComplete={resume} onReauthenticationRequired={() => enroll = false} />
		{:else if mobileRole && review}
			<p class="font-medium">{review.schoolName} · {$t(`invitation.kind.${mobileRole}`)}</p>
			<p class="text-sm text-muted-foreground">{review.maskedContact}</p>
			<div class="space-y-3 rounded-lg border border-border bg-muted/40 p-4">
				<h2 class="font-display text-lg font-semibold">{$t(`invitation.mobileApp.title.${mobileRole}`)}</h2>
				<p class="text-sm text-muted-foreground">{$t(`invitation.mobileApp.hint.${mobileRole}`)}</p>
				<div class="flex flex-col gap-2">
					{#if storeUrls?.ios}
						<a href={storeUrls.ios} rel="noreferrer noopener" target="_blank" class="inline-flex min-h-12 items-center justify-center rounded-md bg-primary px-4 py-2 text-center text-sm font-medium text-primary-foreground">{$t('invitation.mobileApp.appStore')}</a>
					{/if}
					{#if storeUrls?.android}
						<a href={storeUrls.android} rel="noreferrer noopener" target="_blank" class="inline-flex min-h-12 items-center justify-center rounded-md bg-primary px-4 py-2 text-center text-sm font-medium text-primary-foreground">{$t('invitation.mobileApp.playStore')}</a>
					{/if}
					{#if !storeUrls?.ios && !storeUrls?.android}
						<p class="text-sm text-muted-foreground">{$t('invitation.mobileApp.storeComingSoon')}</p>
					{/if}
					<Button type="button" variant="outline" class="h-auto min-h-12 whitespace-normal" onclick={() => window.location.reload()}>{$t('invitation.mobileApp.openApp')}</Button>
					<Button type="button" variant="ghost" class="h-auto min-h-12 whitespace-normal" onclick={copyCurrentLink}>{$t(copied ? 'invitation.copyInviteLinkSuccess' : 'invitation.copyInviteLink')}</Button>
				</div>
			</div>
		{:else if review}
			<p class="font-medium">{review.schoolName} · {$t(`invitation.kind.${review.kind}`)}</p>
			<p class="text-sm text-muted-foreground">{review.maskedContact}</p>
			{#if review.action === 'switch_account'}
				<div role="alert" class="rounded-lg border border-destructive/30 bg-destructive/10 p-3 text-sm text-foreground">
					{review.currentAccountMaskedContact
						? $t('invitation.accountMismatchNamed', { account: review.currentAccountMaskedContact })
						: $t('invitation.accountMismatch')}
				</div>
			{/if}
			<form class="space-y-4" onsubmit={(event) => {
				event.preventDefault();
				void authorize();
			}}>
				{#if review.action === 'register'}
					<label class="flex items-start gap-2.5 text-sm">
						<input type="checkbox" class="mt-1 h-4 w-4 rounded border-input" bind:checked={contactConfirmed} disabled={busy} />
						<span>{$t('invitation.confirmContact', { contact: review.maskedContact })}</span>
					</label>
					<TermsAcceptance flow={terms} disabled={busy} onRetry={() => void terms.loadTerms($lang)} />
					{#if secret}
						<p>{$t('invitation.authenticator')}</p><code data-sensitive class="break-all">{secret}</code>
						<Label for="factor">{$t('auth.verifyCode')}</Label>
						<Input id="factor" inputmode="numeric" maxlength={6} bind:value={authenticatorCode} required />
					{/if}
				{/if}
				<Button
					class="h-auto min-h-12 max-w-full whitespace-normal text-center"
					type="submit"
					disabled={busy || (review.action === 'register' && (!contactConfirmed || !terms.termsReady))}
				>
					{$t(review.action === 'register' ? 'invitation.registerAccept' : review.action === 'accept' ? 'invitation.accept.cta' : review.action === 'sign_in' ? 'invitation.accept.signIn' : 'invitation.otherAccount')}
				</Button>
			</form>
		{:else}
			<div class="space-y-3">
				<Button type="button" variant="outline" class="h-auto min-h-12 whitespace-normal" onclick={() => void verify()}>{$t('invitation.accept.retry')}</Button>
				<div><a href={resolve('/login')} class="text-sm font-medium text-primary hover:underline">{$t('invitation.accept.goToLogin')}</a></div>
			</div>
		{/if}
	</div>
</main>
