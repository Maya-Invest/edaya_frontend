import { dev } from '$app/environment';
import * as publicEnv from '$env/static/public';

const { PUBLIC_API_URL, PUBLIC_APP_ENV } = publicEnv;

// Optional public flags must come through SvelteKit's environment module.
// Vite's import.meta.env only exposes its own configured prefixes.
const optionalPublicEnv: Record<string, string> = { ...publicEnv };

export function isDemoLoginEnabled(): boolean {
	return dev; // || PUBLIC_APP_ENV === 'staging';
}

export function isLocalDevApi(): boolean {
	if (!dev || !PUBLIC_API_URL) {
		return false;
	}
	try {
		const host = new URL(PUBLIC_API_URL).hostname;
		return host === 'localhost' || host === '127.0.0.1';
	}
	catch {
		return false;
	}
}

/** Dev/staging helper — mark onboarding complete without finishing every wizard step. */
export function isOnboardingSkipEnabled(): boolean {
	return dev || PUBLIC_APP_ENV === 'staging';
}

export const DEFAULT_PROFILE_PHOTO_MAX_BYTES = 1_048_576;

/** Mirrors API `PROFILE_PHOTO_MAX_BYTES` for client JPEG export. */
export function profilePhotoMaxBytes(): number {
	const parsed = Number(optionalPublicEnv.PUBLIC_PROFILE_PHOTO_MAX_BYTES);
	if (Number.isFinite(parsed) && parsed > 0) {
		return Math.floor(parsed);
	}
	return DEFAULT_PROFILE_PHOTO_MAX_BYTES;
}

/** Mirrors API `ALLOW_PUBLIC_SCHOOL_REGISTRATION` — enabled in dev/staging by default. */
export function isPublicSchoolRegistrationEnabled(): boolean {
	const flag = optionalPublicEnv.PUBLIC_ALLOW_SCHOOL_REGISTRATION;
	if (flag === 'true') {
		return true;
	}
	if (flag === 'false') {
		return false;
	}
	return dev || PUBLIC_APP_ENV === 'staging';
}

export interface MobileAppStoreUrls {
	ios?: string;
	android?: string;
}

function optionalStoreUrl(value: string | undefined): string | undefined {
	const trimmed = value?.trim();
	if (!trimmed)
		return undefined;
	try {
		const parsed = new URL(trimmed);
		return parsed.protocol === 'https:' ? parsed.toString() : undefined;
	}
	catch {
		return undefined;
	}
}

/** Published store listings; the same apps serve staging and production. PUBLIC_*_STORE_URL overrides them. */
export const MOBILE_APP_STORE_URLS = {
	guardian: {
		ios: 'https://apps.apple.com/ca/app/edaya/id6834685070?l=fr-CA',
		android: 'https://play.google.com/store/apps/details?id=ca.mayainvest.edaya.guardian',
	},
	teacher: {
		ios: 'https://apps.apple.com/ca/app/edaya-prof/id6834696139?l=fr-CA',
		android: 'https://play.google.com/store/apps/details?id=ca.mayainvest.edaya.teacher',
	},
} as const satisfies Record<'guardian' | 'teacher', Required<MobileAppStoreUrls>>;

export function mobileAppStoreUrls(kind: 'guardian' | 'teacher'): MobileAppStoreUrls {
	const defaults = MOBILE_APP_STORE_URLS[kind];
	if (kind === 'teacher') {
		return {
			ios: optionalStoreUrl(optionalPublicEnv.PUBLIC_TEACHER_IOS_STORE_URL) ?? defaults.ios,
			android: optionalStoreUrl(optionalPublicEnv.PUBLIC_TEACHER_ANDROID_STORE_URL) ?? defaults.android,
		};
	}
	return {
		ios: optionalStoreUrl(optionalPublicEnv.PUBLIC_GUARDIAN_IOS_STORE_URL) ?? defaults.ios,
		android: optionalStoreUrl(optionalPublicEnv.PUBLIC_GUARDIAN_ANDROID_STORE_URL) ?? defaults.android,
	};
}
