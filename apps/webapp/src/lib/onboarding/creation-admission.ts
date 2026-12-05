import { authClient } from '$lib/auth/client';
import { createEmptyDraft, loadDraft, saveDraft } from './draft-storage';
import { clearProvisionAttempt } from './provision-attempt';
import { clearOnboardingSummaryHold, clearWizardCompletedInSession } from './wizard-completion-flag';

/** The identifier is not a credential: the API rechecks the verified Account and invitation. */
export async function prepareCreationOnboarding(invitationId: string) {
	const { data } = await authClient.getSession();
	if (!data?.user?.id)
		throw new Error('sign_in_required');
	prepareCreationDraft(data.user.id, invitationId);
}

export function prepareCreationDraft(id: string, invitationId: string) {
	const previous = loadDraft(id);
	if (previous?.creationInvitationId === invitationId)
		return;
	clearProvisionAttempt(id);
	clearOnboardingSummaryHold(id);
	clearWizardCompletedInSession(id);
	saveDraft(id, { ...createEmptyDraft(), creationInvitationId: invitationId });
}
