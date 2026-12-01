<script lang="ts">
	import Button from '$lib/components/ui/button/button.svelte';
	import DataState from '$lib/components/ui/DataState.svelte';
	import { FAMILY_FEEDBACK_MODERATE_PERMISSION } from '$lib/family-feedback/permissions';
	import { locale, t } from '$lib/i18n';
	import { Lock } from '$lib/icons';
	import { getDrawerUrlModals } from '$lib/modal/drawer-url-modals.svelte';
	import { hasPermission } from '$lib/permissions';
	import { cn } from '$lib/utils';
	import { getFamilyFeedbackPageState } from '../../../family-feedback-page.svelte';
	import { familyFeedbackActionAvailable } from '../../../lib/family-feedback-actions';

	const familyFeedbackPage = getFamilyFeedbackPageState();
	const drawerModals = getDrawerUrlModals<'edit' | 'schedule' | 'open' | 'close' | 'cancel' | 'theme' | 'publish' | 'archive'>();
	const campaign = $derived(familyFeedbackPage.selected);
	const live = $derived(campaign ? familyFeedbackPage.findCampaign(campaign.id) ?? campaign : undefined);
	const canModerate = $derived(hasPermission(FAMILY_FEEDBACK_MODERATE_PERMISSION));

	const targets = $derived(live?.targets ?? []);
	const moderatableTargets = $derived(targets.filter(target => target.canModerate));

	let selectedTargetId = $state<string | undefined>(undefined);
	let attempt = $state(0);

	$effect(() => {
		if (!live) {
			selectedTargetId = undefined;
			return;
		}
		if (selectedTargetId && moderatableTargets.some(target => target.id === selectedTargetId)) {
			return;
		}
		selectedTargetId = moderatableTargets[0]?.id;
	});

	const selectedTarget = $derived(
		moderatableTargets.find(target => target.id === selectedTargetId),
	);

	const canEditTheme = $derived.by(() => {
		if (!live || !live.allowComment || !canModerate || !selectedTarget?.canModerate) {
			return false;
		}
		return familyFeedbackActionAvailable(live, 'theme') && !live.answersPurgedAt;
	});

	$effect(() => {
		void attempt;
		const campaignId = live?.id;
		const targetId = selectedTarget?.id;
		if (!campaignId || !targetId || !canModerate || !live?.allowComment) {
			return;
		}
		const controller = new AbortController();
		void familyFeedbackPage.loadComments(campaignId, targetId, controller.signal);
		return () => controller.abort();
	});

	function fmtDate(value: string) {
		const parsed = new Date(value);
		if (Number.isNaN(parsed.getTime())) {
			return value;
		}
		return parsed.toLocaleDateString($locale, {
			day: '2-digit',
			month: 'short',
			year: 'numeric',
			hour: '2-digit',
			minute: '2-digit',
		});
	}
</script>

{#if live}
	{#if !live.allowComment}
		<p class="rounded-collection border border-border bg-card px-4 py-6 text-center text-sm text-muted-foreground">
			{$t('familyFeedback.commentsDisabledNotice')}
		</p>
	{:else if !canModerate}
		<p class="rounded-collection border border-border bg-card px-4 py-6 text-center text-sm text-muted-foreground">
			{$t('familyFeedback.permissionModerate')}
		</p>
	{:else if targets.length === 0}
		<p class="rounded-collection border border-border bg-card px-4 py-6 text-center text-sm text-muted-foreground">
			{$t('familyFeedback.noTargets')}
		</p>
	{:else}
		<div class="space-y-5">
			<div class="space-y-2">
				<p class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
					{$t('familyFeedback.selectTarget')}
				</p>
				<ul class="divide-y divide-border overflow-hidden rounded-collection border border-border bg-card" data-testid="moderation-targets-list">
					{#each targets as target (target.id)}
						{@const isSelected = target.id === selectedTarget?.id}
						<li>
							{#if target.canModerate}
								<button
									type="button"
									data-moderation-target-id={target.id}
									onclick={() => (selectedTargetId = target.id)}
									class={cn(
										'flex w-full items-center justify-between gap-3 px-4 py-3 text-left text-sm transition-colors hover:bg-secondary/50',
										isSelected && 'bg-primary/10',
									)}
								>
									<div class="min-w-0">
										<p class="truncate font-medium text-foreground">
											{target.classNameSnapshot} · {target.subjectNameSnapshot}
										</p>
										<p class="truncate text-xs text-muted-foreground">{target.teacherNameSnapshot}</p>
									</div>
									<div class="flex shrink-0 items-center gap-2 font-sans tabular-nums text-xs text-muted-foreground">
										<span>{target.commentCount}</span>
										{#if target.themeDraft}
											<span class="rounded bg-accent/20 px-2 py-0.5 font-medium text-foreground">
												{$t('familyFeedback.themesLabel')}
											</span>
										{/if}
									</div>
								</button>
							{:else}
								<div
									class="flex items-center justify-between gap-3 bg-secondary/20 px-4 py-3 text-sm text-muted-foreground"
									data-moderation-target-restricted={target.id}
								>
									<div class="min-w-0">
										<p class="truncate font-medium">
											{target.classNameSnapshot} · {target.subjectNameSnapshot}
										</p>
										<p class="truncate text-xs">{target.teacherNameSnapshot}</p>
									</div>
									<span class="inline-flex shrink-0 items-center gap-1 rounded bg-muted px-2 py-0.5 text-xs font-medium">
										<Lock class="h-3 w-3" />
										{$t('familyFeedback.targetRestricted')}
									</span>
								</div>
							{/if}
						</li>
					{/each}
				</ul>
			</div>

			{#if !selectedTarget}
				<p class="rounded-collection border border-border bg-card px-4 py-6 text-center text-sm text-muted-foreground">
					{$t('familyFeedback.noModeratableTargets')}
				</p>
			{:else}
				<div class="space-y-3 rounded-collection border border-border bg-card p-4">
					<div class="flex flex-wrap items-center justify-between gap-2">
						<div>
							<p class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
								{$t('familyFeedback.themesLabel')}
							</p>
							<p class="text-xs text-muted-foreground">
								{selectedTarget.classNameSnapshot} · {selectedTarget.subjectNameSnapshot} · {selectedTarget.teacherNameSnapshot}
							</p>
						</div>
						{#if canEditTheme}
							<Button
								size="sm"
								variant="outline"
								onclick={() => drawerModals?.open('theme', { target: selectedTarget.id })}
							>
								{$t('familyFeedback.theme')}
							</Button>
						{/if}
					</div>
					{#if selectedTarget.themeDraft}
						<p class="whitespace-pre-wrap rounded bg-secondary/40 px-3 py-2 text-sm text-foreground">
							{selectedTarget.themeDraft}
						</p>
					{:else}
						<p class="text-sm text-muted-foreground">{$t('familyFeedback.noThemeDraft')}</p>
					{/if}
				</div>

				<div class="overflow-hidden rounded-collection border border-border bg-card">
					<div class="border-b border-border px-4 py-2.5 text-xs font-medium uppercase tracking-wider text-muted-foreground">
						{$t('familyFeedback.comments')}
					</div>
					<DataState status={familyFeedbackPage.commentsStatus} compact onRetry={() => attempt++}>
						{#if familyFeedbackPage.comments.length === 0}
							<p class="px-4 py-6 text-center text-sm text-muted-foreground">{$t('familyFeedback.noComments')}</p>
						{:else}
							<ul class="divide-y divide-border">
								{#each familyFeedbackPage.comments as comment (comment.id)}
									<li class="space-y-1 px-4 py-3 text-sm">
										<p class="whitespace-pre-wrap text-foreground">{comment.comment}</p>
										{#if comment.createdAt}
											<p class="font-sans tabular-nums text-xs text-muted-foreground">
												{fmtDate(comment.createdAt)}
											</p>
										{/if}
									</li>
								{/each}
							</ul>
						{/if}
					</DataState>
				</div>
			{/if}
		</div>
	{/if}
{/if}
