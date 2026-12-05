import { createAccountClient } from '@edaya/web-auth';
import { accessTokens } from './bearer-fetch';
import { authTransport } from './transport';

export type { AccountIdentifier, AccountUser, AuthFailure, AuthOutcome, AuthSnapshot, AuthTerms, NotificationLanguage, OtpStart, PrimaryStatus } from '@edaya/web-auth';
export const { authClient, authRequest } = createAccountClient(authTransport, () => accessTokens.clear());
