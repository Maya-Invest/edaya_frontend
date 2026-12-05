import type { PrimaryStatus } from './account-client'

export interface TestOtpState {
  available: boolean
  otp: string
  loading: boolean
  failed: boolean
  visible: boolean
}
export function createTestOtpState(): TestOtpState {
  return { available: false, otp: '', loading: false, failed: false, visible: true }
}
export interface TestOtpAccess {
  available: () => Promise<boolean>
  read: (challenge: string) => Promise<{ data: { challenge: string, otp: string, expiresAt: number } | null }>
}

/** Transient testing credentials; replacement, expiry and backgrounding invalidate reads. */
export class TestOtpController {
  get available() { return this.state.available }
  get otp() { return this.state.otp }
  get loading() { return this.state.loading }
  get failed() { return this.state.failed }
  get visible() { return this.state.visible }
  set visible(value: boolean) { this.state.visible = value }
  private generation = 0
  private currentChallenge: string | undefined
  private enteredCode = ''

  constructor(
    private readonly state: TestOtpState,
    private readonly access: TestOtpAccess,
    private readonly primary: () => PrimaryStatus | null,
    private readonly busy: () => boolean,
    private readonly now: () => number,
    private readonly onCode?: (otp: string) => void,
    private readonly onClear?: (otp: string) => void,
  ) {}

  get pending() {
    const primary = this.primary()
    return primary?.lifecycle === 'pending' && primary.expiresAt > this.now()
  }

  get entered() {
    return this.otp.length > 0
  }

  clear = (clearInput = false) => {
    const previous = this.enteredCode
    this.generation++
    this.state.otp = ''
    this.state.loading = false
    this.state.failed = false
    if (clearInput) {
      this.enteredCode = ''
      if (previous)
        this.onClear?.(previous)
    }
  }

  synchronize() {
    const challenge = this.primary()?.challenge
    const invalidated = challenge !== this.currentChallenge || !this.pending || !this.visible
    if (invalidated)
      this.clear(true)
    else if (this.busy())
      this.clear(false)
    this.currentChallenge = challenge
  }

  mount() {
    this.visible = document.visibilityState === 'visible'
    let alive = true
    void this.access.available().then((value) => {
      if (alive)
        this.state.available = value
    })
    const hide = () => {
      this.visible = document.visibilityState === 'visible'
      this.clear(true)
    }
    const clearOnLeave = () => this.clear(true)
    document.addEventListener('visibilitychange', hide)
    window.addEventListener('pagehide', clearOnLeave)
    return () => {
      alive = false
      this.clear(true)
      document.removeEventListener('visibilitychange', hide)
      window.removeEventListener('pagehide', clearOnLeave)
    }
  }

  async enter() {
    const primary = this.primary()
    if (!primary || !this.pending || this.busy() || !this.visible || this.loading)
      return
    const challenge = primary.challenge
    const version = ++this.generation
    this.state.loading = true
    this.state.failed = false
    const { data } = await this.access.read(challenge)
    if (version !== this.generation || challenge !== this.primary()?.challenge || !this.pending || this.busy() || !this.visible)
      return
    this.state.loading = false
    if (data?.challenge === challenge && /^\d{6}$/.test(data.otp) && data.expiresAt > this.now()) {
      this.state.otp = data.otp
      this.enteredCode = data.otp
      this.onCode?.(data.otp)
    }
    else {
      this.state.failed = true
    }
  }
}
