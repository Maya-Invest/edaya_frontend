import type { components } from '$lib/api/schema';
import { listAllEntityPages, pendingAccountInvitationForTarget } from '$lib/api/entity-list-filters';
import { getBrowserSchoolClient } from '$lib/api/school-client';

export type AccountInvitation = components['schemas']['AccountInvitation'];
export type AcceptInvitationResult = components['schemas']['AcceptInvitationResponse'];

export async function fetchPendingAccountInvitation(
	kind: components['schemas']['SendAccountInvitationCommand']['kind'],
	targetId: string,
): Promise<AccountInvitation | null> {
	const client = getBrowserSchoolClient();
	const invitations = await client.entities.accountInvitations.list(
		pendingAccountInvitationForTarget(kind, targetId),
	);
	if (invitations[0])
		return invitations[0];
	const legacy = await client.entities.accountInvitations.list({ kind, targetId, status: 'reissue_required', $limit: 1 });
	return legacy[0] ?? null;
}

export type InvitationHistoryEntry = Pick<AccountInvitation, 'deliveryStatus' | 'id' | 'status' | 'contactChannel' | 'contactValue' | 'phoneMethod' | 'createdAt' | 'expiresAt' | 'acceptedAt' | 'createdByStaffId' | 'lastSentAt'>;
export async function fetchAccountInvitationHistory(kind: components['schemas']['SendAccountInvitationCommand']['kind'], targetId: string): Promise<InvitationHistoryEntry[]> {
	const rows = await listAllEntityPages(query => getBrowserSchoolClient().entities.accountInvitations.list(query), { baseQuery: { kind, targetId } });
	return rows.map(({ deliveryStatus, id, status, contactChannel, contactValue, phoneMethod, createdAt, expiresAt, acceptedAt, createdByStaffId, lastSentAt }) => ({ deliveryStatus, id, status, contactChannel, contactValue, phoneMethod, createdAt, expiresAt, acceptedAt, createdByStaffId, lastSentAt }));
}
