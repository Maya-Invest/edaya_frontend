<script lang="ts">
	import type { SchoolNotificationTemplatesRow } from '$lib/api/notification-templates-data';
	import Button from '$lib/components/ui/button/button.svelte';
	import Checkbox from '$lib/components/ui/checkbox/checkbox.svelte';
	import FormModal from '$lib/components/ui/FormModal.svelte';
	import SelectField from '$lib/components/ui/SelectField.svelte';
	import { t } from '$lib/i18n';
	import { onMount, untrack } from 'svelte';
	import { getNotificationsPageState } from '../notifications-page.svelte';

	let { open = $bindable(false), document }: { open?: boolean; document: SchoolNotificationTemplatesRow } = $props();
	const pageState = getNotificationsPageState();
	type Policy = NonNullable<SchoolNotificationTemplatesRow['phonePolicy']>;
	type Purpose = keyof Policy;
	type Method = 'sms' | 'whatsapp';
	const purposes = ['business', 'invitation'] as const;
	const methods = ['sms', 'whatsapp'] as const;
	const initial = untrack(() => document);
	const legacySms = { allowed: ['sms' as const], default: 'sms' as const };
	const original: Policy = initial.phonePolicy ?? {
		business: legacySms,
		invitation: initial.invitationSmsEnabled ? legacySms : { allowed: [], default: null },
	};
	const draft = $state<Policy>($state.snapshot(original));
	let available = $state<Record<Purpose, Method[]> | null>(null);
	let failed = $state(false);
	let busy = $state(false);
	const dirty = $derived(JSON.stringify(draft) !== JSON.stringify(original));

	async function load() {
		failed = false;
		try {
			available = await pageState.readPhoneMethods();
		}
		catch { failed = true; }
	}
	onMount(() => {
		void load();
	});

	function toggle(purpose: Purpose, method: Method, enabled: boolean) {
		const current = draft[purpose];
		const allowed = methods.filter(m => m === method ? enabled : current.allowed.includes(m));
		draft[purpose] = { allowed, default: current.default && allowed.includes(current.default) ? current.default : allowed[0] ?? null };
	}

	async function save() {
		if (busy || !dirty || !available || pageState.schoolId !== initial.schoolId)
			return;
		busy = true;
		try {
			const result = await pageState.updateTemplates({ phonePolicy: $state.snapshot(draft), expectedUpdatedAt: typeof initial.updatedAt === 'string' ? initial.updatedAt : null });
			if (result)
				open = false;
		}
		finally { busy = false; }
	}
</script>

<FormModal bind:open title={$t('notificationTemplates.phonePolicy')} submitLabel={$t('common.save')} cancelLabel={$t('common.cancel')} {busy} {dirty} submitDisabled={!available || !dirty} onSubmit={save}>
	{#if failed}
		<p role="alert">{$t('dataState.unavailableDescription')}</p>
		<Button variant="outline" onclick={load}>{$t('common.retry')}</Button>
	{:else if !available}
		<p role="status">{$t('dataState.loading')}</p>
	{:else}
		{#each purposes as purpose (purpose)}
			<fieldset disabled={busy} class="space-y-2">
				<legend class="text-sm font-semibold">{$t(purpose === 'business' ? 'notificationTemplates.businessMethods' : 'notificationTemplates.invitationMethods')}</legend>
				{#each methods as method (method)}
					<label class="flex min-h-11 items-center gap-2 text-sm">
						<Checkbox checked={draft[purpose].allowed.includes(method)} disabled={!available[purpose].includes(method) && !draft[purpose].allowed.includes(method)} onCheckedChange={checked => toggle(purpose, method, checked)} />
						{method === 'sms' ? 'SMS' : 'WhatsApp'}
						{#if !available[purpose].includes(method)}<span class="text-muted-foreground">{$t('notificationTemplates.methodUnavailable')}</span>{/if}
					</label>
				{/each}
				{#if draft[purpose].allowed.length > 1}
					<label class="grid gap-1 text-sm">
						{$t('notificationTemplates.defaultMethod')}
						<SelectField bind:value={draft[purpose].default}>
							{#each draft[purpose].allowed as method (method)}
								<option value={method} disabled={!available[purpose].includes(method)}>{method === 'sms' ? 'SMS' : 'WhatsApp'}</option>
							{/each}
						</SelectField>
					</label>
				{/if}
			</fieldset>
		{/each}
	{/if}
</FormModal>
