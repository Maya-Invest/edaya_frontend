import type { FamilyFeedbackAudiencePreview, FamilyFeedbackQuestion } from '$lib/api/family-feedback-types';
import type { FamilyFeedbackPageState } from '../family-feedback-page.svelte';
import type { FamilyFeedbackAction } from './family-feedback-actions';
import { academicContext } from '$lib/academic/context.svelte';
import {
	archiveFamilyFeedbackTemplate,
	createFamilyFeedbackCampaign,
	createFamilyFeedbackTemplate,
	getFamilyFeedbackCampaign,
	previewFamilyFeedbackAudience,
	runFamilyFeedbackCampaignCommand,
	saveFamilyFeedbackThemeDraft,
	updateFamilyFeedbackCampaign,
	updateFamilyFeedbackTemplate,
} from '$lib/api/family-feedback-data';
import { getBrowserSchoolClient } from '$lib/api/school-client';
import { authSession } from '$lib/auth/session.svelte';
import { t } from '$lib/i18n';
import { toast } from '$lib/toast.svelte';
import { get } from 'svelte/store';
import { familyFeedbackActionBlocker } from './family-feedback-actions';
import { runFamilyFeedbackRouteMutation } from './family-feedback-route-mutation';

function client() {
	return getBrowserSchoolClient();
}

function yearId(): string | undefined {
	return academicContext.yearId || academicContext.years[0]?.id || undefined;
}

function currentScopeKey(): string {
	return `${authSession.authUserId}:${authSession.userId}:${authSession.schoolId}:${academicContext.yearId}`;
}

export async function createFamilyFeedbackTemplateOnPage(
	state: FamilyFeedbackPageState,
	input: {
		title: string;
		description?: string;
		questions: FamilyFeedbackQuestion[];
		allowComment: boolean;
		isDefault: boolean;
		successMessage?: string;
	},
): Promise<string | null> {
	const capturedScope = state.optionScope;
	const result = await runFamilyFeedbackRouteMutation({
		request: () => createFamilyFeedbackTemplate(client(), {
			title: input.title,
			description: input.description,
			questions: input.questions,
			allowComment: input.allowComment,
			isDefault: input.isDefault,
		}),
		successMessage: input.successMessage,
		onSuccess: (template) => {
			if (capturedScope !== state.optionScope)
				return;
			state.upsertTemplate(template);
			state.clearOptions();
		},
	});
	return result?.id ?? null;
}

export async function updateFamilyFeedbackTemplateOnPage(
	state: FamilyFeedbackPageState,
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
	const capturedScope = state.optionScope;
	const result = await runFamilyFeedbackRouteMutation({
		request: () => updateFamilyFeedbackTemplate(client(), {
			id: input.id,
			title: input.title,
			description: input.description,
			questions: input.questions,
			allowComment: input.allowComment,
			isDefault: input.isDefault,
		}),
		successMessage: input.successMessage,
		onSuccess: (template) => {
			if (capturedScope !== state.optionScope)
				return;
			state.upsertTemplate(template);
			state.clearOptions();
		},
	});
	return Boolean(result);
}

export async function archiveFamilyFeedbackTemplateOnPage(
	state: FamilyFeedbackPageState,
	id: string,
	successMessage?: string,
): Promise<boolean> {
	const capturedScope = state.optionScope;
	const result = await runFamilyFeedbackRouteMutation({
		request: () => archiveFamilyFeedbackTemplate(client(), id),
		successMessage,
		onSuccess: (template) => {
			if (capturedScope !== state.optionScope)
				return;
			state.upsertTemplate(template);
			state.clearOptions();
		},
	});
	return Boolean(result);
}

export async function createFamilyFeedbackCampaignOnPage(
	state: FamilyFeedbackPageState,
	input: {
		title: string;
		templateId: string;
		classGroupIds: string[];
		academicPeriodId?: string;
		opensAt?: string | null;
		closesAt?: string | null;
		successMessage?: string;
	},
): Promise<string | null> {
	const academicYearId = yearId();
	if (!academicYearId) {
		toast.error(get(t)('dataState.errorDescription'));
		return null;
	}

	const creationScope = state.optionScope;
	const result = await runFamilyFeedbackRouteMutation({
		request: () => createFamilyFeedbackCampaign(client(), {
			title: input.title,
			academicYearId,
			academicPeriodId: input.academicPeriodId || undefined,
			templateId: input.templateId,
			classGroupIds: input.classGroupIds,
			opensAt: input.opensAt,
			closesAt: input.closesAt,
		}),
		successMessage: input.successMessage,
		onSuccess: () => {
			if (creationScope !== state.optionScope)
				return;
			void state.refreshSlice().catch(() => {});
		},
	});
	return result?.id ?? null;
}

export async function updateFamilyFeedbackCampaignOnPage(
	state: FamilyFeedbackPageState,
	input: {
		id: string;
		title?: string;
		templateId?: string;
		classGroupIds?: string[];
		academicPeriodId?: string | null;
		opensAt?: string | null;
		closesAt?: string | null;
		successMessage?: string;
	},
): Promise<boolean> {
	const capturedScope = currentScopeKey();
	const selectedClient = client();
	const result = await runFamilyFeedbackRouteMutation({
		request: () => updateFamilyFeedbackCampaign(selectedClient, {
			id: input.id,
			title: input.title,
			templateId: input.templateId,
			classGroupIds: input.classGroupIds,
			academicPeriodId: input.academicPeriodId,
			opensAt: input.opensAt,
			closesAt: input.closesAt,
		}),
		successMessage: input.successMessage,
		onSuccess: async (campaign) => {
			if (currentScopeKey() !== capturedScope)
				return;
			state.patchCampaign(campaign.id, campaign);
			const refreshed = await getFamilyFeedbackCampaign(selectedClient, campaign.id).catch(() => null);
			if (refreshed && currentScopeKey() === capturedScope && state.selectedId === campaign.id) {
				state.appendCampaign(refreshed);
			}
		},
	});
	return Boolean(result);
}

export async function saveFamilyFeedbackThemeDraftOnPage(
	state: FamilyFeedbackPageState,
	input: { campaignId: string; targetId: string; themeDraft: string; successMessage?: string },
): Promise<boolean> {
	const capturedScope = currentScopeKey();
	const result = await runFamilyFeedbackRouteMutation({
		request: () => saveFamilyFeedbackThemeDraft(client(), {
			campaignId: input.campaignId,
			targetId: input.targetId,
			themeDraft: input.themeDraft,
		}),
		successMessage: input.successMessage,
		onSuccess: (target) => {
			if (currentScopeKey() === capturedScope) {
				state.patchTarget(input.campaignId, target);
			}
		},
	});
	return Boolean(result);
}

async function runIdCommand(
	state: FamilyFeedbackPageState,
	method: string,
	publicName: string,
	id: string,
	successMessage?: string,
): Promise<boolean> {
	const action = publicName.split('-')[0] as FamilyFeedbackAction;
	const capturedScope = currentScopeKey();
	const selectedClient = client();
	const result = await runFamilyFeedbackRouteMutation({
		request: () => {
			const campaign = state.findCampaign(id);
			const blocker = campaign && familyFeedbackActionBlocker(campaign, action);
			if (blocker)
				throw new Error(get(t)(blocker));
			return runFamilyFeedbackCampaignCommand(selectedClient, method, publicName, { id });
		},
		onConflict: async () => {
			if (currentScopeKey() !== capturedScope)
				return;
			const detail = await getFamilyFeedbackCampaign(selectedClient, id);
			if (detail && currentScopeKey() === capturedScope)
				state.appendCampaign(detail);
		},
		successMessage,
		onSuccess: async (campaign) => {
			if (currentScopeKey() !== capturedScope)
				return;
			state.patchCampaign(campaign.id, campaign);
			const refreshed = await getFamilyFeedbackCampaign(selectedClient, campaign.id).catch(() => null);
			if (refreshed && currentScopeKey() === capturedScope && state.selectedId === campaign.id) {
				state.appendCampaign(refreshed);
			}
		},
	});
	return Boolean(result);
}

export function scheduleFamilyFeedbackCampaignOnPage(state: FamilyFeedbackPageState, id: string, successMessage?: string) {
	return runIdCommand(state, 'scheduleFamilyFeedbackCampaign', 'schedule-family-feedback-campaign', id, successMessage);
}

export function openFamilyFeedbackCampaignOnPage(state: FamilyFeedbackPageState, id: string, successMessage?: string) {
	return runIdCommand(state, 'openFamilyFeedbackCampaign', 'open-family-feedback-campaign', id, successMessage);
}

export function closeFamilyFeedbackCampaignOnPage(state: FamilyFeedbackPageState, id: string, successMessage?: string) {
	return runIdCommand(state, 'closeFamilyFeedbackCampaign', 'close-family-feedback-campaign', id, successMessage);
}

export function cancelFamilyFeedbackCampaignOnPage(state: FamilyFeedbackPageState, id: string, successMessage?: string) {
	return runIdCommand(state, 'cancelFamilyFeedbackCampaign', 'cancel-family-feedback-campaign', id, successMessage);
}

export function publishFamilyFeedbackCampaignOnPage(state: FamilyFeedbackPageState, id: string, successMessage?: string) {
	return runIdCommand(state, 'publishFamilyFeedbackCampaign', 'publish-family-feedback-campaign', id, successMessage);
}

export function archiveFamilyFeedbackCampaignOnPage(state: FamilyFeedbackPageState, id: string, successMessage?: string) {
	return runIdCommand(state, 'archiveFamilyFeedbackCampaign', 'archive-family-feedback-campaign', id, successMessage);
}

export async function previewAudienceOnPage(
	input: {
		campaignId?: string;
		academicYearId?: string;
		academicPeriodId?: string;
		templateId?: string;
		classGroupIds?: string[];
	},
	signal?: AbortSignal,
): Promise<FamilyFeedbackAudiencePreview | null> {
	const academicYearId = input.academicYearId || yearId();
	if (!input.campaignId && !academicYearId) {
		return null;
	}
	try {
		return await previewFamilyFeedbackAudience(client(), {
			campaignId: input.campaignId,
			academicYearId: input.campaignId ? input.academicYearId : academicYearId,
			academicPeriodId: input.academicPeriodId || undefined,
			templateId: input.templateId || undefined,
			classGroupIds: input.classGroupIds,
		}, signal);
	}
	catch {
		return null;
	}
}
