<script lang="ts">
	import type { FamilyFeedbackAudiencePreview } from '$lib/api/family-feedback-types';
	import { t } from '$lib/i18n';
	import { AlertTriangle } from '$lib/icons';
	import { getFamilyFeedbackPageState } from '../../../family-feedback-page.svelte';

	const familyFeedbackPage = getFamilyFeedbackPageState();
	const campaign = $derived(familyFeedbackPage.selected);
	const live = $derived(campaign ? familyFeedbackPage.findCampaign(campaign.id) ?? campaign : undefined);
	let preview = $state<FamilyFeedbackAudiencePreview | null>(null);
	let previewCampaignId = $state<string | undefined>(undefined);

	$effect(() => {
		const current = live;
		if (!current) {
			preview = null;
			previewCampaignId = undefined;
			return;
		}
		const campaignId = current.id;
		const controller = new AbortController();
		previewCampaignId = campaignId;
		void familyFeedbackPage.previewAudience({ campaignId }, controller.signal).then((result) => {
			if (!controller.signal.aborted && previewCampaignId === campaignId) {
				preview = result;
			}
		});
		return () => {
			controller.abort();
		};
	});
</script>

{#if live}
	<div class="space-y-5">
		<div class="space-y-3 rounded-collection border border-border bg-card p-4">
			<p class="font-sans tabular-nums text-xs font-medium uppercase tracking-wider text-muted-foreground">
				{$t('familyFeedback.audience')}
			</p>
			{#if preview}
				<div class="grid grid-cols-2 gap-3 font-sans tabular-nums text-sm sm:grid-cols-4">
					<div class="rounded border border-border bg-secondary/30 px-3 py-2">
						<p class="text-xs text-muted-foreground">{$t('familyFeedback.classesLabel')}</p>
						<p class="mt-0.5 text-base font-semibold text-foreground">{preview.classCount}</p>
					</div>
					<div class="rounded border border-border bg-secondary/30 px-3 py-2">
						<p class="text-xs text-muted-foreground">{$t('familyFeedback.targetsLabel')}</p>
						<p class="mt-0.5 text-base font-semibold text-foreground">{preview.targetCount}</p>
					</div>
					<div class="rounded border border-border bg-secondary/30 px-3 py-2">
						<p class="text-xs text-muted-foreground">{$t('familyFeedback.eligible', { n: preview.eligibleStudentCount })}</p>
						<p class="mt-0.5 text-base font-semibold text-foreground">{preview.eligibleStudentCount}</p>
					</div>
					<div class="rounded border border-border bg-secondary/30 px-3 py-2">
						<p class="text-xs text-muted-foreground">{$t('familyFeedback.progressLabel')}</p>
						<p class="mt-0.5 text-base font-semibold text-foreground">
							{preview.completedSlotCount} / {preview.eligibleSlotCount}
						</p>
					</div>
				</div>
				<div class="flex flex-wrap gap-4 text-xs text-muted-foreground">
					<span>{$t('familyFeedback.eligible', { n: preview.eligibleStudentCount })}</span>
					<span>{$t('familyFeedback.completed', { n: preview.completedSlotCount })}</span>
				</div>
				{#if preview.warnings.length > 0}
					<div class="space-y-1.5 rounded border border-border bg-highlight/15 px-3 py-2.5 text-xs">
						<p class="flex items-center gap-1.5 font-medium text-foreground">
							<AlertTriangle class="h-3.5 w-3.5 shrink-0" />
							{$t('familyFeedback.unassignedWarnings')} ({preview.warnings.length})
						</p>
						<ul class="space-y-0.5 pl-5 text-muted-foreground">
							{#each preview.warnings as warning (`${warning.classGroupId}:${warning.classSubjectId}`)}
								<li>{warning.className} · {warning.subjectName}</li>
							{/each}
						</ul>
					</div>
				{/if}
				{#if preview.blockers.length > 0}
					<p class="text-xs text-destructive" role="status">
						{$t('familyFeedback.blockers')}: {preview.blockers.join(', ')}
					</p>
				{/if}
			{:else}
				<div class="grid grid-cols-2 gap-3 font-sans tabular-nums text-sm sm:grid-cols-3">
					<span>{$t('familyFeedback.classesCount', { n: live.classCount })}</span>
					<span>{$t('familyFeedback.targetsCount', { n: live.targetCount })}</span>
					<span>{live.completedSlotCount} / {live.eligibleSlotCount}</span>
				</div>
			{/if}
		</div>

		<div class="space-y-2">
			<h4 class="font-display text-sm font-semibold text-foreground">
				{$t('familyFeedback.targetsLabel')} ({live.targets.length})
			</h4>
			{#if live.targets.length === 0}
				<p class="rounded-collection border border-border bg-card px-4 py-6 text-center text-sm text-muted-foreground">
					{$t('familyFeedback.noTargets')}
				</p>
			{:else}
				<div class="overflow-hidden rounded-collection border border-border bg-card">
					<div class="grid grid-cols-[1fr_1fr_1.1fr_0.7fr] gap-3 border-b border-border bg-secondary/40 px-4 py-2 text-xs font-medium uppercase tracking-wider text-muted-foreground">
						<span>{$t('familyFeedback.targetClass')}</span>
						<span>{$t('familyFeedback.targetSubject')}</span>
						<span>{$t('familyFeedback.targetTeacher')}</span>
						<span class="text-right">{$t('familyFeedback.progressLabel')}</span>
					</div>
					<ul class="divide-y divide-border">
						{#each live.targets as target (target.id)}
							<li class="grid grid-cols-[1fr_1fr_1.1fr_0.7fr] items-center gap-3 px-4 py-2.5 text-sm">
								<span class="truncate font-medium text-foreground">{target.classNameSnapshot}</span>
								<span class="truncate text-foreground/80">{target.subjectNameSnapshot}</span>
								<span class="truncate text-foreground/80">{target.teacherNameSnapshot}</span>
								<span class="text-right font-sans tabular-nums text-xs text-muted-foreground">
									{target.completedSlotCount} / {target.eligibleSlotCount}
								</span>
							</li>
						{/each}
					</ul>
				</div>
			{/if}
		</div>
	</div>
{/if}
