import type {
	FamilyFeedbackAggregate,
	FamilyFeedbackCampaign,
	FamilyFeedbackCampaignDetail,
	FamilyFeedbackComment,
	FamilyFeedbackTarget,
	FamilyFeedbackTemplate,
	StaffFeedbackOptions,
} from '$lib/api/family-feedback-types';
import type { EntityVersionKey } from '$lib/entity-versions.svelte';
import type { FamilyFeedbackListFilters } from '$lib/list/list-url-filters';
import { academicContext } from '$lib/academic/context.svelte';
import {
	getFamilyFeedbackAggregateReview,
	getFamilyFeedbackCampaign,
	listFamilyFeedbackComments,
	listFamilyFeedbackTemplates,
	loadFeedbackOptions,
} from '$lib/api/family-feedback-data';
import { authSession } from '$lib/auth/session.svelte';
import { FAMILY_FEEDBACK_MODERATE_PERMISSION } from '$lib/family-feedback/permissions';
import { ListFiltersState } from '$lib/list/list-filters-state.svelte';
import { readFamilyFeedbackListFilters, writeFamilyFeedbackListFilters } from '$lib/list/list-url-filters';
import { appGoto } from '$lib/navigation/app-navigation';
import { RouteVersionSnapshot } from '$lib/navigation/route-version-snapshot';
import { hasPermission } from '$lib/permissions';
import { queryClient } from '$lib/queries/client';
import { ApiError } from '@maya-invest/edaya-api-client';
import { getContext, setContext } from 'svelte';
import {
	archiveFamilyFeedbackCampaignOnPage,
	archiveFamilyFeedbackTemplateOnPage,
	cancelFamilyFeedbackCampaignOnPage,
	closeFamilyFeedbackCampaignOnPage,
	createFamilyFeedbackCampaignOnPage,
	createFamilyFeedbackTemplateOnPage,
	openFamilyFeedbackCampaignOnPage,
	previewAudienceOnPage,
	publishFamilyFeedbackCampaignOnPage,
	saveFamilyFeedbackThemeDraftOnPage,
	scheduleFamilyFeedbackCampaignOnPage,
	updateFamilyFeedbackCampaignOnPage,
	updateFamilyFeedbackTemplateOnPage,
} from './lib/family-feedback-detail-mutations';
import { FamilyFeedbackHistory } from './lib/family-feedback-history.svelte';
import {
	ensureFamilyFeedbackDrawerSelection,
	querySchoolFamilyFeedbackPage,
} from './lib/family-feedback-queries';
import { familyFeedbackDetailIdFromUrl } from './lib/family-feedback-selectors';

const FAMILY_FEEDBACK_VERSION_FAMILIES = ['familyFeedback', 'teachers', 'staff', 'subjects'] as const satisfies readonly EntityVersionKey[];

const FAMILY_FEEDBACK_PAGE_STATE_KEY = Symbol('family-feedback-page-state');

export class FamilyFeedbackPageState {
	previewAudience = (...args: Parameters<typeof previewAudienceOnPage>) => previewAudienceOnPage(...args);
	private detail = $state<FamilyFeedbackCampaignDetail>();
	private loadedScope = $state<string>();

	readonly history = new FamilyFeedbackHistory(() => ({
		...readFamilyFeedbackListFilters(this.getUrl()),
		academicYearId: academicContext.yearId || academicContext.years[0]?.id,
		lang: academicContext.uiLang,
		scope: this.optionScope,
	}), () => {
		this.clearDetail();
		this.clearOptions();
		this.clearTemplates();
		if (!this.history.denied)
			this.detailReload++;
	});

	options = $state<StaffFeedbackOptions>();
	optionsStatus = $state<'loading' | 'ready' | 'error' | 'denied'>('loading');

	templates = $state<FamilyFeedbackTemplate[]>([]);
	templatesStatus = $state<'loading' | 'ready' | 'error' | 'denied'>('loading');
	includeArchivedTemplates = $state(false);

	comments = $state<FamilyFeedbackComment[]>([]);
	commentsTargetId = $state<string | undefined>(undefined);
	commentsStatus = $state<'ready' | 'loading' | 'error'>('ready');
	aggregate = $state<FamilyFeedbackAggregate | undefined>(undefined);
	aggregateStatus = $state<'ready' | 'loading' | 'error'>('ready');
	reviewCampaignId = $state<string | undefined>(undefined);

	readonly filters: ListFiltersState<FamilyFeedbackListFilters>;

	private readonly versions = new RouteVersionSnapshot(FAMILY_FEEDBACK_VERSION_FAMILIES);

	constructor(private readonly getUrl: () => URL) {
		this.filters = new ListFiltersState(
			{
				getUrl,
				write: writeFamilyFeedbackListFilters,
				goto: href => appGoto(href, { replaceState: true, keepFocus: true, noScroll: true }),
			},
			() => readFamilyFeedbackListFilters(getUrl()),
		);
	}

	get selectedId() {
		return familyFeedbackDetailIdFromUrl(this.getUrl());
	}

	get selected(): FamilyFeedbackCampaignDetail | undefined {
		const id = this.selectedId;
		if (!id) {
			return undefined;
		}
		return this.findCampaign(id);
	}

	findCampaign(id: string): FamilyFeedbackCampaignDetail | undefined {
		return this.loadedScope === this.optionScope && this.detail?.id === id ? this.detail : undefined;
	}

	campaignTitle(campaign: Pick<FamilyFeedbackCampaign, 'id' | 'title'>): string {
		return campaign.title || campaign.id;
	}

	readCampaign(id: string, signal?: AbortSignal) {
		return getFamilyFeedbackCampaign(queryClient(), id, signal);
	}

	get optionScope() {
		return JSON.stringify([authSession.authUserId, authSession.userId, authSession.schoolId, academicContext.yearId, academicContext.scopeGeneration]);
	}

	clearOptions() {
		this.options = undefined;
		this.optionsStatus = 'loading';
	}

	clearTemplates() {
		this.templates = [];
		this.templatesStatus = 'loading';
	}

	upsertTemplate(template: FamilyFeedbackTemplate) {
		const next = this.templates.map(existing =>
			template.isDefault && existing.id !== template.id
				? { ...existing, isDefault: false }
				: existing,
		);
		const index = next.findIndex(existing => existing.id === template.id);
		if (index >= 0) {
			next[index] = template;
		}
		else {
			next.unshift(template);
		}
		this.templates = this.includeArchivedTemplates
			? next
			: next.filter(item => !item.archivedAt);
	}

	readOptions(signal: AbortSignal, q?: string): Promise<StaffFeedbackOptions> {
		const academicYearId = academicContext.yearId || academicContext.years[0]?.id;
		return academicYearId
			? loadFeedbackOptions(queryClient(), { academicYearId, q }, signal)
			: Promise.resolve({ templates: [], classGroups: [] });
	}

	handleOptionsDenial(error: unknown) {
		if (!(error instanceof ApiError) || (error.status !== 401 && error.status !== 403)) {
			return false;
		}
		this.clearOptions();
		this.optionsStatus = 'denied';
		return true;
	}

	async loadOptions(signal: AbortSignal) {
		const scope = this.optionScope;
		this.clearOptions();
		try {
			const page = await this.readOptions(signal);
			if (signal.aborted || scope !== this.optionScope) {
				return;
			}
			this.options = page;
			this.optionsStatus = 'ready';
		}
		catch (error) {
			if (!signal.aborted && scope === this.optionScope && !this.handleOptionsDenial(error))
				this.optionsStatus = 'error';
		}
	}

	async loadTemplates(includeArchived = this.includeArchivedTemplates, signal?: AbortSignal) {
		const scope = this.optionScope;
		this.includeArchivedTemplates = includeArchived;
		this.templatesStatus = 'loading';
		try {
			const items = await listFamilyFeedbackTemplates(queryClient(), { includeArchived }, signal);
			if (signal?.aborted || scope !== this.optionScope) {
				return;
			}
			this.templates = items;
			this.templatesStatus = 'ready';
		}
		catch (error) {
			if (signal?.aborted || scope !== this.optionScope) {
				return;
			}
			if (error instanceof ApiError && (error.status === 401 || error.status === 403)) {
				this.templates = [];
				this.templatesStatus = 'denied';
				return;
			}
			this.templatesStatus = 'error';
		}
	}

	appendCampaign(campaign: FamilyFeedbackCampaignDetail) {
		this.detail = campaign;
		this.loadedScope = this.optionScope;
	}

	detailGeneration = 0;
	detailReload = $state(0);

	clearDetail() {
		this.detailGeneration++;
		this.detail = undefined;
		this.reviewCampaignId = undefined;
		this.commentsTargetId = undefined;
		this.comments = [];
		this.commentsStatus = 'ready';
		this.aggregate = undefined;
		this.aggregateStatus = 'ready';
	}

	patchCampaign(id: string, patch: Partial<FamilyFeedbackCampaignDetail>) {
		const current = this.findCampaign(id);
		if (!current)
			return;
		this.detail = { ...current, ...patch };
		if (
			this.detail.status !== current.status
			|| this.detail.title !== current.title
			|| this.detail.opensAt !== current.opensAt
			|| this.detail.closesAt !== current.closesAt
		) {
			void this.refreshSlice().catch(() => {});
		}
	}

	patchTarget(campaignId: string, updated: FamilyFeedbackTarget) {
		const current = this.findCampaign(campaignId);
		if (!current)
			return;
		this.detail = {
			...current,
			targets: current.targets.map(target => target.id === updated.id ? { ...target, ...updated } : target),
		};
		if (this.aggregate && this.aggregate.campaignId === campaignId) {
			this.aggregate = {
				...this.aggregate,
				targets: this.aggregate.targets.map(target =>
					target.targetId === updated.id
						? { ...target, themes: updated.themeDraft }
						: target,
				),
			};
		}
	}

	async loadComments(campaignId: string, targetId: string, signal?: AbortSignal) {
		const scope = this.optionScope;
		this.reviewCampaignId = campaignId;
		this.commentsTargetId = targetId;
		if (!hasPermission(FAMILY_FEEDBACK_MODERATE_PERMISSION)) {
			this.comments = [];
			this.commentsStatus = 'ready';
			return;
		}
		this.commentsStatus = 'loading';
		try {
			const comments = await listFamilyFeedbackComments(queryClient(), { campaignId, targetId }, signal);
			if (signal?.aborted || this.reviewCampaignId !== campaignId || this.commentsTargetId !== targetId || scope !== this.optionScope) {
				return;
			}
			this.comments = comments;
			this.commentsStatus = 'ready';
		}
		catch {
			if (signal?.aborted || this.reviewCampaignId !== campaignId || this.commentsTargetId !== targetId || scope !== this.optionScope) {
				return;
			}
			this.comments = [];
			this.commentsStatus = 'error';
		}
	}

	async loadAggregates(campaignId: string, signal?: AbortSignal) {
		const scope = this.optionScope;
		this.reviewCampaignId = campaignId;
		const campaign = this.findCampaign(campaignId);
		if (!campaign || (campaign.status !== 'closed' && campaign.status !== 'published' && campaign.status !== 'archived')) {
			this.aggregate = undefined;
			this.aggregateStatus = 'ready';
			return;
		}
		this.aggregateStatus = 'loading';
		try {
			const aggregate = await getFamilyFeedbackAggregateReview(queryClient(), { campaignId }, signal);
			if (signal?.aborted || this.reviewCampaignId !== campaignId || scope !== this.optionScope) {
				return;
			}
			this.aggregate = aggregate;
			this.aggregateStatus = 'ready';
		}
		catch {
			if (signal?.aborted || this.reviewCampaignId !== campaignId || scope !== this.optionScope) {
				return;
			}
			this.aggregate = undefined;
			this.aggregateStatus = 'error';
		}
	}

	async refreshSlice(signal?: AbortSignal) {
		const version = this.versions.capture();
		if (await this.history.refresh(signal))
			this.versions.markLoaded(version);
	}

	async invalidateIfStale() {
		if (!this.versions.hasLoaded() || !this.versions.isStale()) {
			return;
		}
		await this.refreshSlice();
		const selected = this.selectedId;
		if (selected && this.findCampaign(selected)) {
			this.clearDetail();
			this.detailReload++;
		}
	}

	hydrateFiltersFromUrl() {
		this.filters.hydrate(readFamilyFeedbackListFilters(this.getUrl()));
	}

	queryListPage() {
		return querySchoolFamilyFeedbackPage(this);
	}

	async ensureDrawerSelection(campaignId: string, signal?: AbortSignal) {
		const { bootstrapAppShell } = await import('$lib/auth/bootstrap-app');
		await bootstrapAppShell();
		signal?.throwIfAborted();
		return ensureFamilyFeedbackDrawerSelection(this, campaignId, signal);
	}

	createTemplate(...args: Parameters<typeof createFamilyFeedbackTemplateOnPage> extends [FamilyFeedbackPageState, ...infer R] ? R : never) {
		return createFamilyFeedbackTemplateOnPage(this, ...args);
	}

	updateTemplate(...args: Parameters<typeof updateFamilyFeedbackTemplateOnPage> extends [FamilyFeedbackPageState, ...infer R] ? R : never) {
		return updateFamilyFeedbackTemplateOnPage(this, ...args);
	}

	archiveTemplate(...args: Parameters<typeof archiveFamilyFeedbackTemplateOnPage> extends [FamilyFeedbackPageState, ...infer R] ? R : never) {
		return archiveFamilyFeedbackTemplateOnPage(this, ...args);
	}

	createCampaign(...args: Parameters<typeof createFamilyFeedbackCampaignOnPage> extends [FamilyFeedbackPageState, ...infer R] ? R : never) {
		return createFamilyFeedbackCampaignOnPage(this, ...args);
	}

	updateCampaign(...args: Parameters<typeof updateFamilyFeedbackCampaignOnPage> extends [FamilyFeedbackPageState, ...infer R] ? R : never) {
		return updateFamilyFeedbackCampaignOnPage(this, ...args);
	}

	saveThemeDraft(...args: Parameters<typeof saveFamilyFeedbackThemeDraftOnPage> extends [FamilyFeedbackPageState, ...infer R] ? R : never) {
		return saveFamilyFeedbackThemeDraftOnPage(this, ...args);
	}

	scheduleCampaign(...args: Parameters<typeof scheduleFamilyFeedbackCampaignOnPage> extends [FamilyFeedbackPageState, ...infer R] ? R : never) {
		return scheduleFamilyFeedbackCampaignOnPage(this, ...args);
	}

	openCampaign(...args: Parameters<typeof openFamilyFeedbackCampaignOnPage> extends [FamilyFeedbackPageState, ...infer R] ? R : never) {
		return openFamilyFeedbackCampaignOnPage(this, ...args);
	}

	closeCampaign(...args: Parameters<typeof closeFamilyFeedbackCampaignOnPage> extends [FamilyFeedbackPageState, ...infer R] ? R : never) {
		return closeFamilyFeedbackCampaignOnPage(this, ...args);
	}

	cancelCampaign(...args: Parameters<typeof cancelFamilyFeedbackCampaignOnPage> extends [FamilyFeedbackPageState, ...infer R] ? R : never) {
		return cancelFamilyFeedbackCampaignOnPage(this, ...args);
	}

	publishCampaign(...args: Parameters<typeof publishFamilyFeedbackCampaignOnPage> extends [FamilyFeedbackPageState, ...infer R] ? R : never) {
		return publishFamilyFeedbackCampaignOnPage(this, ...args);
	}

	archiveCampaign(...args: Parameters<typeof archiveFamilyFeedbackCampaignOnPage> extends [FamilyFeedbackPageState, ...infer R] ? R : never) {
		return archiveFamilyFeedbackCampaignOnPage(this, ...args);
	}
}

export function setFamilyFeedbackPageState(state: FamilyFeedbackPageState) {
	setContext(FAMILY_FEEDBACK_PAGE_STATE_KEY, state);
}

export function getFamilyFeedbackPageState(): FamilyFeedbackPageState {
	return getContext<FamilyFeedbackPageState>(FAMILY_FEEDBACK_PAGE_STATE_KEY);
}
