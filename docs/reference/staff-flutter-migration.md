# Staff migration contract

## Boundary and authority

Only Flutter Web Admin consumes the [EDAYA Design Pack](../../apps/admin/design/README.md) today. Keep the Staff implementation and its six specifications authoritative for Staff. Confirm versions and resolve differences in the relevant specification before changing the product. The pack version, the Flutter shared identity at 1.0.0 and the Staff web identity at 1.0.14 have separate release histories. Compare role by role before adopting a brand update.

- [Documentation](../../../edaya_frontend/docs/specs/documentation-spec.md) sets ownership and the documentation workflow.
- [Design language](../../../edaya_frontend/docs/specs/design-language-spec.md) controls Staff brand, density and responsive behavior.
- [App shell](../../../edaya_frontend/docs/specs/app-shell-spec.md) defines context, authorized navigation, headers and overlays.
- [Shared components](../../../edaya_frontend/docs/specs/shared-components-spec.md) defines component responsibilities, variants and interactions.
- [Route state](../../../edaya_frontend/docs/specs/route-state-spec.md) governs URL reconstruction, stale responses, drafts and mutation boundaries.
- [Feature architecture](../../../edaya_frontend/docs/specs/feature-architecture-spec.md) section 7 is the route inventory and source for per-feature exceptions. Start with the [Staff brief](../../../edaya_frontend/apps/webapp/PRODUCT.md).

## What travels

Promote presentation primitives into a platform-neutral Flutter library when a second consumer exists. Keep one role vocabulary and separate Admin and Staff profiles. Make sizes, typography, motion and layout choices explicit inputs at the theme boundary. Preserve Admin token tests before moving code. Avoid importing apps/admin from Staff.

- **Tier 0** owns type, color roles, focus, icons, spacing, surfaces, fields, buttons and feedback. Accept formatted values and callbacks.
- **Tier 1** composes the active shell, list header, filter panel, table, overlay and return focus. Inject profile and authorized actions.
- **Tier 2** binds reusable domain identity, school context and status meaning. School and platform actors stay separate.
- **Tier 3** owns route-specific composition. Route and layout state own reads, commands, revisions and durable selection. Keep shared smart workflow I/O scoped to its explicit workflow lifetime. Presentation owns transient focus, hover and disclosure.

## Profile differences

- **Identity.** Preserve the supplied assets, Poppins and Inter. Staff starts light-only. Do not inherit Admin’s palette preference. Compare explicit on-color pairs after mapping.
- **Type and space.** Admin uses 22 and 16 headings with 13 records. Staff uses page 28, reduced to 24 below 768, section 20 and Inter 14 and 12. Staff page insets are 24 from 768 and 16 below. Use 24, 16 and 8 group gaps.
- **Controls.** Staff needs at least 44 hit areas, 44 fields with 8 corners and action radius 22. Preserve real hit areas, visible focus and an equivalent keyboard action.
- **Shell.** Staff uses a sidebar from 1024 and a sheet below. Include school and academic year, preview changes before applying, guard dirty work, refresh grants and invalidate obsolete data. Carry class and local term only where the route requires them. Keep platform credentials and calls separate.
- **Collections.** Staff uses title and count, search, Filter and an overflow menu with the primary action first. Preserve blocked explanations and grant-based omissions. Use 250 ms search with immediate Enter and clear. One immediate facet panel retains search and context. Avoid Admin’s draft Apply model here. Query the authorized dataset on the server.
- **Tables.** Staff header minimum 44, rows at least 48 and growing, horizontal padding 16 and zero vertical padding. Pin the 64 utility column at the right. Preserve the specified row, keyboard and menu behavior. Validate pinning, accessibility, scrolling and licensing before choosing a grid engine.
- **Inspection.** Allow one drawer, 50vw from 1024 and full width below. Use two fact columns from 480 of actual content. Use 32rem dialogs, with 48rem only for approved cases. Keep the source list and route state stable through linked inspection.
- **Dates and numbers.** Render calendar days in the school timezone. Preserve exact grade and money decimals, currency, rounding policy, locale, identifier formatting and official reporting periods. Avoid routing them through binary floating point.

## Pilot and rollout

1. Inventory each section 7 route and its variants. Record path, owner, grants, context, requests, mutations, revisions, URL keys, states, overlays, translated labels, narrow layout, evidence and outstanding gaps. Count an unsupported operation as a gap.
2. Validate the shell with two schools, two years and different grants. Test a direct URL, a denied destination, a dirty switch, expired access and late replies. Verify sign-in, invitation, onboarding, account and session recovery before expanding scope.
3. Pilot Students. Search, filter, open a student, follow a guardian link, use Back and return to the original list. Compare identity, query, scroll, focus and permitted actions to the web workflow. Repeat after reload and a membership change. Keep one inspection surface. Extend to guardians, teachers and staff only after this path succeeds.
4. Exercise distinct layouts early. Compare dashboard summaries, announcements, calendar, incidents, feedback, inbox, corrections and school messages. Test long reading, unread state and permitted transitions. For configuration, cover both simple catalogs and dependent edits including profiles, assignments, school calendars, periods, classes and logs.
5. Prove class work separately. Test roster, timetable collisions, lessons, attendance, assessments and reports with large classes, locked terms, long names and partially unavailable data. Preserve multi-cell keyboard movement, save boundaries and revision handling. A schedule needs time and identity axes even on narrow screens.
6. Run finance, checks and tools with synthetic fixtures. Compare totals before and after a payment, verify official receipts, handle stale invoices and prevent duplicate writes. For supported imports compare preview, row errors and committed results, including recovery after interruption. Preserve each server command’s existing scope.

## Per-route acceptance

Use one source fixture for both implementations. Capture current and proposed states at 390, 767, 768, 1023, 1024 and 1440 plus 200% text. Include French and English. Test the allowed, blocked and denied paths, offline failure, older response arriving last, draft protection, deep link, Back and refresh. Compare the command payload, permissions, rounding, record count and outcome. Require a keyboard walkthrough and an accessible reading sequence.

Record evidence with the route, source revision, fixture, role, school and year, expected outcome, actual difference, approved exception and reviewer. Switch ownership only after functional and visual parity have evidence and the previous route remains recoverable during rollout. This plan authorizes no migration or production changes.

## Calendar baseline to reconcile

The [current event page](../../../edaya_frontend/apps/webapp/src/routes/%28app%29/school/calendar/components/CalendarList.svelte) groups results by month and supports title and description search, a type filter, all-day and timed entries, date spans, location and permitted actions. Preserve that content in the route inventory. The feature specification in sections 7.5 and 7.10 requires a time grid, separate handling for timetable occurrences, and a return to the same date and focus after a command. Confirm parity explicitly instead of treating the month list as the target.

The Flutter calendar supplies a browsing surface. Keep reads, authorization, timezone conversion, recurrence expansion, per-event actions, collision rules and persistence in the route. Model the academic period editor separately. Its weekdays are a repeating template without real date navigation. Test keyboard adjustment, clear cancellation, five-minute snapping, adjacent boundaries, independent weekend visibility, school/year resets and failed-save rollback before replacing [the recurring editor](../../../edaya_frontend/apps/webapp/src/lib/components/calendar/WeeklyPeriodCalendar.svelte).
