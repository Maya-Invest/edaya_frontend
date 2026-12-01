<script lang="ts">
	import type { Teacher } from '$lib/types/school';
	import DrawerEmptyState from '$lib/components/school/shared/DrawerEmptyState.svelte';
	import { detailHref } from '$lib/detail-hrefs';
	import { FAMILY_FEEDBACK_STATUS_TONE } from '$lib/family-feedback/status';
	import { lang, t } from '$lib/i18n';
	import { HeartHandshake } from '$lib/icons';
	import { cn } from '$lib/utils';
	import { getTeacherFamilyFeedbackTabState } from '../teacher-family-feedback-tab.svelte';

	const { teacher }: { teacher: Teacher } = $props();
	const feedbackTab = getTeacherFamilyFeedbackTabState();
	const targets = $derived(feedbackTab.targetsFor(teacher.id));

	function formatDate(value: string | undefined): string {
		if (!value) {
			return '—';
		}
		return new Date(value).toLocaleDateString($lang, { day: 'numeric', month: 'short' });
	}
</script>

<div class="space-y-3">
	{#if targets.length === 0}
		<DrawerEmptyState label={$t('teacher.familyFeedbackEmpty')}>
			{#snippet icon()}
				<HeartHandshake class="h-5 w-5 text-muted-foreground" />
			{/snippet}
		</DrawerEmptyState>
	{:else}
		<ul class="divide-y divide-border/60 overflow-hidden rounded-collection border border-border bg-card">
			{#each targets as target (target.targetId)}
				<li>
					<a
						href={detailHref.schoolFamilyFeedback(target.campaignId)}
						class="flex items-start justify-between gap-3 px-4 py-3 hover:bg-secondary/40"
					>
						<div class="min-w-0">
							<p class="truncate text-sm font-medium text-foreground">
								{target.campaignTitle}
							</p>
							<p class="mt-0.5 truncate text-xs text-muted-foreground">
								{target.className} · {target.subjectName}
							</p>
							<p class="mt-1 font-sans tabular-nums text-xs text-muted-foreground">
								{formatDate(target.opensAt)} – {formatDate(target.closesAt)}
								· {target.completedSlotCount} / {target.eligibleSlotCount}
							</p>
						</div>
						<span
							class={cn(
								'shrink-0 rounded px-2 py-0.5 text-xs font-medium uppercase tracking-wider',
								FAMILY_FEEDBACK_STATUS_TONE[target.campaignStatus],
							)}
						>
							{$t(`familyFeedback.status.${target.campaignStatus}`)}
						</span>
					</a>
				</li>
			{/each}
		</ul>
	{/if}
</div>
