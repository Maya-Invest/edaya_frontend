import { afterEach, expect, mock, test } from 'bun:test';
import { ApiError } from '@maya-invest/edaya-api-client';
import type { FamilyFeedbackCampaign, FamilyFeedbackCampaignDetail, FamilyFeedbackTarget } from '../../src/lib/api/family-feedback-types';
import type { FamilyFeedbackPageState } from '../../src/routes/(app)/school/family-feedback/family-feedback-page.svelte';

const session = { authUserId: 'account', userId: 'staff', schoolId: 'school' };
const errors: string[] = [];
let requests = 0;
let reads = 0;
let command: () => Promise<FamilyFeedbackCampaign>;
let read: () => Promise<FamilyFeedbackCampaignDetail | null>;
let themeCommand: () => Promise<FamilyFeedbackTarget>;

mock.module('$lib/auth/session.svelte', () => ({ authSession: session }));
mock.module('$lib/academic/context.svelte', () => ({ academicContext: { yearId: 'year', years: [{ id: 'year' }] } }));
mock.module('$lib/api/school-client', () => ({ getBrowserSchoolClient: () => ({}) }));
mock.module('$lib/toast.svelte', () => ({ toast: { error: (message: string) => errors.push(message), success: () => {} } }));
mock.module('$lib/i18n', () => ({ t: { subscribe: (fn: (value: unknown) => void) => { fn((key: string) => key); return () => {}; } } }));
mock.module('$lib/api/family-feedback-data', () => ({
	createFamilyFeedbackTemplate: async () => ({}),
	updateFamilyFeedbackTemplate: async () => ({}),
	archiveFamilyFeedbackTemplate: async () => ({}),
	createFamilyFeedbackCampaign: async () => ({}),
	updateFamilyFeedbackCampaign: async () => ({}),
	previewFamilyFeedbackAudience: async () => ({}),
	saveFamilyFeedbackThemeDraft: async () => {
		requests++;
		return themeCommand();
	},
	runFamilyFeedbackCampaignCommand: async () => {
		requests++;
		return command();
	},
	getFamilyFeedbackCampaign: async () => {
		reads++;
		return read();
	},
}));

const {
	openFamilyFeedbackCampaignOnPage,
	closeFamilyFeedbackCampaignOnPage,
	saveFamilyFeedbackThemeDraftOnPage,
} = await import('../../src/routes/(app)/school/family-feedback/lib/family-feedback-detail-mutations');

const initial: FamilyFeedbackCampaignDetail = {
	id: 'campaign',
	title: 'Term 1 Feedback',
	status: 'draft',
	academicYearId: 'year',
	academicPeriodId: 'period',
	templateId: 'tpl-1',
	templateTitle: 'Standard Template',
	allowComment: true,
	classGroupIds: ['class-1'],
	classCount: 1,
	targetCount: 1,
	eligibleSlotCount: 15,
	completedSlotCount: 0,
	targets: [
		{
			id: 'target-1',
			campaignId: 'campaign',
			classGroupId: 'class-1',
			classSubjectId: 'cs-1',
			teacherAssignmentId: 'ta-1',
			teacherId: 'teacher-1',
			subjectId: 'sub-1',
			classNameSnapshot: '6e A',
			subjectNameSnapshot: 'Mathematics',
			teacherNameSnapshot: 'Ms. Ada',
			eligibleSlotCount: 15,
			completedSlotCount: 0,
			commentCount: 2,
			hasSnapshot: false,
			canModerate: true,
		},
	],
};

function page(campaign = initial) {
	let current: FamilyFeedbackCampaignDetail = { ...campaign, targets: campaign.targets.map(t => ({ ...t })) };
	const state = {
		selectedId: current.id,
		findCampaign: () => current,
		patchCampaign: (_id: string, patch: Partial<FamilyFeedbackCampaignDetail>) => {
			current = { ...current, ...patch };
		},
		appendCampaign: (next: FamilyFeedbackCampaignDetail) => {
			current = next;
		},
		patchTarget: (_campaignId: string, updated: FamilyFeedbackTarget) => {
			current = {
				...current,
				targets: current.targets.map(target => target.id === updated.id ? { ...target, ...updated } : target),
			};
		},
	} as unknown as FamilyFeedbackPageState;
	return { state, current: () => current };
}

afterEach(() => {
	requests = 0;
	reads = 0;
	errors.length = 0;
	session.schoolId = 'school';
	read = async () => null;
});

test('missing classes and scheduled close are blocked without sending a command', async () => {
	const p = page({ ...initial, classGroupIds: [], classCount: 0 });
	expect(await openFamilyFeedbackCampaignOnPage(p.state, 'campaign')).toBe(false);
	expect(errors).toEqual(['familyFeedback.error.classesRequired']);
	expect(await closeFamilyFeedbackCampaignOnPage(page({ ...initial, status: 'scheduled' }).state, 'campaign')).toBe(false);
	expect(requests).toBe(0);
});

test('a successful opening updates the visible status with one command', async () => {
	const p = page();
	command = async () => ({ ...initial, status: 'open' });
	read = async () => ({ ...initial, status: 'open' });
	expect(await openFamilyFeedbackCampaignOnPage(p.state, 'campaign')).toBe(true);
	expect(p.current().status).toBe('open');
	expect(requests).toBe(1);
});

test('domain conflict refreshes for review and preserves the specific reason', async () => {
	const p = page();
	command = async () => {
		throw new ApiError(409, { code: 'FAMILY_FEEDBACK_NO_TARGETS' });
	};
	read = async () => ({ ...initial, targetCount: 0 });
	expect(await openFamilyFeedbackCampaignOnPage(p.state, 'campaign')).toBe(false);
	expect(errors).toEqual(['familyFeedback.error.noTargets']);
	expect(p.current().targetCount).toBe(0);
	expect(requests).toBe(1);
	expect(reads).toBe(1);
});

test('stale lifecycle is refreshed without retrying the opening', async () => {
	const p = page();
	command = async () => {
		throw new ApiError(409, { code: 'FAMILY_FEEDBACK_LIFECYCLE_INVALID' });
	};
	read = async () => ({ ...initial, status: 'closed' });
	expect(await openFamilyFeedbackCampaignOnPage(p.state, 'campaign')).toBe(false);
	expect(p.current().status).toBe('closed');
	expect(requests).toBe(1);
	expect(errors).toEqual(['familyFeedback.error.lifecycle']);
});

test('failed refresh retains the original reason and failed commands do not produce a success', async () => {
	const p = page();
	command = async () => {
		throw new ApiError(409, { code: 'FAMILY_FEEDBACK_NO_ELIGIBLE_SLOTS' });
	};
	read = async () => {
		throw new Error('offline');
	};
	expect(await openFamilyFeedbackCampaignOnPage(p.state, 'campaign')).toBe(false);
	expect(p.current().status).toBe('draft');
	expect(errors).toEqual(['familyFeedback.error.noEligibleSlots']);
	expect(requests).toBe(1);
});

test('late success cannot update a different school', async () => {
	const p = page();
	command = async () => {
		session.schoolId = 'other';
		return { ...initial, status: 'open' };
	};
	await openFamilyFeedbackCampaignOnPage(p.state, 'campaign');
	expect(p.current().status).toBe('draft');
});

test('late conflict refresh cannot update a different school', async () => {
	const p = page();
	command = async () => {
		throw new ApiError(409, { code: 'FAMILY_FEEDBACK_LIFECYCLE_INVALID' });
	};
	read = async () => {
		session.schoolId = 'other';
		return { ...initial, status: 'closed' };
	};
	await openFamilyFeedbackCampaignOnPage(p.state, 'campaign');
	expect(p.current().status).toBe('draft');
	expect(requests).toBe(1);
});

test('network failure preserves campaign and does not issue a refresh or retry', async () => {
	const p = page();
	command = async () => {
		throw new Error('offline');
	};
	expect(await openFamilyFeedbackCampaignOnPage(p.state, 'campaign')).toBe(false);
	expect(p.current().status).toBe('draft');
	expect(requests).toBe(1);
	expect(reads).toBe(0);
});

test('saving a per-target theme draft patches the matching target', async () => {
	const p = page({ ...initial, status: 'closed' });
	themeCommand = async () => ({
		...initial.targets[0]!,
		themeDraft: 'Clear explanations and timely feedback.',
	});
	expect(await saveFamilyFeedbackThemeDraftOnPage(p.state, {
		campaignId: 'campaign',
		targetId: 'target-1',
		themeDraft: 'Clear explanations and timely feedback.',
	})).toBe(true);
	expect(p.current().targets[0]?.themeDraft).toBe('Clear explanations and timely feedback.');
	expect(requests).toBe(1);
});
