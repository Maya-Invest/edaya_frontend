import { readFile } from 'node:fs/promises';
import { plugin } from 'bun';
import { afterEach, describe, expect, mock, test } from 'bun:test';
import { compileModule } from 'svelte/compiler';

plugin({ name: 'account-linking-runes', setup(builder) {
	builder.onLoad({ filter: /account-linking-state\.svelte\.ts$/ }, async ({ path }) => ({ contents: compileModule(new Bun.Transpiler({ loader: 'ts' }).transformSync(await readFile(path, 'utf8')), { filename: path, generate: 'client' }).js.code, loader: 'js' }));
} });
function deferred<T>() {
	let resolve!: (value: T) => void;
	const promise = new Promise<T>((done) => { resolve = done; });
	return { promise, resolve };
}
let load = async (_kind: string, _id: string): Promise<{ id: string } | null> => null;
let mutation = async (_input?: { contactValue?: string; phoneMethod?: string }): Promise<{ invitationId: string; maskedDestination: string } | null> => ({ invitationId: 'invite', maskedDestination: 'a•••@school.test' });
let revocations: string[] = [];
let canRevoke = true;
mock.module('$lib/api/invitation-cache', () => ({ readPendingInvitation: () => null }));
mock.module('$lib/api/invitation-data', () => ({ fetchPendingAccountInvitation: (kind: string, id: string) => load(kind, id), fetchAccountInvitationHistory: async () => [] }));
mock.module('$lib/api/mutations/invitation.mutations', () => ({ sendAccountInvitationMutation: () => mutation(), resendAccountInvitationMutation: (input: Parameters<typeof mutation>[0]) => mutation(input), revokeAccountInvitationMutation: async ({ invitationId }: { invitationId: string }) => { revocations.push(invitationId); return canRevoke; } }));
type PhoneMethod = 'sms' | 'whatsapp';
let options = async (_destination?: string): Promise<{ email: boolean; methods: PhoneMethod[] }> => ({ email: true, methods: ['whatsapp', 'sms'] });
mock.module('$lib/api/school-client', () => ({ getBrowserSchoolClient: () => ({ queries: { getInvitationPhoneOptions: ({ destination }: { destination?: string }) => options(destination) } }) }));
mock.module('$lib/permissions', () => ({ hasPermission: () => true }));
mock.module('$lib/i18n', () => ({ t: { subscribe: (fn: (value: unknown) => void) => { fn((key: string) => key); return () => {}; } } }));
const { AccountLinkingState } = await import('../../src/lib/smart-components/account-linking/account-linking-state.svelte');
const target = (id: string) => ({ kind: 'staff' as const, targetId: id, subjectId: null, contactEmail: '', displayName: id });
afterEach(() => {
	revocations = []; canRevoke = true;
	options = async () => ({ email: true, methods: ['whatsapp', 'sms'] });
	load = async () => null;
	mutation = async () => ({ invitationId: 'invite', maskedDestination: 'a•••@school.test' });
});
describe('account invitation workflow ownership', () => {
	test('ignores an old actor response after navigation', async () => {
		let current = target('first'); const old = deferred<{ id: string } | null>();
		load = async (_, id) => id === 'first' ? old.promise : { id: 'second-invite' };
		const state = new AccountLinkingState(() => current);
		const first = state.loadPending(); state.cancelPending(); current = target('second'); await state.loadPending();
		old.resolve({ id: 'first-invite' }); await first;
		expect(state.pendingInvitationId).toBe('second-invite');
	});
	test('applies successful actions and preserves state after failed requests', async () => {
		const state = new AccountLinkingState(() => target('staff')); await state.loadPending();
		await state.send(); expect(state.linkStatus).toBe('pending');
		mutation = async () => null; await state.resend(); expect(state.pendingInvitationId).toBe('invite'); expect(state.busy).toBe(false);
		state.requestRevoke(); await state.confirmRevoke(); expect(state.linkStatus).toBe('not_linked');
	});
	test('legacy status and revoke confirmation follow the displayed invitation', async () => {
		let current = target('guardian');
		load = async (_, id) => ({ id, status: 'reissue_required', contactChannel: 'email', contactValue: 'g•••@example.test' });
		const state = new AccountLinkingState(() => current);
		await state.loadPending();
		expect(state.linkStatus).toBe('reissue_required');
		state.requestRevoke();
		expect(state.revokeTarget).toEqual({ id: 'guardian', name: 'guardian', address: 'g•••@example.test' });
		state.revokeTarget = null;
		await state.confirmRevoke();
		expect(revocations).toEqual([]);
		state.requestRevoke();
		current = target('teacher');
		await state.loadPending();
		await state.confirmRevoke();
		expect(revocations).toEqual([]);
		state.requestRevoke();
		canRevoke = false;
		await state.confirmRevoke();
		expect(state.revokeError).toBe('confirmation.failed');
		expect(state.linkStatus).toBe('reissue_required');
		canRevoke = true;
		await state.confirmRevoke();
		expect(revocations).toEqual(['teacher', 'teacher']);
		expect(state.linkStatus).toBe('not_linked');
		expect(state.revokeTarget).toBeNull();
	});
	test('an unavailable destination keeps the reissue draft and pending invitation usable', async () => {
		options = async destination => ({ email: false, methods: destination ? ['sms'] : ['whatsapp', 'sms'] });
		load = async () => ({ id: 'pending', contactChannel: 'phone', contactValue: '•••5678', phoneMethod: 'whatsapp' });
		let submissions = 0;
		mutation = async () => {
			submissions++;
			return { invitationId: 'replacement', maskedDestination: '•••5678' };
		};
		const state = new AccountLinkingState(() => target('guardian'));
		await state.loadPending();
		state.openDelivery('resend');
		state.address = '+2250712345678';
		await state.submitDelivery();
		expect(state.eligible).toBe(false);
		expect(state.deliveryOpen).toBe(true);
		expect(state.pendingInvitationId).toBe('pending');
		expect(submissions).toBe(0);
		state.chooseMethod('sms');
		expect(state.address).toBe('+2250712345678');
		await state.submitDelivery();
		expect(submissions).toBe(1);
		expect(state.pendingInvitationId).toBe('replacement');
	});
	test('reissues to the saved phone when staff change only its delivery method', async () => {
		load = async () => ({ id: 'pending', contactChannel: 'phone', contactValue: '•••5678', phoneMethod: 'whatsapp' });
		const writes: NonNullable<Parameters<typeof mutation>[0]>[] = [];
		mutation = async (input) => {
			writes.push(input!);
			return { invitationId: 'replacement', maskedDestination: '•••5678' };
		};
		const state = new AccountLinkingState(() => target('guardian'));
		await state.loadPending();
		state.openDelivery('resend');
		state.chooseMethod('sms');
		expect(state.canKeepDestination).toBe(true);
		expect(state.address).toBe('');
		await state.submitDelivery();
		expect(writes).toHaveLength(1);
		expect(writes[0]?.phoneMethod).toBe('sms');
		expect(writes[0]?.contactValue).toBeUndefined();
		expect(state.pendingDelivery?.address).toBe('•••5678');
	});
	test('all methods disabled prevents opening the send dialog', async () => {
		options = async () => ({ email: false, methods: [] });
		const state = new AccountLinkingState(() => target('teacher'));
		await state.loadPending();
		expect(state.canInvite).toBe(false);
		state.openDelivery('send');
		expect(state.deliveryOpen).toBe(false);
	});
	test('blocks opening the invitation dialog while pending invitation lookup is loading', async () => {
		const pending = deferred<{ id: string; contactChannel: 'email'; contactValue: string } | null>();
		load = () => pending.promise;
		const state = new AccountLinkingState(() => target('staff'));
		const loading = state.loadPending();
		await Promise.resolve();
		await Promise.resolve();
		expect(state.methodsLoading).toBe(false);
		expect(state.pendingLoading).toBe(true);
		expect(state.canInvite).toBe(false);
		state.openDelivery('send');
		expect(state.deliveryOpen).toBe(false);
		pending.resolve({ id: 'pending-1', contactChannel: 'email', contactValue: 's•••@example.test' });
		await loading;
		expect(state.pendingLoading).toBe(false);
		expect(state.canInvite).toBe(true);
		expect(state.linkStatus).toBe('pending');
		expect(state.pendingDelivery).toEqual({ method: 'email', address: 's•••@example.test' });
	});
	test('does not apply a successful write to a newly selected actor', async () => {
		let current = target('first'); const write = deferred<{ invitationId: string; maskedDestination: string } | null>(); mutation = () => write.promise;
		const state = new AccountLinkingState(() => current); await state.loadPending();
		const sending = state.send(); current = target('second'); state.cancelPending(); await state.loadPending();
		write.resolve({ invitationId: 'first-invite', maskedDestination: 'a•••@school.test' }); await sending;
		expect(state.pendingInvitationId).toBeNull(); expect(state.busy).toBe(false);
	});
});
