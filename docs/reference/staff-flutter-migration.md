# Staff migration contract

## Boundary and authority

The [pre-port review](staff-pre-port.md) records source and Rust coverage. Use the [Admin EDAYA Design Pack](../../apps/admin/design/README.md) for Staff presentation and the current Staff source for routes, content, grants and actions. Use Levit 0.2.0 throughout and the Rust backend exclusively. The Staff shell walkthrough illustrates structure and navigation.

- [Documentation](../../../edaya_frontend/docs/specs/documentation-spec.md) sets ownership and the documentation workflow.
- [Design language](../../../edaya_frontend/docs/specs/design-language-spec.md) documents the source appearance for comparison.
- [App shell](../../../edaya_frontend/docs/specs/app-shell-spec.md) defines context, authorized navigation, headers and overlays.
- [Shared components](../../../edaya_frontend/docs/specs/shared-components-spec.md) defines component responsibilities, variants and interactions.
- [Route state](../../../edaya_frontend/docs/specs/route-state-spec.md) governs URL reconstruction, stale responses, drafts and mutation boundaries.
- [Feature architecture](../../../edaya_frontend/docs/specs/feature-architecture-spec.md) section 7 is the route inventory and source for per-feature exceptions. Start with the [Staff brief](../../../edaya_frontend/apps/webapp/PRODUCT.md).

## Shell references

Use the [common Flutter Web shell](../specs/app-shell-spec.md) and [school workspace profile](../specs/staff-shell-spec.md) together. Trace each catalog feature to its assigned surface and named exception. The Admin pack includes only the common contract and platform profile. The [Staff example](staff-shell/README.md) runs separately with synthetic records and makes no API calls. Its controls document transitions, not a production route or new grant.

## What travels

Promote presentation primitives into a platform-neutral Flutter library when a second consumer exists. Keep one role vocabulary and separate Admin and Staff profiles. Make sizes, typography, motion and layout choices explicit inputs at the theme boundary. Preserve Admin token tests before moving code. Avoid importing apps/admin from Staff.

- **Tier 0** owns type, color roles, focus, icons, spacing, surfaces, fields, buttons and feedback. Accept formatted values and callbacks.
- **Tier 1** composes the active shell, list header, filter panel, table, overlay and return focus. Inject profile and authorized actions.
- **Tier 2** binds reusable domain identity, school context and status meaning. School and platform actors stay separate.
- **Tier 3** owns route-specific composition. Route and layout state own reads, commands, revisions and durable selection. Keep shared smart workflow I/O scoped to its explicit workflow lifetime. Presentation owns transient focus, hover and disclosure.

## Profile differences

- **Presentation.** Both apps consume [edaya_web_design](../../packages/edaya_web_design/lib/edaya.dart). Admin retains its original exports. The shared pack owns layout budgets, controls, Ink pairs, fonts, and light and dark themes. Staff owns appearance preferences separately.
- **Shell.** Include school and academic year, preview changes before applying, guard dirty work, refresh grants and invalidate obsolete data. Keep platform credentials and calls separate.
- **Collections.** Staff uses title and count, search, Filter and an overflow menu with the primary action first. Preserve blocked explanations and grant-based omissions. Use 250 ms search with immediate Enter and clear. One immediate facet panel retains search and context. Avoid Admin’s draft Apply model here. Query the authorized dataset on the server.
- **Tables.** Reuse the pack’s grid with server sorting and labelled compact records. Do not reproduce Svelte dimensions.
- **Inspection.** Keep the shell and return path available. Use selectable facts and a bounded editor. Route longer tasks to a page.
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
