# EDAYA UI extraction plan

Proposal for the next changes. [Inventory](README.md) · [Source map](areas.md) · [Widget ledger](widgets.tsv) · [Call sites](calls.tsv)

## Package boundaries

Start with a small Flutter package at `packages/edaya_ui`. Ship it in this workspace alongside the existing UI packages. Keep a single public import for general controls and an explicit mobile import for phone and tablet compositions. Grow the API only when a caller has been migrated. A screen with no extraction decision stays with its current owner. Run the review below before promoting a widget marked for review in the ledger.

| Consumer | Proposed dependency and responsibility |
|---|---|
| All four Flutter apps | Use the foundation and supported visual controls. Apps supply localized strings, selected values, permissions, callbacks, routes, validation, focus restoration, draft ownership and outcomes. |
| Guardian and Teacher | Use mobile surfaces and adaptive controls. Preserve independent child and assignment contexts, tab state, routed overlays, back behavior and offline queues. |
| Admin and Staff | Continue through `edaya_web_design` for Desk density, breakpoints, navigation, toolbars, grids and calendars. Depend on UI foundations directly when separated. Keep Syncfusion and its Material compatibility bridge out of mobile. |
| `edaya_shared` | Depend on UI for rendering. Keep school clients, translation lookup, Levit scopes, file grants, image fetching, demo workflows and education logic here. Re-export existing names during migration. |
| `edaya_auth`, `edaya_api_client` | Stay independent of the UI. Convert errors and data to presentation inputs at the existing feature boundary. |
| Entry | Keep static HTML, supplied artwork, fonts, role links, keyboard focus and unknown-path recovery. Compare against exported brand values during release. No Flutter dependency. |

The dependency must run from shared and web packages into UI. A reverse import of `edaya_shared/design.dart` in UI would create a cycle once shared consumes UI. For the first pilot use inherited Flutter themes and explicit mobile geometry. Move token generation and asset ownership in a coordinated change before adding branded controls that require package assets.

## Work sequence and release gates

| Change | Scope and deliverable | Evidence before advancing |
|---|---|---|
| 0 · Baseline | Freeze the source ledger for the migration revision. Trace consumers and overrides for the pilot. Record synthetic before captures for the same data in both apps. | Reconcile source hashes, tests, active routes and demo-only examples. Treat zero direct calls as an investigation trigger. |
| 1 · First shared surface | Register the UI package, set minimum public exports and extract `SurfaceCard` with just its radius, shadow and padding roles. Preserve existing call signatures through exports. Run one preview from production code. | Migrate both owners in the same change. Verify passive and active semantics, single callback, clipping, ink, tint, padding override, keyboard activation and focus. Compare both home screens and one detail list. Keep the original names until imports converge. |
| 2 · Foundations | Transfer EDAYA 1.0.0 token output, palette, typography, theme and logo in dependency order. Update brand generation paths, asset manifests, licensing, font package names, launch generation and visual-literal checks together. Keep compatibility exports including `design.dart`. | Regenerate twice with clean second diff. Check offline fonts and logo variants in all clients. Review literal counts by source before accepting moved paths. Preserve store IDs, signing aliases and native splash/icon outputs. |
| 3 · Mobile components | Move verified active duplicates in small groups following the matrix below. Keep each app's defaults behind thin adapters where needed. Add a catalog entry and widget tests in the same change as each component. | Compare each migrated consumer in both languages, color modes and large text. Recount direct callers and verify no duplicate implementation remains. Explicitly record retained variants. |
| 4 · Cross-app controls | Rank raw Material calls by repeated styling, interaction and actual consumer count. Test one repeated input, feedback or action pattern across phone and web. Prefer ThemeData defaults where Flutter already supplies the required behavior. | Require two real consumers with the same contract before introducing a new abstraction. Check compact web controls, desktop keyboard navigation and phone touch targets independently. |
| 5 · Adaptive compositions | Review list rows, headings, tabs, pickers, actions, sheets and web panels. Isolate visual bodies from their route, focus and session adapters. Keep shared education components in their current package. | Retain tab selection and scroll, editor keys, drafts during resize, picker scope, dialog return focus and route history. Exercise app-specific journeys below. |
| 6 · Adoption | Redirect imports, retire shims after checking aliases/exports and all app builds, register stable public APIs and current examples. Refresh the ledger and review each remaining exception. | Each migrated family has one visual owner, a tested variant matrix, documented usage in the registry and zero unintended old imports. Separate visual changes into subsequent reviews. |

Each change is independently reversible. Keep forwarding exports until both clients build. If a comparison fails, revert the affected migration as a unit, including generation paths and imports. Never keep two editable token sources. Avoid combining a package move with a change to layout, typography, interaction or copy.

## Decisions for mobile source pairs

Paths below are relative to [Guardian design](../../apps/guardian/lib/design) and [Teacher design](../../apps/teacher/lib/design). Compare [file matches](duplicates.tsv) with resolved calls before scheduling work. These are decisions about ownership, independent of whether a particular widget is still active.

| Family | Decision and contract to preserve |
|---|---|
| `spacing.dart`, `typography.dart`, `theme.dart` | Unify mobile aliases and the Accueil theme overlay. Keep generated token names distinct from prototype aliases. Verify actual values, especially 16 padding, 8 list gap, 24 section gap, 16 card radius and zero Material elevation with a decorated shadow. Preserve web Desk roles. |
| `colors.dart`, `StatusChip`, shared `StatusBadge`, web `DeskStatus` | Share the tone vocabulary where it matches. Guardian info follows secondary container colors while Teacher explicitly uses primary tokens. Capture both before choosing any common mapping. Preserve chip icon and label, success blue on mobile, optional badge icons and web contrast pairs. Keep record-to-tone mapping in Staff. |
| `SurfaceCard`, `AttentionCard` | Use the card first. Attention adds important, normal and message fills, icon well and chevron. Only promote that composition if still used. |
| `EmptyState`, shared `DataState`, `DeskEmpty` | Extract title, message and optional recovery presentation. Keep localized fallbacks, refresh policy and error classification with owners. Test disabled or absent callbacks, empty search and first use separately. |
| `SectionHeader`, `SummaryMetric`, `PrototypeProgressBar` | Keep optional trailing actions, value emphasis and clamped 8 dp pill progress. Check for actual call sites before migrating each. Preserve accessibility at 0 and 1. |
| `PersonAvatar` | The identical mobile files wrap another `PersonAvatar` in shared. Consolidate the wrapper there. A generic face can take image, fallback initials, size and accessible name. Keep same-origin credentials, grant lookup, retries and demo transport in shared. |
| `ListRow` | Share row layout with a documented stacking option. Guardian checks width below 600 and scaled 14 above 20 when enabled. Teacher lacks that override. Verify leading/trailing controls, badge, selection, unread tint and tap ownership. |
| `AcademicYearPicker` | Compare compact padding and end-aligned icon in Guardian against Teacher defaults. Keep year eligibility, active year and commit callback outside menu rendering. |
| `StudentContextCard` | Share identity layout only if used. Guardian has an open-profile action in addition to selection. Keep child and class authorization and labels local. |
| `adaptive_page.dart`, `breakpoints.dart`, `shell_chrome.dart` | Separate pure sizing and header layout from inherited shell state. Compare compact 600 and expanded 1000 boundaries against actual shells before promoting older helpers. |
| `list_detail_host.dart`, `master_detail.dart`, `PrototypeDetailScaffold` | Defer host unification. Master retention, drawer coverage, implicit embedding and back/close targets differ. Trace each deep link and dismissal outcome first. |
| Guardian-only and Teacher-only | Keep Guardian parent account, event cards, timetable summary and session categories local. Keep Teacher context, app bar and workspace layout local until reuse is proven. Preserve the 1168 workspace cap, wrapping columns, focus continuity and comparison-row thresholds. |

## Existing compositions to reuse

| Area | Candidate visual reuse | Behavior that stays with its owner |
|---|---|---|
| Access, identity and settings | Startup artwork, login fields, terms body, profile header, preference rows, language/appearance controls | Auth method discovery, acceptance, session scope, challenge, photo grants, profile drafts and app-specific navigation |
| Messaging, notices and feedback | Conversation bubbles, composer chrome, unread rows, banners, status and retry presentation | Author identity, poll/paging, recipients, read state, questionnaire targets, retries and dismissal refresh |
| Academic work and scheduling | GradeRecordRow, CalendarWeekStrip, SessionCard, history rows, progress, attendance choices and pupil identity | Grade policy, rank phrases, supplied rosters, time zones, selected class, corrections and official values |
| Payments, reporting and lists | Summary, labeled facts, amount alignment, filters, status and record menu | Authorization, calculation, currency, publication, download and record identity after sorting |
| Navigation and forms | WorkspacePageHeading, picker button, action layout, tabs, editor footer, confirmation body | WorkspaceTabs reads route state. FeatureActionBar depends on Levit and copy. Scoped editors retain lifetime and save guards. Keep these adapters intact. |
| Web workspace | DeskPage, DeskGroup, DeskWorkspace, DeskPanel, DeskSection, DeskDisclosure, DeskTabs and menu controls | Admin FeatureView and Staff shell own scope, routing, grant filtering, scrolling and return behavior. |
| Web collections | DeskSearch and DeskSearchField, DeskCollectionToolbar, filter controls, DeskDataGrid, DeskGridSummary and compact records | AdminGrid and Staff directory keep typed sorting, column budget, search submission versus debounce, continuation, row actions and selection. Preserve DeskCalendar event navigation and query date bounds. |

## Catalog and verification

Reuse [Admin table/calendar fixtures](../../apps/admin/tool/design_gallery.dart), [Staff debug specimens](../../apps/staff/lib/features/design_specimens/design_specimens_page.dart), [shared brand tests](../../packages/edaya_shared/test/brand_rendering_test.dart) and mobile design review fixtures. Mount production widgets with synthetic values, callbacks and deterministic images. Keep the preview independent of live sessions. For each example record the public import, default and alternate states, owning test and one active use. Include waiting, empty, failed, denied, disabled, pending, focused, hovered and pressed states where meaningful.

- **Every visual change** follows [design language](../specs/design-language-spec.md) and [component registry](../specs/shared-components-spec.md). Update both and the current examples with intentional design changes. Test FR/EN, light/dark, system selection, reduced motion, 100% and 200% text, long identifiers, keyboard, screen reader labels and 48 dp mobile targets.
- **Guardian** checks signed-out entry, child/year switch, home, results, fees, conversation dismissal and recovery. **Teacher** checks assignment switch, roster, grade draft, correction, attendance and editor resize. Use each app's offline demo and bilingual journeys plus the isolated Guardian and Teacher suites.
- **Admin** checks login, search, filter drafts, sort, menu targeting, compact records and calendar. **Staff** checks school/year switch, collection return, inspection, dirty dismissal and permissions. Include the [web review matrix](../../apps/admin/design/patterns.md), compact Staff mode, optional Material theme and short windows.
- Run `melos run verify` and the affected [isolated integration journeys](../reference/integration-testing.md). Staff has its own app tests and browser checks. Keep comparison screenshots and evidence separate from normative specifications. Block migration on changed authorization, lost state, double actions, inaccessible controls or unexplained visual drift.
