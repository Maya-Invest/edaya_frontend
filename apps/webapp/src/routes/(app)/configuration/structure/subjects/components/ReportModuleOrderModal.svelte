<script lang="ts">
	import type { ReportModule } from '$lib/types/report-cards';
	import Button from '$lib/components/ui/button/button.svelte';
	import FormModal from '$lib/components/ui/FormModal.svelte';
	import { t } from '$lib/i18n';
	import { ChevronDown, ChevronUp, GripVertical } from '$lib/icons';
	import { hasPermission } from '$lib/permissions';
	import { cn } from '$lib/utils';
	import { moveItemInList } from '../lib/module-groups';
	import { getSubjectsPageState } from '../subjects-page.svelte';

	let { open = $bindable(false) }: { open?: boolean } = $props();
	const subjectsPage = getSubjectsPageState();
	let wasOpen = false;
	let ordered = $state<ReportModule[]>([]);
	let draggedId = $state<string | null>(null);
	let overId = $state<string | null>(null);
	let revision = 0;
	let scope = $state({ gradeLevelId: '', academicYearId: '' });
	let requestId = '';
	let busy = $state(false);
	let error = $state('');

	const allowed = $derived(hasPermission('REPORT_CARD_CONFIGURE', { gradeLevelId: scope.gradeLevelId }));

	$effect(() => {
		if (open && !wasOpen && subjectsPage.slice?.configuration) {
			const config = subjectsPage.slice.configuration;
			scope = { gradeLevelId: config.gradeLevelId, academicYearId: config.academicYearId };
			revision = config.settings.revision;
			ordered = [...config.modules].sort((a, b) => a.order - b.order || a.id.localeCompare(b.id));
			requestId = crypto.randomUUID();
			draggedId = null;
			overId = null;
			error = '';
		}
		wasOpen = open;
	});

	function move(index: number, delta: number) {
		ordered = moveItemInList(ordered, index, index + delta);
	}

	function handleDrop(targetId: string) {
		if (!draggedId || draggedId === targetId)
			return;
		const fromIndex = ordered.findIndex(item => item.id === draggedId);
		const toIndex = ordered.findIndex(item => item.id === targetId);
		ordered = moveItemInList(ordered, fromIndex, toIndex);
		draggedId = null;
		overId = null;
	}

	async function save() {
		if (!allowed || busy || ordered.length === 0 || !subjectsPage.slice?.configuration)
			return;
		busy = true;
		error = '';
		try {
			const saved = await subjectsPage.configureModules({
				...scope,
				requestId,
				expectedRevision: revision,
				action: 'reorder',
				moduleOrders: ordered.map((module, index) => ({
					moduleId: module.id,
					order: index + 1,
				})),
			});
			if (saved) {
				open = false;
			}
			else {
				error = $t('modules.saveFailed');
				requestId = crypto.randomUUID();
			}
		}
		finally {
			busy = false;
		}
	}
</script>

<FormModal
	bind:open
	title={$t('modules.reorderTitle')}
	description={$t('modules.reorderDescription')}
	submitLabel={$t('common.save')}
	{busy}
	submitDisabled={!allowed || ordered.length < 2}
	onSubmit={save}
>
	{#if ordered.length === 0}
		<p class="text-sm text-muted-foreground">{$t('modules.reorderEmpty')}</p>
	{:else}
		<ul class="space-y-2">
			{#each ordered as module, index (module.id)}
				<li
					draggable={true}
					ondragstart={(event) => {
						draggedId = module.id;
						event.dataTransfer?.setData('text/plain', module.id);
					}}
					ondragover={(event) => {
						event.preventDefault();
						overId = module.id;
					}}
					ondragleave={() => {
						if (overId === module.id)
							overId = null;
					}}
					ondrop={(event) => {
						event.preventDefault();
						handleDrop(module.id);
					}}
					ondragend={() => {
						draggedId = null;
						overId = null;
					}}
					class={cn(
						'flex items-center justify-between gap-3 rounded-collection border border-border bg-card px-3 py-2.5 transition-colors',
						draggedId === module.id && 'opacity-50',
						overId === module.id && draggedId !== module.id && 'border-primary bg-primary/5',
					)}
				>
					<div class="flex min-w-0 items-center gap-2.5">
						<GripVertical class="h-4 w-4 shrink-0 cursor-grab text-muted-foreground" aria-hidden="true" />
						<span class="flex h-6 w-6 shrink-0 items-center justify-center rounded-full bg-secondary font-sans text-xs font-semibold tabular-nums text-muted-foreground">
							{index + 1}
						</span>
						<span class="truncate text-sm font-medium text-foreground">{module.name}</span>
					</div>
					<div class="flex shrink-0 items-center gap-1">
						<Button
							type="button"
							variant="ghost"
							size="icon"
							class="h-8 w-8"
							disabled={index === 0 || busy}
							aria-label={$t('modules.moveUp')}
							onclick={() => move(index, -1)}
						>
							<ChevronUp class="h-4 w-4" />
						</Button>
						<Button
							type="button"
							variant="ghost"
							size="icon"
							class="h-8 w-8"
							disabled={index === ordered.length - 1 || busy}
							aria-label={$t('modules.moveDown')}
							onclick={() => move(index, 1)}
						>
							<ChevronDown class="h-4 w-4" />
						</Button>
					</div>
				</li>
			{/each}
		</ul>
	{/if}
	{#if error}
		<p role="alert" class="rounded-lg border border-destructive/30 bg-destructive/5 px-3 py-2 text-sm text-destructive">{error}</p>
	{/if}
</FormModal>
