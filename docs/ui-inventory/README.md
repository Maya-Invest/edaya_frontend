# EDAYA UI inventory

**Start with [the source map](areas.md) to find a feature and [the extraction plan](extraction-plan.md) to decide what to move.** This working reference inventories the current implementation. The [design language](../specs/design-language-spec.md) and [component registry](../specs/shared-components-spec.md) remain normative.

The strongest first candidate is **SurfaceCard**. Guardian and Teacher have byte-identical definitions with 45 and 26 direct library calls respectively. A shared implementation would cover 71 construction sites while keeping the caller's content, action and tint intact. The next candidates are EmptyState, SectionHeader and AdaptiveContent. Defer the detail scaffolds despite their higher usage because they own different navigation outcomes.

## Coverage

Snapshot on 17 December 2026 from branch `edaya-ui`, with source files matching `161d1762407c8b745ec8c06cf85d995ff950eb01`. The scanner reads working copies of Git-tracked paths. Use the SHA-256 column to identify the exact inputs. All counts describe source, including mocks, debug specimens, abstract types and private implementations.

| Owner | Library Dart files | Widget classes | Test and integration files | What to inspect first |
|---|---:|---:|---:|---|
| [Guardian](areas.md#guardian) | 117 | 111 | 47 | Child and year context, results, fees, agenda, messages, mobile design folder |
| [Teacher](areas.md#teacher) | 109 | 131 | 46 | Assignment, attendance, gradebook, reports, sheets, responsive roster and mobile design folder |
| [Admin](areas.md#admin) | 37 | 19 | 8 | FeaturePage hosts feature-specific State subclasses. Review those and their methods alongside the widgets. |
| [Staff](areas.md#staff) | 384 | 310 | 78 | School shell, layered navigation, directory, profiles, forms, collections and debug specimens |
| [Shared](areas.md#edaya_shared) | 124 | 59 | 50 | Brand, auth, account, demo, academic presentation, common data states, messaging and workspace controls |
| [Web design](areas.md#edaya_web_design) | 9 | 26 | 4 | Desk foundations, surfaces, navigation, search, grid, calendar and Campus illustration |
| [Auth](areas.md#edaya_auth) | 11 | 0 | 5 | Authentication data and session boundary |
| [API client](areas.md#edaya_api_client) | 10 | 0 | 4 | Transport, grants and data boundary. Regenerated ignored bindings are outside the tracked set. |
| **Total** | **801** | **656** | **242** | **34 widget classes have no direct library construction** |

The remaining six Dart files are five tool entry points and one [Admin compatibility export](../../apps/admin/compat/material_ui/lib/material_ui.dart). Two Admin gallery widgets bring the complete non-test ledger to **658**. All **1,049 tracked Dart files** under apps and packages are represented. The supporting ledger adds 994 entries for builders, rendering types and presentation helpers, including 5 from the Admin gallery.

**Entry and non-Dart surfaces.** [Entry](../../apps/entry/web/index.html) is a static French role chooser. It uses a logo, Poppins heading, Inter links, arrow affordances and hover/focus styling. Preserve the four fixed role destinations, invitation and bookmark handoff, path/query/fragment and the unknown-link recovery heading. The [182 resource paths](resources.tsv) cover web hosts, manifests, Android resources, iOS storyboards and asset catalogs, bundled fonts, brand artwork, localization inputs, design manifests and pubspecs. Use the [brand inputs](../../packages/edaya_shared/design-system/README.md) to verify generated outputs. The asset audit records paths and checksums. Visual comparisons remain a migration gate.

## Prioritized opportunities

Direct calls are resolved against each declaration. Counts include calls within other components and debug/mock library files. They measure the size of a change, not runtime frequency.

| Mobile family | Guardian | Teacher | Evidence and decision |
|---|---:|---:|---|
| SurfaceCard | 45 | 26 | Identical. Pilot the passive and interactive forms. |
| EmptyState | 20 | 19 | Identical. Cover optional description and retry action. |
| SectionHeader | 19 | 4 | Identical. Preserve title expansion and action semantics. |
| AdaptiveContent | 14 | 8 | Identical. Its default 840 cap comes from token-equivalent breakpoint files. Keep the opt-out. |
| ListRow | 14 | 16 | Share after testing the Guardian stacking option and tint precedence. |
| PersonAvatar wrapper | 7 | 11 | Identical. Reuse the [shared loader](../../packages/edaya_shared/lib/src/ui/person_avatar.dart) behind a presentation boundary. |
| StatusChip | 13 | 2 | Identical files with different info-tone dependencies. Compare [Guardian](../../apps/guardian/lib/design/colors.dart) and [Teacher](../../apps/teacher/lib/design/colors.dart). |
| SummaryMetric / PrototypeProgressBar | 16 / 5 | 0 / 0 | Both pairs are identical. Verify ownership before adding one-sided controls to a public library. |
| AttentionCard | 0 | 0 | Identical. Defer pending a caller or an explicit reuse need. |
| AcademicYearPicker / StudentContextCard / ListDetailHost | 0 each | 0 each | Variants. Check exports, existing tests and indirect usage before any removal. |
| PrototypeDetailScaffold | 31 | 32 | Share only proven visual slots after navigation characterization. |

**Beyond the design folders.** The two private login wrappers use the same vertical logo and card. [Guardian](../../apps/guardian/lib/features/login/login_page.dart#L87) uses a 400 cap and body label. [Teacher](../../apps/teacher/lib/features/login/login_page.dart#L143) uses 420, stretched content and a centered title. Compare both before unifying the frame. The [Guardian week selector](../../apps/guardian/lib/features/calendar/calendar_page.dart#L248) and [Teacher week selector](../../apps/teacher/lib/features/calendar/calendar_page.dart#L251) already share CalendarWeekStrip. Keep controller-based week changes and Teacher's selected-day callbacks distinct.

**Web leverage.** DeskGroup has 317 direct calls, DeskCollectionToolbar 93, DeskPage 88 and DeskPanel 76. Keep these owners and review their shared defaults first. Admin's six design files forward the web library. Admin also aliases Panel to DeskPanel and uses functional helpers such as choice, recordFact and problem. StaffScrollPage (51), StaffDialog (44) and StaffLayers (29) are concentrated in Staff. Keep focus exclusion, grant decisions, resizing and dismissal local.

**Material controls.** Across library files there are 353 unnamed TextButton, 183 unnamed FilledButton, 133 TextField, 214 InputDecoration and 64 DropdownButtonFormField constructors. Named variants are separate rows. Staff accounts for 137 InputDecoration calls, making its forms a useful starting point for a controlled comparison. Inspect defaults, label behavior, error layout and callbacks first. A high count alone does not justify a wrapper.

## How to use the evidence

| File | Contents and usage |
|---|---|
| [areas.md](areas.md) | Browse by app, feature and package. Follow a declaration to source. Empty cells can represent helper-only or forwarding modules. |
| [widgets.tsv](widgets.tsv) | One row per library/tool Widget subclass with direct base, constructor parameters, proposed disposition, direct library count, consumers, test and tool counts. Filter by `path#Class` to disambiguate private names and wrappers. |
| [calls.tsv](calls.tsv) | Join on definition. Each row gives a caller file and every one-based line of construction, including tests. Repeated lines represent separate calls. |
| [builders.tsv](builders.tsv) | Find State classes, painters, data sources and functions, methods or getters with widget or selected presentation return types. `<class>` identifies a supporting type. A dash means no enclosing class. |
| [framework.tsv](framework.tsv) and [locations](framework-calls.tsv) | Count external widgets and selected styling constructors by name and owner. Follow each constructor to its file and lines. Includes Flutter, Levit and third-party controls. |
| [patterns.tsv](patterns.tsv) | Review selected method invocations including show methods, theme lookups, route operations, styleFrom and withValues. These are leads selected by name. |
| [duplicates.tsv](duplicates.tsv) | 18 byte-identical library file groups, 3 additional token matches ignoring comments/formatting and 71 repeated widget or supporting class names. Only 8 exact pairs are in the mobile components folders. Non-UI file matches are retained for accountability. |
| [files.tsv](files.tsv) | Denominator for coverage, including files with zero widgets. Lists hashes, class names, indexed declaration counts, widget construction counts and URI directives. Test declarations are excluded from the component count. |
| [resources.tsv](resources.tsv) | Non-Dart paths and hashes. Entry has four files. |

Example walkthrough. Search for `surface_card.dart#SurfaceCard` in the widget ledger, filter the calls table by the same key, then inspect its callers in the source map. Follow spacing and color dependencies through the files table. Compare both apps before accepting a shared default. Repeat with the shared and two app-local `PersonAvatar` definitions separately.

## Refresh and limits

Run from the repository root with the workspace SDK and dependencies resolved. The scanner uses the analyzer and crypto versions from the workspace lockfile. No runtime dependency is introduced.

```sh
dart --packages=.dart_tool/package_config.json docs/ui-inventory/scan.dart
dart --packages=.dart_tool/package_config.json docs/ui-inventory/scan.dart --check
```

The first command rewrites the TSV files and source map. The second compares them without writing. Review the narrative counts and decisions manually after regeneration. Tables are UTF-8, tab-delimited with a header and literal quotes. Paths are relative to the workspace. Add new source paths to Git before refreshing. Test-only widget classes, ignored build outputs, vendored dependencies and tooling outside apps/packages are outside the component ledger.

The analyzer resolves inherited Widget types, aliases and explicit constructor expressions. Counts exclude inherited use, constructor tear-offs, callback execution, runtime branches and indirect rendering. For example, Staff DirectoryPage has subclasses despite zero direct constructions. Test calls indicate direct instantiation only. Helpers and selected style operations are indexed by type or method name. Anonymous closures are represented through their calls. Same names and identical bytes cannot establish semantic or visual equivalence. This baseline does not certify route reachability, runtime accessibility or rendered parity. Those checks belong to the migration gates.
