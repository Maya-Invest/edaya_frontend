<script lang="ts">
	import type { FamilyFeedbackQuestion, FamilyFeedbackTemplate } from '$lib/api/family-feedback-types';
	import Button from '$lib/components/ui/button/button.svelte';
	import Checkbox from '$lib/components/ui/checkbox/checkbox.svelte';
	import FormModal from '$lib/components/ui/FormModal.svelte';
	import Input from '$lib/components/ui/input/input.svelte';
	import Label from '$lib/components/ui/label/label.svelte';
	import Textarea from '$lib/components/ui/textarea/textarea.svelte';
	import { t } from '$lib/i18n';
	import { ChevronDown, ChevronUp, Plus, Trash2 } from '$lib/icons';
	import { get } from 'svelte/store';
	import { getFamilyFeedbackTemplatesPageState } from '../family-feedback-templates-page.svelte';

	const MIN_QUESTIONS = 1;
	const MAX_QUESTIONS = 20;

	interface EditableQuestion {
		id: string;
		label: string;
		description: string;
	}

	let {
		template,
		open = $bindable(false),
	}: {
		template?: FamilyFeedbackTemplate;
		open?: boolean;
	} = $props();

	const templatesPage = getFamilyFeedbackTemplatesPageState();

	let busy = $state(false);
	let title = $state('');
	let description = $state('');
	let allowComment = $state(true);
	let isDefault = $state(false);
	let questions = $state<EditableQuestion[]>([]);

	const isEdit = $derived(template !== undefined);

	function blankQuestion(): EditableQuestion {
		return {
			id: crypto.randomUUID(),
			label: '',
			description: '',
		};
	}

	$effect(() => {
		if (!open) {
			return;
		}
		if (template) {
			title = template.title;
			description = template.description ?? '';
			allowComment = template.allowComment;
			isDefault = template.isDefault;
			questions = template.questions.length > 0
				? [...template.questions]
					.sort((a, b) => a.order - b.order)
					.map(q => ({
						id: q.id,
						label: q.label,
						description: q.description ?? '',
					}))
				: [blankQuestion()];
		}
		else {
			title = '';
			description = '';
			allowComment = true;
			isDefault = false;
			questions = [blankQuestion()];
		}
	});

	const canSubmit = $derived.by(() => {
		if (title.trim().length === 0)
			return false;
		if (questions.length < MIN_QUESTIONS || questions.length > MAX_QUESTIONS)
			return false;
		return questions.every(q => q.label.trim().length > 0);
	});

	function addQuestion() {
		if (questions.length >= MAX_QUESTIONS)
			return;
		questions = [...questions, blankQuestion()];
	}

	function removeQuestion(index: number) {
		if (questions.length <= MIN_QUESTIONS)
			return;
		questions = questions.filter((_, i) => i !== index);
	}

	function moveQuestion(index: number, delta: -1 | 1) {
		const targetIndex = index + delta;
		if (targetIndex < 0 || targetIndex >= questions.length)
			return;
		const next = [...questions];
		const [item] = next.splice(index, 1);
		if (!item)
			return;
		next.splice(targetIndex, 0, item);
		questions = next;
	}

	async function submit() {
		if (!canSubmit || busy)
			return;
		busy = true;
		const payloadQuestions: FamilyFeedbackQuestion[] = questions.map((q, index) => ({
			id: q.id,
			label: q.label.trim(),
			description: q.description.trim() || undefined,
			order: index + 1,
		}));
		try {
			if (template) {
				const ok = await templatesPage.updateTemplate({
					id: template.id,
					title: title.trim(),
					description: description.trim() || null,
					questions: payloadQuestions,
					allowComment,
					isDefault,
					successMessage: get(t)('familyFeedback.template.updateSuccess'),
				});
				if (ok) {
					open = false;
				}
			}
			else {
				const createdId = await templatesPage.createTemplate({
					title: title.trim(),
					description: description.trim() || undefined,
					questions: payloadQuestions,
					allowComment,
					isDefault,
					successMessage: get(t)('familyFeedback.template.createSuccess'),
				});
				if (createdId) {
					open = false;
				}
			}
		}
		finally {
			busy = false;
		}
	}
</script>

<FormModal
	bind:open
	title={isEdit ? $t('familyFeedback.template.editTitle') : $t('familyFeedback.template.createTitle')}
	description={$t('familyFeedback.template.description')}
	submitLabel={$t('common.save')}
	contentClass="max-w-2xl"
	{busy}
	submitDisabled={!canSubmit}
	onSubmit={submit}
>
	<div class="space-y-4">
		<div class="space-y-1.5">
			<Label for="ff-template-title" class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
				{$t('familyFeedback.template.titleLabel')}
			</Label>
			<Input id="ff-template-title" required maxlength={160} bind:value={title} />
		</div>

		<div class="space-y-1.5">
			<Label for="ff-template-description" class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
				{$t('familyFeedback.template.descriptionLabel')}
			</Label>
			<Textarea id="ff-template-description" rows={2} maxlength={500} bind:value={description} />
		</div>

		<div class="space-y-2.5 rounded-collection border border-border bg-secondary/30 p-3">
			<label class="flex cursor-pointer items-center gap-2.5 text-sm">
				<Checkbox bind:checked={allowComment} />
				<span>{$t('familyFeedback.template.allowCommentLabel')}</span>
			</label>
			<label class="flex cursor-pointer items-center gap-2.5 text-sm">
				<Checkbox bind:checked={isDefault} />
				<span>{$t('familyFeedback.template.isDefaultLabel')}</span>
			</label>
		</div>

		<div class="space-y-3">
			<div class="flex items-center justify-between gap-2">
				<Label class="text-xs font-medium uppercase tracking-wider text-muted-foreground">
					{$t('familyFeedback.questionsLabel')} ({questions.length}/{MAX_QUESTIONS})
				</Label>
				<Button
					type="button"
					variant="outline"
					size="sm"
					disabled={questions.length >= MAX_QUESTIONS}
					onclick={addQuestion}
				>
					<Plus class="mr-1 h-4 w-4" />
					{$t('familyFeedback.template.addQuestion')}
				</Button>
			</div>

			<ol class="space-y-2.5" data-testid="template-questions-list">
				{#each questions as question, index (question.id)}
					<li class="space-y-2 rounded-collection border border-border bg-card p-3" data-question-index={index}>
						<div class="flex items-center justify-between gap-2">
							<span class="text-xs font-medium text-muted-foreground">
								{$t('familyFeedback.template.questionLabel', { n: index + 1 })}
							</span>
							<div class="flex items-center gap-1">
								<Button
									type="button"
									variant="ghost"
									size="icon"
									iconTreatment="quiet"
									aria-label={$t('familyFeedback.template.moveUp')}
									disabled={index === 0}
									onclick={() => moveQuestion(index, -1)}
								>
									<ChevronUp class="h-4 w-4" />
								</Button>
								<Button
									type="button"
									variant="ghost"
									size="icon"
									iconTreatment="quiet"
									aria-label={$t('familyFeedback.template.moveDown')}
									disabled={index === questions.length - 1}
									onclick={() => moveQuestion(index, 1)}
								>
									<ChevronDown class="h-4 w-4" />
								</Button>
								<Button
									type="button"
									variant="ghost"
									size="icon"
									iconTreatment="quiet"
									aria-label={$t('familyFeedback.template.removeQuestion')}
									disabled={questions.length <= MIN_QUESTIONS}
									onclick={() => removeQuestion(index)}
								>
									<Trash2 class="h-4 w-4 text-destructive" />
								</Button>
							</div>
						</div>
						<Input
							required
							maxlength={240}
							placeholder={$t('familyFeedback.template.questionPlaceholder')}
							aria-label={$t('familyFeedback.template.questionLabel', { n: index + 1 })}
							bind:value={question.label}
						/>
						<Input
							maxlength={400}
							placeholder={$t('familyFeedback.template.questionDescriptionPlaceholder')}
							bind:value={question.description}
						/>
					</li>
				{/each}
			</ol>
		</div>
	</div>
</FormModal>
