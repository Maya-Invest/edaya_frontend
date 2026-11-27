import type { PrimaryStatus } from '$lib/auth/client';
import { authRequest } from '$lib/auth/client';
import { testOtpAvailable } from './capabilities';

/** Transient testing credentials; replacement, expiry and backgrounding invalidate reads. */
export class TestOtpPanelState {
	available = $state(false);
	otp = $state('');
	loading = $state(false);
	failed = $state(false);
	visible = $state(true);
	private generation = 0;
	private currentChallenge: string | undefined;

	constructor(
		private readonly primary: () => PrimaryStatus | null,
		private readonly busy: () => boolean,
		private readonly now: () => number,
		private readonly onCode?: (otp: string) => void,
		private readonly onClear?: (otp: string) => void,
	) {}

	get pending() {
		const primary = this.primary();
		return primary?.lifecycle === 'pending' && primary.expiresAt > this.now();
	}

	get entered() {
		return this.otp.length > 0;
	}

	clear = (clearInput = false) => {
		const previous = this.otp;
		this.generation++;
		this.otp = '';
		this.loading = false;
		this.failed = false;
		if (clearInput && previous)
			this.onClear?.(previous);
	};

	synchronize() {
		const challenge = this.primary()?.challenge;
		const invalidated = challenge !== this.currentChallenge || !this.pending || !this.visible;
		if (invalidated)
			this.clear(true);
		else if (this.busy())
			this.clear(false);
		this.currentChallenge = challenge;
	}

	mount() {
		this.visible = document.visibilityState === 'visible';
		let alive = true;
		void testOtpAvailable().then((value) => {
			if (alive)
				this.available = value;
		});
		const hide = () => {
			this.visible = document.visibilityState === 'visible';
			this.clear(true);
		};
		const clearOnLeave = () => this.clear(true);
		document.addEventListener('visibilitychange', hide);
		window.addEventListener('pagehide', clearOnLeave);
		return () => {
			alive = false;
			this.clear(true);
			document.removeEventListener('visibilitychange', hide);
			window.removeEventListener('pagehide', clearOnLeave);
		};
	}

	async enter() {
		const primary = this.primary();
		if (!primary || !this.pending || this.busy() || !this.visible || this.loading)
			return;
		const challenge = primary.challenge;
		const version = ++this.generation;
		this.loading = true;
		this.failed = false;
		const { data } = await authRequest<{ challenge: string; otp: string; channel: string; expiresAt: number }>('testing/otp', { challenge });
		if (version !== this.generation || challenge !== this.primary()?.challenge || !this.pending || this.busy() || !this.visible)
			return;
		this.loading = false;
		if (data?.challenge === challenge && data.expiresAt > this.now()) {
			this.otp = data.otp;
			this.onCode?.(data.otp);
		}
		else {
			this.failed = true;
		}
	}
}
