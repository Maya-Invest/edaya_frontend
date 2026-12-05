import type { PrimaryStatus } from '@edaya/web-auth';
import { authRequest } from '$lib/auth/client';
import { createTestOtpState, TestOtpController } from '@edaya/web-auth/testing';
import { testOtpAvailable } from './capabilities';

export class TestOtpPanelState extends TestOtpController {
	constructor(primary: () => PrimaryStatus | null, busy: () => boolean, now: () => number, onCode?: (code: string) => void, onClear?: (code: string) => void) {
		const state = $state(createTestOtpState());
		super(state, { available: testOtpAvailable, read: challenge => authRequest('testing/otp', { challenge }) }, primary, busy, now, onCode, onClear);
	}
}
