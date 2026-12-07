import { PUBLIC_API_URL } from '$env/static/public';
import { createAccountTransport } from '@edaya/web-auth';
/** Account transport never calls the school token manager. */
export const authTransport = createAccountTransport(PUBLIC_API_URL.trim());
