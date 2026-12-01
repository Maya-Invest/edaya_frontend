import type { FamilyFeedbackQuestion } from '$lib/api/family-feedback-types';
import type { FamilyFeedbackTemplatesPageState } from '../family-feedback-templates-page.svelte';
import {
	archiveFamilyFeedbackTemplate,
	createFamilyFeedbackTemplate,
	updateFamilyFeedbackTemplate,
} from '$lib/api/family-feedback-data';
import { runRouteMutation } from '$lib/api/mutations/route-mutation';
import { getBrowserSchoolClient } from '$lib/api/school-client';
import { familyFeedbackErrorKey } from '$lib/family-feedback/errors';
import { t } from '$lib/i18n';
import { get } from 'svelte/store';

function runTemplateMutation<T>(options: {
	request: () => Promise<T>;
	successMessage?: string;
	onSuccess?: (result: T) => void | Promise<void>;
}): Promise<T | null> {
	return runRouteMutation({
		...options,
		request: async () => {
			try {
				return await options.request();
			}
			catch (error) {
				const key = familyFeedbackErrorKey(error);
				throw key ? new Error(get(t)(key)) : error;
			}
		},
		versionKeys: ['familyFeedback'],
	});
}

export async function createFamilyFeedbackTemplateOnConfigPage(
	state: FamilyFeedbackTemplatesPageState,
	input: {
		title: string;
		description?: string;
		questions: FamilyFeedbackQuestion[];
		allowComment: boolean;
		isDefault: boolean;
		successMessage?: string;
	},
): Promise<string | null> {
	const capturedScope = state.scope;
	const result = await runTemplateMutation({
		request: () => createFamilyFeedbackTemplate(getBrowserSchoolClient(), {
			title: input.title,
			description: input.description,
			questions: input.questions,
			allowComment: input.allowComment,
			isDefault: input.isDefault,
		}),
		successMessage: input.successMessage,
		onSuccess: (template) => {
			if (capturedScope !== state.scope)
				return;
			state.upsertTemplate(template);
		},
	});
	return result?.id ?? null;
}

export async function updateFamilyFeedbackTemplateOnConfigPage(
	state: FamilyFeedbackTemplatesPageState,
	input: {
		id: string;
		title: string;
		description: string | null;
		questions: FamilyFeedbackQuestion[];
		allowComment: boolean;
		isDefault: boolean;
		successMessage?: string;
	},
): Promise<boolean> {
	const capturedScope = state.scope;
	const result = await runTemplateMutation({
		request: () => updateFamilyFeedbackTemplate(getBrowserSchoolClient(), {
			id: input.id,
			title: input.title,
			description: input.description,
			questions: input.questions,
			allowComment: input.allowComment,
			isDefault: input.isDefault,
		}),
		successMessage: input.successMessage,
		onSuccess: (template) => {
			if (capturedScope !== state.scope)
				return;
			state.upsertTemplate(template);
		},
	});
	return Boolean(result);
}

export async function archiveFamilyFeedbackTemplateOnConfigPage(
	state: FamilyFeedbackTemplatesPageState,
	id: string,
	successMessage?: string,
): Promise<boolean> {
	const capturedScope = state.scope;
	const result = await runTemplateMutation({
		request: () => archiveFamilyFeedbackTemplate(getBrowserSchoolClient(), id),
		successMessage,
		onSuccess: (template) => {
			if (capturedScope !== state.scope)
				return;
			state.upsertTemplate(template);
		},
	});
	return Boolean(result);
}
