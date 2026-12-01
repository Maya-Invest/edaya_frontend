import type { FamilyFeedbackQuestion, FamilyFeedbackTemplate } from '$lib/api/family-feedback-types';
import type { EntityVersionKey } from '$lib/entity-versions.svelte';
import type { FamilyFeedbackTemplatesListFilters } from '$lib/list/list-url-filters';
import { academicContext } from '$lib/academic/context.svelte';
import { listFamilyFeedbackTemplates } from '$lib/api/family-feedback-data';
import { authSession } from '$lib/auth/session.svelte';
import { ListFiltersState } from '$lib/list/list-filters-state.svelte';
import {
	readFamilyFeedbackTemplatesListFilters,
	writeFamilyFeedbackTemplatesListFilters,
} from '$lib/list/list-url-filters';
import { appGoto } from '$lib/navigation/app-navigation';
import { RouteVersionSnapshot } from '$lib/navigation/route-version-snapshot';
import { queryClient } from '$lib/queries/client';
import { ApiError } from '@maya-invest/edaya-api-client';
import { getContext, setContext } from 'svelte';
import {
	archiveFamilyFeedbackTemplateOnConfigPage,
	createFamilyFeedbackTemplateOnConfigPage,
	updateFamilyFeedbackTemplateOnConfigPage,
} from './lib/family-feedback-templates-mutations';
import { queryFamilyFeedbackTemplatesPage } from './lib/family-feedback-templates-queries';

const FAMILY_FEEDBACK_TEMPLATES_VERSION_FAMILIES = ['familyFeedback'] as const satisfies readonly EntityVersionKey[];
const FAMILY_FEEDBACK_TEMPLATES_PAGE_STATE_KEY = Symbol('family-feedback-templates-page-state');

export class FamilyFeedbackTemplatesPageState {
	templates = $state<FamilyFeedbackTemplate[]>([]);
	includeArchived = $state(false);
	reloading = $state(false);
	denied = $state(false);
	error = $state(false);

	readonly filters: ListFiltersState<FamilyFeedbackTemplatesListFilters>;

	private readonly versions = new RouteVersionSnapshot(FAMILY_FEEDBACK_TEMPLATES_VERSION_FAMILIES);

	constructor(private readonly getUrl: () => URL) {
		this.filters = new ListFiltersState(
			{
				getUrl,
				write: writeFamilyFeedbackTemplatesListFilters,
				goto: href => appGoto(href, { replaceState: true, keepFocus: true, noScroll: true }),
			},
			() => readFamilyFeedbackTemplatesListFilters(getUrl()),
		);
	}

	get scope() {
		return JSON.stringify([authSession.authUserId, authSession.userId, authSession.schoolId, academicContext.scopeGeneration]);
	}

	applyTemplates(items: FamilyFeedbackTemplate[]) {
		this.templates = items;
		this.denied = false;
		this.error = false;
		this.versions.markLoaded();
	}

	templateFor(id: string): FamilyFeedbackTemplate | undefined {
		return this.templates.find(item => item.id === id);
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
		this.templates = this.includeArchived
			? next
			: next.filter(item => !item.archivedAt);
	}

	async loadTemplates(includeArchived = this.includeArchived, signal?: AbortSignal): Promise<FamilyFeedbackTemplate[]> {
		const capturedScope = this.scope;
		this.includeArchived = includeArchived;
		this.reloading = true;
		this.error = false;
		try {
			const items = await listFamilyFeedbackTemplates(queryClient(), { includeArchived }, signal);
			if (signal?.aborted || capturedScope !== this.scope) {
				return this.templates;
			}
			this.applyTemplates(items);
			return items;
		}
		catch (err) {
			if (signal?.aborted || capturedScope !== this.scope) {
				return this.templates;
			}
			if (err instanceof ApiError && (err.status === 401 || err.status === 403)) {
				this.templates = [];
				this.denied = true;
				throw err;
			}
			this.error = true;
			throw err;
		}
		finally {
			if (capturedScope === this.scope) {
				this.reloading = false;
			}
		}
	}

	async refreshSlice(signal?: AbortSignal) {
		try {
			await this.loadTemplates(this.includeArchived, signal);
		}
		catch {
			// Retain current templates if background reload fails.
		}
	}

	async invalidateIfStale() {
		if (!this.versions.hasLoaded() || !this.versions.isStale()) {
			return;
		}
		await this.refreshSlice();
	}

	queryListPage() {
		return queryFamilyFeedbackTemplatesPage(this);
	}

	createTemplate(input: {
		title: string;
		description?: string;
		questions: FamilyFeedbackQuestion[];
		allowComment: boolean;
		isDefault: boolean;
		successMessage?: string;
	}) {
		return createFamilyFeedbackTemplateOnConfigPage(this, input);
	}

	updateTemplate(input: {
		id: string;
		title: string;
		description: string | null;
		questions: FamilyFeedbackQuestion[];
		allowComment: boolean;
		isDefault: boolean;
		successMessage?: string;
	}) {
		return updateFamilyFeedbackTemplateOnConfigPage(this, input);
	}

	archiveTemplate(id: string, successMessage?: string) {
		return archiveFamilyFeedbackTemplateOnConfigPage(this, id, successMessage);
	}
}

export function setFamilyFeedbackTemplatesPageState(state: FamilyFeedbackTemplatesPageState) {
	setContext(FAMILY_FEEDBACK_TEMPLATES_PAGE_STATE_KEY, state);
}

export function getFamilyFeedbackTemplatesPageState(): FamilyFeedbackTemplatesPageState {
	return getContext<FamilyFeedbackTemplatesPageState>(FAMILY_FEEDBACK_TEMPLATES_PAGE_STATE_KEY);
}
