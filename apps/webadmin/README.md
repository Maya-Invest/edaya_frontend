# EDaya Webadmin

SvelteKit platform operator application. Account OTP, required MFA, and recovery use shared `@edaya/web-auth` primitives. Admission uses `/core/platform/me`, independently of school profile resolution. Tokens and one-time integration secrets stay in memory.

The application provides Overview, Schools & Organizations, Operators, Integrations, Settings, Support, School Activities, Admin Activity and My account. Permission-aware forms use explicit request identifiers and server revisions. School creation is an email-only invitation into the existing school app onboarding. Ownership transfer and school preferences live in the school app; `/support` provides minimal current-owner support during suspension. `/billing` redirects to Overview.

**Spark enforcement is blocked:** the Spark checkout is unavailable. Spark controls are unavailable, and the API rejects changes until its request, cached-data, background-job and availability enforcement is implemented and qualified.

Settings uses `/settings` for platform administration and `/settings?tab=schools` for school defaults and limits. Each section has its own editor; the API still saves one revisioned snapshot, so `routes/settings/sections.ts` merges only that section's fields and preserves all others, including blocked Spark values. School-specific preferences remain in the school application. Admins control external notification channels system-wide. Owners choose enabled channels and one preferred channel for default messages. Queued deliveries recheck current policy. Authentication and invitation channels are independent.

## Local development

Prepare the shared client with `bun repo generate client staging --backend-root ../edaya_backend`, then `bun repo generate dependencies`. `PUBLIC_API_URL` identifies the unified API origin; `API_URL` is the development proxy target. The API must trust the admin origin. Run `bun run dev:webadmin` from the frontend root (port 5174).

Run `PUBLIC_TEST_OTP_ACCESS=true bun run dev:webadmin` to enable **Enter test code** for local testing. The backend must advertise OTP capture support. The button fills the pending code without submitting; replacement, expiry, reset and backgrounding clear captured values. Normal releases use `PUBLIC_TEST_OTP_ACCESS=false` and exclude the panel and capture requests. `bun repo dev` enables the flag by default and respects an explicit `false`.

A verified identity in `PLATFORM_BOOTSTRAP_EMAILS` receives every current platform permission, including when an active operator record already exists. The backend reconciles missing permissions on platform requests; inactive operators remain blocked. Other verified accounts receive explicit grants through the app or the backend reviewed-grant CLI. Removing an email from the allowlist does not revoke its persisted grants.

## UI maintenance

The admin uses Tailwind 4 through Vite. Keep daisyUI theme mappings and font registration in the application stylesheet. The generated brand tokens load in the theme layer to avoid shadowing daisyUI variables. Use daisyUI components for appearance and Bits UI for overlays and school selection. Use utilities only for layout, accessibility and `font-heading`. Chart strokes refer to daisyUI semantic colors and use distinct line patterns. The admin styling test checks for component CSS, inline overrides and visual utilities.

Use the nested `edaya-surface` theme on cards and chrome to inherit the active palette while using its surface background. The light separator uses the brand value directly because daisyUI reserves `--border` for a width. Warning components use the solid variant and the chart uses the warning foreground.

The document reads an explicit theme preference before paint. System uses the device color scheme. Keep the preference key in the document and theme controller in sync.

## Verification

Root `bun run verify` checks both applications, shared packages, builds and tests. `bun run test:integration:webadmin` starts disposable Account/School databases and loopback admin/school Vite servers. It exercises real authentication, admin mutations, permission loss, invitations, onboarding, ownership and MFA recovery. Captured codes, tokens and keys stay in memory and are excluded from screenshots/logs. Artifacts are in `apps/webapp/.webadmin-run`.

The fixture requires the sibling backend checkout and Playwright. No production deployment or external email delivery is part of local qualification.
