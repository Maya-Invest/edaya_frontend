import { describe, expect, it } from 'bun:test';
import { ApiError } from '@maya-invest/edaya-api-client';
import type { FamilyFeedbackCampaignDetail } from '../../src/lib/api/family-feedback-types';
import type { FamilyFeedbackPageState } from '../../src/routes/(app)/school/family-feedback/family-feedback-page.svelte';
import { ensureFamilyFeedbackDrawerSelection } from '../../src/routes/(app)/school/family-feedback/lib/family-feedback-queries';

function campaign(id: string): FamilyFeedbackCampaignDetail {
	return {
		id,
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
		eligibleSlotCount: 12,
		completedSlotCount: 0,
		targets: [],
	};
}

describe('ensureFamilyFeedbackDrawerSelection', () => {
	it('keeps a campaign already in route state', async () => {
		const state = {
			findCampaign: (id: string) => id === 'camp-1' ? campaign('camp-1') : undefined,
			refreshSlice: async () => {
				throw new Error('should not refresh');
			},
		} as Pick<FamilyFeedbackPageState, 'findCampaign' | 'refreshSlice'>;

		await expect(ensureFamilyFeedbackDrawerSelection(state as FamilyFeedbackPageState, 'camp-1')).resolves.toBe(true);
	});

	it('resolves a missing selection once by ID', async () => {
		const requests: string[] = [];
		const campaigns: FamilyFeedbackCampaignDetail[] = [];
		const state = {
			selectedId: 'camp-1',
			findCampaign: () => undefined,
			readCampaign: async (id: string) => {
				requests.push(id);
				return campaign(id);
			},
			appendCampaign: (row: FamilyFeedbackCampaignDetail) => campaigns.push(row),
		};
		await expect(ensureFamilyFeedbackDrawerSelection(state as unknown as FamilyFeedbackPageState, 'camp-1')).resolves.toBe(true);
		expect(requests).toEqual(['camp-1']);
		expect(campaigns.map(row => row.id)).toEqual(requests);
	});

	it('returns false for an unavailable campaign or 404 response', async () => {
		const missingState = { findCampaign: () => undefined, readCampaign: async () => null };
		await expect(ensureFamilyFeedbackDrawerSelection(missingState as unknown as FamilyFeedbackPageState, 'camp-1')).resolves.toBe(false);

		const notFoundState = {
			findCampaign: () => undefined,
			readCampaign: async () => {
				throw new ApiError(404, { code: 'FAMILY_FEEDBACK_NOT_FOUND' });
			},
		};
		await expect(ensureFamilyFeedbackDrawerSelection(notFoundState as unknown as FamilyFeedbackPageState, 'camp-2')).resolves.toBe(false);
	});
});
