<script lang="ts">
	import type { FamilyFeedbackCampaignDetail } from '$lib/api/family-feedback-types';
	import { afterNavigate } from '$app/navigation';
	import { page } from '$app/stores';
	import { academicContext } from '$lib/academic/context.svelte';
	import DrawerEntityHeader from '$lib/components/school/shared/DrawerEntityHeader.svelte';
	import Button from '$lib/components/ui/button/button.svelte';
	import ConfirmModal from '$lib/components/ui/ConfirmModal.svelte';
	import FormModal from '$lib/components/ui/FormModal.svelte';
	import Label from '$lib/components/ui/label/label.svelte';
	import PermissionGate from '$lib/components/ui/PermissionGate.svelte';
	import RowActionMenuItem from '$lib/components/ui/RowActionMenuItem.svelte';
	import * as Select from '$lib/components/ui/select';
	import Textarea from '$lib/components/ui/textarea/textarea.svelte';
	import {
		FAMILY_FEEDBACK_CAMPAIGN_MANAGE_PERMISSION,
		FAMILY_FEEDBACK_MODERATE_PERMISSION,
		FAMILY_FEEDBACK_PUBLISH_PERMISSION,
	} from '$lib/family-feedback/permissions';
	import { FAMILY_FEEDBACK_STATUS_TONE } from '$lib/family-feedback/status';
	import { locale, t } from '$lib/i18n';
	import { setDrawerUrlModals } from '$lib/modal/drawer-url-modals.svelte';
	import { bindUrlModal, createUrlSyncedModals } from '$lib/modal/modal-state.svelte';
	import { writeModalSurface } from '$lib/modal/modal-url';
	import { replaceRouteSurface } from '$lib/navigation/route-surface-navigation';
	import { cn } from '$lib/utils';
	import { get } from 'svelte/store';
	import FamilyFeedbackFormModal from '../../components/FamilyFeedbackFormModal.svelte';
	import { getFamilyFeedbackPageState } from '../../family-feedback-page.svelte';
	import { familyFeedbackActionAvailable, familyFeedbackActionBlocker } from '../../lib/family-feedback-actions';

	const {
		campaign,
	}: {
		campaign: FamilyFeedbackCampaignDetail;
	} = $props();

	type FamilyFeedbackDrawerModal
		= | 'edit'
			| 'schedule'
			| 'open'
			| 'close'
			| 'cancel'
			| 'theme'
			| 'publish'
			| 'archive';

	const familyFeedbackPage = getFamilyFeedbackPageState();
	const modals = createUrlSyncedModals<FamilyFeedbackDrawerModal>({
		allowed: ['edit', 'schedule', 'open', 'close', 'cancel', 'theme', 'publish', 'archive'],
		getUrl: () => $page.url,
	});
	setDrawerUrlModals(modals);
	$effect(() => {
		modals.hydrate();
	});
	afterNavigate(() => {
		if (modals.active && modals.target && modals.active !== 'theme') {
			replaceRouteSurface(writeModalSurface($page.url, { modal: modals.active }));
		}
	});
	const editOpen = bindUrlModal(modals, 'edit');
	const scheduleOpen = bindUrlModal(modals, 'schedule');
	const openOpen = bindUrlModal(modals, 'open');
	const closeOpen = bindUrlModal(modals, 'close');
	const cancelOpen = bindUrlModal(modals, 'cancel');
	const themeOpen = bindUrlModal(modals, 'theme');
	const publishOpen = bindUrlModal(modals, 'publish');
	const archiveOpen = bindUrlModal(modals, 'archive');

	const live = $derived(familyFeedbackPage.findCampaign(campaign.id) ?? campaign);
	const title = $derived(familyFeedbackPage.campaignTitle(live));
	const periodName = $derived(
		live.academicPeriodId
			? academicContext.periods.find(period => period.id === live.academicPeriodId)?.label ?? live.academicPeriodId
			: undefined,
	);
	const moderatableTargets = $derived(live.targets.filter(target => target.canModerate));

	const openBlocker = $derived(familyFeedbackActionBlocker(live, 'open'));
	const scheduleBlocker = $derived(familyFeedbackActionBlocker(live, 'schedule'));

	let themeTargetId = $state('');
	let themeDraft = $state('');
	let actionBusy = $state(false);

	$effect(() => {
		if (!themeOpen.open) {
			return;
		}
		const requested = modals.target;
		const matching = requested ? moderatableTargets.find(target => target.id === requested) : undefined;
		const chosen = matching ?? moderatableTargets[0];
		themeTargetId = chosen?.id ?? '';
		themeDraft = chosen?.themeDraft ?? '';
	});

	const selectedThemeTarget = $derived(
		moderatableTargets.find(target => target.id === themeTargetId),
	);

	function handleThemeTargetChange(nextId: string) {
		themeTargetId = nextId;
		const found = moderatableTargets.find(target => target.id === nextId);
		themeDraft = found?.themeDraft ?? '';
	}

	function fmtDate(value: string | undefined) {
		if (!value) {
			return '—';
		}
		return new Date(value).toLocaleDateString($locale, {
			day: '2-digit',
			month: 'short',
			year: 'numeric',
			hour: '2-digit',
			minute: '2-digit',
		});
	}

	async function runAction(work: () => Promise<boolean>, close: { open: boolean }) {
		if (actionBusy)
			return;
		const campaignId = live.id;
		const activeModal = modals.active;
		actionBusy = true;
		try {
			const ok = await work();
			if (ok && live.id === campaignId && modals.active === activeModal) {
				close.open = false;
			}
		}
		finally {
			actionBusy = false;
		}
	}

	const summaryText = $derived.by(() => {
		return [
			live.templateTitle,
			periodName ? `${$t('familyFeedback.periodLabel')}: ${periodName}` : undefined,
			`${$t('familyFeedback.opensAt')}: ${fmtDate(live.opensAt)}`,
			`${$t('familyFeedback.closesAt')}: ${fmtDate(live.closesAt)}`,
		].filter(Boolean).join(' · ');
	});
</script>

<DrawerEntityHeader name={title} summary={summaryText}>
	{#snippet chips()}
		<span
			class={cn(
				'rounded px-2.5 py-0.5 text-xs font-medium uppercase tracking-wider',
				FAMILY_FEEDBACK_STATUS_TONE[live.status],
			)}
		>
			{$t(`familyFeedback.status.${live.status}`)}
		</span>
		<span class="rounded bg-secondary px-2.5 py-0.5 text-xs font-medium text-muted-foreground">
			{live.allowComment ? $t('familyFeedback.commentsEnabled') : $t('familyFeedback.commentsDisabled')}
		</span>
	{/snippet}
	{#snippet actions()}
		{#if live.status === 'draft' || live.status === 'scheduled'}
			<PermissionGate
				permission={FAMILY_FEEDBACK_CAMPAIGN_MANAGE_PERMISSION}
				mode="disable"
				tooltip={$t('familyFeedback.permissionManage')}
			>
				{#snippet children({ disabled, title: tooltipTitle })}
					{#if live.status === 'draft'}
						<Button
							variant="outline"
							size="sm"
							disabled={disabled || actionBusy || Boolean(scheduleBlocker)}
							title={tooltipTitle || (scheduleBlocker ? $t(scheduleBlocker) : undefined)}
							onclick={() => (scheduleOpen.open = true)}
						>
							{$t('familyFeedback.schedule')}
						</Button>
					{/if}
					<Button
						size="sm"
						disabled={disabled || actionBusy || Boolean(openBlocker)}
						title={tooltipTitle || (openBlocker ? $t(openBlocker) : undefined)}
						onclick={() => (openOpen.open = true)}
					>
						{$t('familyFeedback.open')}
					</Button>
				{/snippet}
			</PermissionGate>
		{/if}
		{#if live.status === 'closed'}
			<PermissionGate
				permission={FAMILY_FEEDBACK_PUBLISH_PERMISSION}
				mode="disable"
				tooltip={$t('familyFeedback.permissionPublish')}
			>
				{#snippet children({ disabled, title: tooltipTitle })}
					<Button
						size="sm"
						{disabled}
						title={tooltipTitle}
						onclick={() => (publishOpen.open = true)}
					>
						{$t('familyFeedback.publish')}
					</Button>
				{/snippet}
			</PermissionGate>
		{/if}
	{/snippet}
	{#snippet overflow()}
		<PermissionGate
			permission={FAMILY_FEEDBACK_CAMPAIGN_MANAGE_PERMISSION}
			mode="disable"
			tooltip={$t('familyFeedback.permissionManage')}
		>
			{#snippet children({ disabled, title: tooltipTitle })}
				{#if familyFeedbackActionAvailable(live, 'edit')}
					<RowActionMenuItem {disabled} title={tooltipTitle} onclick={() => modals.open('edit')}>
						{$t('common.edit')}
					</RowActionMenuItem>
				{/if}
				{#if familyFeedbackActionAvailable(live, 'close')}
					<RowActionMenuItem {disabled} title={tooltipTitle} onclick={() => (closeOpen.open = true)}>
						{$t('familyFeedback.close')}
					</RowActionMenuItem>
				{/if}
				{#if familyFeedbackActionAvailable(live, 'cancel')}
					<RowActionMenuItem destructive {disabled} title={tooltipTitle} onclick={() => (cancelOpen.open = true)}>
						{$t('familyFeedback.cancel')}
					</RowActionMenuItem>
				{/if}
				{#if familyFeedbackActionAvailable(live, 'archive')}
					<RowActionMenuItem {disabled} title={tooltipTitle} onclick={() => (archiveOpen.open = true)}>
						{$t('familyFeedback.archive')}
					</RowActionMenuItem>
				{/if}
			{/snippet}
		</PermissionGate>
		{#if familyFeedbackActionAvailable(live, 'theme') && live.allowComment && !live.answersPurgedAt && moderatableTargets.length > 0}
			<PermissionGate
				permission={FAMILY_FEEDBACK_MODERATE_PERMISSION}
				mode="disable"
				tooltip={$t('familyFeedback.permissionModerate')}
			>
				{#snippet children({ disabled, title: tooltipTitle })}
					<RowActionMenuItem {disabled} title={tooltipTitle} onclick={() => (themeOpen.open = true)}>
						{$t('familyFeedback.theme')}
					</RowActionMenuItem>
				{/snippet}
			</PermissionGate>
		{/if}
	{/snippet}
</DrawerEntityHeader>

{#if (live.status === 'draft' || live.status === 'scheduled') && (openBlocker || scheduleBlocker)}
	<p role="status" class="mt-3 text-sm text-muted-foreground">{$t(openBlocker ?? scheduleBlocker!)}</p>
{/if}

<FamilyFeedbackFormModal campaign={live} bind:open={editOpen.open} />

<FormModal
	bind:open={themeOpen.open}
	title={$t('familyFeedback.themeTitle')}
	description={selectedThemeTarget
		? `${selectedThemeTarget.classNameSnapshot} · ${selectedThemeTarget.subjectNameSnapshot} · ${selectedThemeTarget.teacherNameSnapshot}`
		: $t('familyFeedback.themeDescription')}
	submitLabel={$t('common.save')}
	busy={actionBusy}
	submitDisabled={!themeTargetId || themeDraft.trim().length === 0}
	onSubmit={() => runAction(
		() => familyFeedbackPage.saveThemeDraft({
			campaignId: live.id,
			targetId: themeTargetId,
			themeDraft,
			successMessage: get(t)('familyFeedback.themeSuccess'),
		}),
		themeOpen,
	)}
>
	<p class="text-sm text-muted-foreground">{$t('familyFeedback.themeDescription')}</p>
	{#if moderatableTargets.length > 1}
		<div class="space-y-1.5">
			<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
				{$t('familyFeedback.selectTarget')}
			</Label>
			<Select.Root type="single" value={themeTargetId} onValueChange={v => v && handleThemeTargetChange(v)}>
				<Select.Trigger aria-label={$t('familyFeedback.selectTarget')}>
					<Select.Value placeholder={$t('familyFeedback.selectTarget')}>
						{selectedThemeTarget
							? `${selectedThemeTarget.classNameSnapshot} · ${selectedThemeTarget.subjectNameSnapshot} · ${selectedThemeTarget.teacherNameSnapshot}`
							: $t('familyFeedback.selectTarget')}
					</Select.Value>
				</Select.Trigger>
				<Select.Content class="z-[100]">
					{#each moderatableTargets as target (target.id)}
						<Select.Item
							value={target.id}
							label={`${target.classNameSnapshot} · ${target.subjectNameSnapshot} · ${target.teacherNameSnapshot}`}
						>
							{target.classNameSnapshot} · {target.subjectNameSnapshot} · {target.teacherNameSnapshot}
						</Select.Item>
					{/each}
				</Select.Content>
			</Select.Root>
		</div>
	{:else if moderatableTargets.length === 0}
		<p class="text-sm text-muted-foreground">{$t('familyFeedback.noModeratableTargets')}</p>
	{/if}
	<Textarea bind:value={themeDraft} rows={8} />
</FormModal>

<ConfirmModal
	bind:open={scheduleOpen.open}
	title={$t('familyFeedback.scheduleTitle')}
	description={scheduleBlocker ? $t(scheduleBlocker) : $t('familyFeedback.scheduleDescription')}
	confirmDisabled={Boolean(scheduleBlocker)}
	confirmLabel={$t('familyFeedback.schedule')}
	cancelLabel={$t('common.cancel')}
	variant="default"
	busy={actionBusy}
	onConfirm={() => runAction(
		() => familyFeedbackPage.scheduleCampaign(live.id, get(t)('familyFeedback.scheduleSuccess')),
		scheduleOpen,
	)}
/>
<ConfirmModal
	bind:open={openOpen.open}
	title={$t('familyFeedback.openTitle')}
	description={openBlocker ? $t(openBlocker) : $t('familyFeedback.openDescription')}
	confirmDisabled={Boolean(openBlocker)}
	confirmLabel={$t('familyFeedback.open')}
	cancelLabel={$t('common.cancel')}
	variant="default"
	busy={actionBusy}
	onConfirm={() => runAction(
		() => familyFeedbackPage.openCampaign(live.id, get(t)('familyFeedback.openSuccess')),
		openOpen,
	)}
/>
<ConfirmModal
	bind:open={closeOpen.open}
	title={$t('familyFeedback.closeTitle')}
	description={$t('familyFeedback.closeDescription')}
	confirmLabel={$t('familyFeedback.close')}
	cancelLabel={$t('common.cancel')}
	variant="default"
	busy={actionBusy}
	onConfirm={() => runAction(
		() => familyFeedbackPage.closeCampaign(live.id, get(t)('familyFeedback.closeSuccess')),
		closeOpen,
	)}
/>
<ConfirmModal
	bind:open={cancelOpen.open}
	title={$t('familyFeedback.cancelTitle')}
	description={$t('familyFeedback.cancelDescription')}
	confirmLabel={$t('familyFeedback.cancel')}
	cancelLabel={$t('common.cancel')}
	busy={actionBusy}
	onConfirm={() => runAction(
		() => familyFeedbackPage.cancelCampaign(live.id, get(t)('familyFeedback.cancelSuccess')),
		cancelOpen,
	)}
/>
<ConfirmModal
	bind:open={publishOpen.open}
	title={$t('familyFeedback.publishTitle')}
	description={$t('familyFeedback.publishDescription')}
	confirmLabel={$t('familyFeedback.publish')}
	cancelLabel={$t('common.cancel')}
	variant="default"
	busy={actionBusy}
	onConfirm={() => runAction(
		() => familyFeedbackPage.publishCampaign(live.id, get(t)('familyFeedback.publishSuccess')),
		publishOpen,
	)}
/>
<ConfirmModal
	bind:open={archiveOpen.open}
	title={$t('familyFeedback.archiveTitle')}
	description={$t('familyFeedback.archiveDescription')}
	confirmLabel={$t('familyFeedback.archive')}
	cancelLabel={$t('common.cancel')}
	variant="default"
	busy={actionBusy}
	onConfirm={() => runAction(
		() => familyFeedbackPage.archiveCampaign(live.id, get(t)('familyFeedback.archiveSuccess')),
		archiveOpen,
	)}
/>
