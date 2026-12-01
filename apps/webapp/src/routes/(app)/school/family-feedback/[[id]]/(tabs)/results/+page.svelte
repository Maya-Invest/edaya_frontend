<script lang="ts">
	import DataState from '$lib/components/ui/DataState.svelte';
	import Label from '$lib/components/ui/label/label.svelte';
	import * as Select from '$lib/components/ui/select';
	import { t } from '$lib/i18n';
	import { getFamilyFeedbackPageState } from '../../../family-feedback-page.svelte';

	const ALL_TARGETS_VALUE = '__all__';

	const familyFeedbackPage = getFamilyFeedbackPageState();
	const campaign = $derived(familyFeedbackPage.selected);
	const live = $derived(campaign ? familyFeedbackPage.findCampaign(campaign.id) ?? campaign : undefined);

	let selectedTargetId = $state<string>(ALL_TARGETS_VALUE);
	let attempt = $state(0);

	$effect(() => {
		void attempt;
		const campaignId = live?.id;
		selectedTargetId = ALL_TARGETS_VALUE;
		if (!campaignId) {
			return;
		}
		const controller = new AbortController();
		void familyFeedbackPage.loadAggregates(campaignId, controller.signal);
		return () => controller.abort();
	});

	const aggregate = $derived(
		live && familyFeedbackPage.aggregate && familyFeedbackPage.reviewCampaignId === live.id
			? familyFeedbackPage.aggregate
			: undefined,
	);

	const visibleTargets = $derived.by(() => {
		if (!aggregate)
			return [];
		if (selectedTargetId === ALL_TARGETS_VALUE)
			return aggregate.targets;
		return aggregate.targets.filter(target => target.targetId === selectedTargetId);
	});

	const selectedTargetLabel = $derived.by(() => {
		if (selectedTargetId === ALL_TARGETS_VALUE) {
			return $t('familyFeedback.allTargets');
		}
		const found = aggregate?.targets.find(target => target.targetId === selectedTargetId);
		return found ? `${found.className} · ${found.subjectName} · ${found.teacherName}` : $t('familyFeedback.allTargets');
	});

	const scores = [1, 2, 3, 4, 5] as const;
</script>

{#if live}
	{#if live.status !== 'closed' && live.status !== 'published' && live.status !== 'archived'}
		<p class="rounded-collection border border-border bg-card px-4 py-6 text-center text-sm text-muted-foreground">
			{$t('familyFeedback.resultsUnavailable')}
		</p>
	{:else}
		<DataState status={familyFeedbackPage.aggregateStatus} compact onRetry={() => attempt++}>
			{#if aggregate}
				<div class="space-y-4">
					{#if aggregate.targets.length > 1}
						<div class="space-y-1.5">
							<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
								{$t('familyFeedback.selectTarget')}
							</Label>
							<Select.Root
								type="single"
								value={selectedTargetId}
								onValueChange={v => (selectedTargetId = v || ALL_TARGETS_VALUE)}
							>
								<Select.Trigger aria-label={$t('familyFeedback.selectTarget')}>
									<Select.Value placeholder={$t('familyFeedback.allTargets')}>
										{selectedTargetLabel}
									</Select.Value>
								</Select.Trigger>
								<Select.Content class="z-[100]">
									<Select.Item value={ALL_TARGETS_VALUE} label={$t('familyFeedback.allTargets')}>
										{$t('familyFeedback.allTargets')} ({aggregate.targets.length})
									</Select.Item>
									{#each aggregate.targets as target (target.targetId)}
										<Select.Item
											value={target.targetId}
											label={`${target.className} · ${target.subjectName} · ${target.teacherName}`}
										>
											{target.className} · {target.subjectName} · {target.teacherName}
										</Select.Item>
									{/each}
								</Select.Content>
							</Select.Root>
						</div>
					{/if}

					{#if visibleTargets.length === 0}
						<p class="rounded-collection border border-border bg-card px-4 py-6 text-center text-sm text-muted-foreground">
							{$t('familyFeedback.noTargets')}
						</p>
					{:else}
						<div class="space-y-4">
							{#each visibleTargets as target (target.targetId)}
								<section
									class="space-y-3 rounded-collection border border-border bg-card p-4"
									data-result-target-id={target.targetId}
								>
									<div class="flex flex-wrap items-start justify-between gap-2 border-b border-border pb-3">
										<div class="min-w-0">
											<h4 class="font-display text-sm font-semibold text-foreground">
												{target.className} · {target.subjectName}
											</h4>
											<p class="text-xs text-muted-foreground">{target.teacherName}</p>
										</div>
										<div class="flex flex-wrap items-center gap-2 font-sans tabular-nums text-xs">
											<span class="rounded bg-secondary px-2 py-0.5 text-foreground">
												{target.completedSlotCount} / {target.eligibleSlotCount}
											</span>
											<span class="rounded bg-secondary px-2 py-0.5 text-muted-foreground">
												{$t('familyFeedback.responseRate')}: {Math.round(target.responseRate * 100)}%
											</span>
											{#if target.overallSuppressed}
												<span class="rounded bg-highlight/15 px-2 py-0.5 font-medium text-foreground">
													{$t('familyFeedback.suppressed')}
												</span>
											{/if}
										</div>
									</div>

									{#if target.overallSuppressed}
										<p class="text-sm text-muted-foreground">{$t('familyFeedback.overallSuppressed')}</p>
									{/if}

									<ul class="space-y-2.5">
										{#each target.questions as question (question.questionId)}
											<li class="space-y-1.5 rounded-collection bg-secondary/40 px-3 py-2.5 text-sm">
												<div class="flex flex-wrap items-center justify-between gap-2">
													<p class="font-medium text-foreground">{question.questionLabel}</p>
													{#if question.suppressed}
														<span class="rounded bg-highlight/15 px-2 py-0.5 text-xs font-medium text-foreground">
															{$t('familyFeedback.suppressed')}
														</span>
													{:else}
														<span class="font-sans tabular-nums text-xs text-muted-foreground">
															{$t('familyFeedback.nScored', { n: question.nScored })}
														</span>
													{/if}
												</div>
												{#if !question.suppressed}
													<div class="grid grid-cols-5 gap-1.5 font-sans tabular-nums text-xs">
														{#each scores as score (score)}
															{@const count = question.distribution[score] ?? 0}
															<div class="rounded border border-border bg-card px-2 py-1 text-center">
																<span class="block text-muted-foreground">{score}</span>
																<span class="font-semibold text-foreground">{count}</span>
															</div>
														{/each}
													</div>
												{/if}
												<p class="font-sans tabular-nums text-xs text-muted-foreground">
													{$t('familyFeedback.cannotAssess')}: {question.nCannotAssess}
												</p>
											</li>
										{/each}
									</ul>

									{#if aggregate.allowComment && target.themes}
										<div class="space-y-1 border-t border-border pt-3">
											<p class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
												{$t('familyFeedback.themesLabel')}
											</p>
											<p class="whitespace-pre-wrap text-sm text-foreground">{target.themes}</p>
										</div>
									{/if}
								</section>
							{/each}
						</div>
					{/if}
				</div>
			{:else}
				<p class="text-sm text-muted-foreground">{$t('familyFeedback.aggregates')}</p>
			{/if}
		</DataState>
	{/if}
{/if}
