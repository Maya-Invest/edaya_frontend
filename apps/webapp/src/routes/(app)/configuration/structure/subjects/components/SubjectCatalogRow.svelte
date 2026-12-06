<script lang="ts">
	import type { Subject } from '$lib/types/school';
	import { dotByColor } from '$lib/components/school/shared/drawer-constants';
	import PermissionGate from '$lib/components/ui/PermissionGate.svelte';
	import RowActionMenu from '$lib/components/ui/RowActionMenu.svelte';
	import RowActionMenuItem from '$lib/components/ui/RowActionMenuItem.svelte';
	import { lang, t } from '$lib/i18n';
	import { catalogCategory, catalogSubjectName } from '$lib/i18n/catalog-label';
	import { ChevronRight, GripVertical } from '$lib/icons';
	import { cn } from '$lib/utils';

	const {
		subject,
		active = false,
		draggable = false,
		dragging = false,
		dropTarget = false,
		onSelect,
		onEdit,
		onDragStart,
		onDragOver,
		onDragLeave,
		onDrop,
		onDragEnd,
	}: {
		subject: Subject;
		active?: boolean;
		draggable?: boolean;
		dragging?: boolean;
		dropTarget?: boolean;
		onSelect?: () => void;
		onEdit?: () => void;
		onDragStart?: (event: DragEvent) => void;
		onDragOver?: (event: DragEvent) => void;
		onDragLeave?: (event: DragEvent) => void;
		onDrop?: (event: DragEvent) => void;
		onDragEnd?: (event: DragEvent) => void;
	} = $props();
</script>

<div
	role="listitem"
	{draggable}
	ondragstart={onDragStart}
	ondragover={onDragOver}
	ondragleave={onDragLeave}
	ondrop={onDrop}
	ondragend={onDragEnd}
	class={cn(
		'ui-collection-row flex items-center border-b border-border transition-colors last:border-0',
		dragging && 'opacity-50',
		dropTarget && 'border-t-2 border-t-primary bg-primary/5',
	)}
	data-open-record={active}
>
	{#if draggable}
		<div class="flex shrink-0 cursor-grab items-center pl-3 text-muted-foreground active:cursor-grabbing" title={$t('modules.dragHint')}>
			<GripVertical class="h-4 w-4" aria-hidden="true" />
		</div>
	{/if}
	<button
		data-entity-id={subject.id}
		type="button"
		disabled={!onSelect}
		onclick={() => onSelect?.()}
		aria-current={active ? 'true' : undefined}
		class={cn(
			'control-focus flex min-w-0 flex-1 items-center gap-4 p-4 text-left',
			draggable && 'pl-2',
		)}
	>
		<div class={cn('h-8 w-1.5 shrink-0 rounded-full', dotByColor[subject.color])}></div>
		<div class="min-w-0 flex-1">
			<div class="flex flex-wrap items-center gap-2">
				<span class="font-display text-sm font-semibold">{catalogSubjectName(subject.name, $lang, subject.shortName)}</span>
				<span
					class="rounded-full bg-secondary px-2 py-0.5 text-xs font-medium uppercase tracking-wider text-muted-foreground"
				>
					{catalogCategory(subject.category, $lang)}
				</span>
				<span
					class={cn(
						'rounded-full px-2 py-0.5 text-xs font-medium uppercase tracking-wider',
						subject.isOptional
							? 'bg-highlight-soft text-highlight'
							: 'bg-primary/10 text-primary',
					)}
				>
					{$t(subject.isOptional ? 'onboarding.dataset.optional' : 'onboarding.dataset.required')}
				</span>
			</div>
			<p class="text-xs text-muted-foreground">{$t('eval.coefficient')}: {subject.coefficient ?? $t('modules.notConfigured')}</p>
			<p class="mt-0.5 break-words text-xs text-muted-foreground">{subject.description}</p>
		</div>
		<div class="flex max-w-[40%] shrink-0 items-center gap-2 text-right text-xs text-muted-foreground">
			{#if onSelect}<ChevronRight class="h-4 w-4 text-muted-foreground" />{/if}
		</div>
	</button>

	{#if onEdit}
		<div class="pr-2">
			<RowActionMenu label={`${$t('list.rowActions')} · ${catalogSubjectName(subject.name, $lang, subject.shortName)}`}>
				<PermissionGate permission="ACADEMIC_PROGRAM_MANAGE" gradeLevelId={subject.gradeLevelId} subjectId={subject.id} mode="disable">
					{#snippet children({ disabled, title })}<RowActionMenuItem {disabled} {title} onclick={onEdit}>{$t('common.edit')}</RowActionMenuItem>{/snippet}
				</PermissionGate>
			</RowActionMenu>
		</div>
	{/if}
</div>
