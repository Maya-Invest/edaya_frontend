<script lang="ts">
	import { academicContext } from '$lib/academic/context.svelte';
	import DrawerField from '$lib/components/school/shared/DrawerField.svelte';
	import { locale, t } from '$lib/i18n';
	import { getFamilyFeedbackPageState } from '../../../family-feedback-page.svelte';

	const familyFeedbackPage = getFamilyFeedbackPageState();
	const campaign = $derived(familyFeedbackPage.selected);
	const live = $derived(campaign ? familyFeedbackPage.findCampaign(campaign.id) ?? campaign : undefined);

	const periodName = $derived.by(() => {
		if (!live?.academicPeriodId) {
			return $t('familyFeedback.periodOptional');
		}
		return academicContext.periods.find(period => period.id === live.academicPeriodId)?.label ?? live.academicPeriodId;
	});

	const questions = $derived.by(() => {
		const source = live?.templateSnapshot?.questions ?? live?.template?.questions ?? [];
		return [...source].sort((a, b) => a.order - b.order);
	});

	const templateDescription = $derived(
		live?.templateSnapshot?.description ?? live?.template?.description,
	);

	const associatedClasses = $derived.by(() => {
		if (!live) {
			return [];
		}
		const fromTargets = new Map<string, string>(
			live.targets
				.filter(target => Boolean(target.classGroupId && target.classNameSnapshot))
				.map(target => [target.classGroupId, target.classNameSnapshot] as const),
		);
		const fromContext = new Map(academicContext.classes.map(group => [group.id, group.name]));
		if (live.classGroupIds.length > 0) {
			return live.classGroupIds.map(id => fromTargets.get(id) ?? fromContext.get(id) ?? id);
		}
		return [...fromTargets.values()];
	});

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

	const fieldClass = 'min-h-10 rounded-md border border-input bg-secondary/30 px-3 py-2 text-sm';
</script>

{#if live}
	<div class="space-y-5">
		<p class="text-sm text-muted-foreground">{$t('familyFeedback.confidentiality')}</p>

		<div class="grid gap-4 sm:grid-cols-2">
			<DrawerField label={$t('familyFeedback.titleLabel')}>
				<div class={fieldClass}>{live.title}</div>
			</DrawerField>
			<DrawerField label={$t('familyFeedback.periodLabel')}>
				<div class={fieldClass}>{periodName}</div>
			</DrawerField>
			<DrawerField label={$t('familyFeedback.opensAt')}>
				<div class="{fieldClass} font-sans tabular-nums">{fmtDate(live.opensAt ?? live.openedAt)}</div>
			</DrawerField>
			<DrawerField label={$t('familyFeedback.closesAt')}>
				<div class="{fieldClass} font-sans tabular-nums">{fmtDate(live.closesAt ?? live.closedAt)}</div>
			</DrawerField>
		</div>

		<div class="space-y-2 border-t border-border pt-4">
			<div class="flex flex-wrap items-center justify-between gap-2">
				<h4 class="font-display text-sm font-semibold text-foreground">
					{$t('familyFeedback.templateLabel')}: {live.templateTitle}
				</h4>
				<span class="rounded bg-secondary px-2 py-0.5 text-xs font-medium text-muted-foreground">
					{live.allowComment
						? $t('familyFeedback.commentsEnabled')
						: $t('familyFeedback.commentsDisabled')}
				</span>
			</div>
			{#if templateDescription}
				<p class="text-sm text-muted-foreground">{templateDescription}</p>
			{/if}
			{#if questions.length > 0}
				<ol class="divide-y divide-border overflow-hidden rounded-collection border border-border bg-card">
					{#each questions as question, index (question.id)}
						<li class="px-3.5 py-2.5 text-sm">
							<p class="font-medium text-foreground">
								<span class="mr-1.5 font-sans tabular-nums text-muted-foreground">{index + 1}.</span>
								{question.label}
							</p>
							{#if question.description}
								<p class="mt-0.5 pl-5 text-xs text-muted-foreground">{question.description}</p>
							{/if}
						</li>
					{/each}
				</ol>
			{/if}
		</div>

		<div class="space-y-2 border-t border-border pt-4">
			<h4 class="font-display text-sm font-semibold text-foreground">
				{$t('familyFeedback.classesLabel')} ({associatedClasses.length})
			</h4>
			{#if associatedClasses.length > 0}
				<div class="flex flex-wrap gap-2">
					{#each associatedClasses as className (className)}
						<span class="rounded border border-border bg-secondary/40 px-2.5 py-1 text-xs font-medium text-foreground">
							{className}
						</span>
					{/each}
				</div>
			{:else}
				<p class="text-sm text-muted-foreground">—</p>
			{/if}
		</div>
	</div>
{/if}
