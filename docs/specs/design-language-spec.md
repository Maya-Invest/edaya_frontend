# Design Language Spec

> **Applies to:** Guardian (`apps/guardian`) and Teacher (`apps/teacher`)
> **Audience:** Implementers and agents  
> **Authority:** This document is normative. Implementations must be cross-checked against it.

This spec defines the visual design language shared by the Guardian family companion and the Teacher Accueil-first shell: brand, color, type, spacing, elevation, cards, and accessibility. Navigation and shell chrome are defined in [Guardian workspace](guardian-v2-workspace-spec.md) and [teacher-shell-spec.md](teacher-shell-spec.md).

Visual tokens follow **EDAYA 1.0.0** (`packages/edaya_shared/design-system/tokens.json`, `AppTheme`, `EdayaColors`, `EdayaTypography`, `EdayaBrandLogo`). The app workspace specifications define navigation and overlays.

> **Archived parts:** The sections on Flutter Web shells and on Admin and Staff Web, and every mention of tab bars, describe the [archived apps](../archived-apps.md). Brand, colour, type, spacing and accessibility rules still apply. Each app's README defines its structure.

---

### Shared web entry

The [static entry page](../../apps/entry/web/index.html) uses the supplied horizontal color wordmark on the light canvas, bundled Poppins for the heading and Inter for the four role links. Keep the role links accessible by keyboard and available for recovery on unknown paths.

### Flutter Web shells

The [app shell](app-shell-spec.md) owns surface choice, frame, focus, navigation, return and state transitions. Use its Admin profile for platform work. The [Staff profile](staff-shell-spec.md) binds only the school workspace and defines its context, navigation, collection and task contracts. Both web apps share the Admin pack. Staff uses its own school and year selector, a single subject per inspection, selectable text for facts and inset dialogs for short edits. Long tasks have a page route. These profiles have no effect on native navigation.

### Admin and Staff Web

Use the [EDAYA Design Pack](../../apps/admin/DESIGN.md) and [Flutter roles](../../packages/edaya_web_design/lib/edaya.dart) for both Flutter Web clients. The [pack index](../../apps/admin/design/README.md) covers publishing and review. Use a 4 unit rhythm with 8 between related controls, 12 inside cells, 16 between heading and body and 24 between sections. DeskPage uses one 24 inset reduced to 16 below a 600 window. Center work up to 1440 and reading pages up to 800. Stack the action when content is under 600 or scaled 14 exceeds 16. Keep the selected organization visible when setup is folded. Use paired status text and fills with localized labels.

For [searchable side menus](../../apps/admin/design/contracts.md#searchable-side-menus), align a fluid search field with destination rows. Give each foldable heading a trailing chevron, a full-width target and an accessible expansion state. Keep the current location visible when folded.

Use the active surface for the workspace and a subtle neutral tint for navigation. In light mode use the supplied color logo. In dark mode use its white variant. Reserve the active palette’s primary color for the current destination, selected tab, main action and data emphasis. Separate sections with fine dividers. Keep the usage summary, delivery history, attention list and invitations on one continuous surface.

Staff Dashboard, Student Profile and School Profile use the [layered workspace](../../apps/admin/design/contracts.md#layered-workspaces). Keep the scroll viewport neutral, group the main summary on a subtle primary tint and reserve the stronger outline for pending work. Use standard panels for independent information groups. Keep directory grids on their existing continuous surface.

Use Poppins at 22 logical pixels for page titles and 16 for section titles. Use Inter at 13 for controls and records and 12 for secondary labels. Allow text to scale. Align the refresh control with the page title. In Admin, group authorized destinations by workspace and operations. Keep preferences, sign out and the operator account at the foot of persistent navigation. The page finder opens from navigation or Cmd/Ctrl K and lists only authorized destinations.

Use the EDAYA adapters for Syncfusion SfDataGrid and SfCalendar as the default Flutter Web table and calendar engines. Keep SfDateRangePicker for query bounds. For event navigation use the [calendar contract](../../apps/admin/design/calendar.md). Calendar presentation alone never grants access to event data.

In Staff, present the school year as [month groups of dated event cards](../../apps/admin/design/calendar.md#staff-calendar-layouts). Center the month and year between fine rules. Place the event type, scope, title and details between the start and end dates. For a class timetable use the shared week grid with the school's time zone, a separate lane for school events and deadlines, and a selected-day agenda.

On [Staff collections](../../apps/admin/design/contracts.md#staff-collection-headers), put the page title in the app bar. In the toolbar align live search, one optional filter control and an icon reset opposite the insight, one optional main action and the three-dot menu. Use the compact Staff control size for inputs and buttons.

On Admin lists, keep primary search, Filters and Columns in the list toolbar. Open secondary filters together in the [Filters popup](../../apps/admin/design/contracts.md#list-filters). Show the applied count on the trigger and provide reset in the popup. Keep the results in place when it opens. The first heading, identity group and count share the first cell’s 12 inset. Place a 28 px avatar at that edge when present, with 8 px before the text. Show applied filters separately from drafts. Allow operators to reset an empty search.

Desktop grid headers are 40 logical pixels high with horizontal rules. Use 52 for standard records and 72 for multiline records at default scale. Resolve density from the declared columns and keep it stable across sorting, column visibility, filtering and loading. Use Inter 12 medium for headers, 13 semibold for the identity, 13 regular for values and 12 regular for supporting text and counts. Leave 4 between paired badges and between an identity and its detail. Show the main record action directly and group secondary actions in a menu bound to that record. Align numeric headings and quantities on their trailing edge. Render direct inspection commands as text actions aligned with their header. Compact records retain labels, result summaries and leading actions.

Group usage counts with the snapshot timestamp. On wide layouts, present notification history beside the linked attention list. On compact layouts, show the attention list before the chart. Only delivery counts follow the delivery period. Keep invitation counts together with their 30-day scope. Suppress unavailable sections and links according to grants.

Sign-in uses a separate branded campus illustration on large screens. Keep it outside the form, clip it to its column and remove it when space is limited. The form scrolls independently and all sign-in steps keep the language and appearance controls available.

Admin uses the shared brand, palette, typography and accessibility rules. Its platform workspace uses a 240-pixel grouped sidebar from 944 logical pixels, a 64-pixel icon rail from 720 through 943 and a drawer below 720. Switch the rail to a drawer if the window height is under 800 pixels. Tables adapt to the available content width and show labelled records on compact screens. Keep operator identity separate from school, academic year and profile context. In the optional Default palette, Material supplies the color scheme and the shared typography and logo remain. Review the [Admin browser captures](../../apps/admin/READINESS.md) in English and French at 390, 768, 1179 and 1440 logical pixels.

On Admin lists, check both the 132 average per visible column and the sum of content minima. Protect long identifiers, translated badges, UTC times and authorized actions. Use labelled records when either check fails or 14 scales above 16. Sort each numeric measure independently with a leading indicator. Apply [infinite loading](../../apps/admin/design/contracts.md#infinite-loading) in both layouts. Keep the loaded count and scroll anchor. Omit paging controls. Use a lookup panel for verified account inspection and omit Actions only for known read-only collections.

When translated tabs no longer fit one line, switch to an accordion with the current section expanded. Stack a complete settings group if any row needs stacking. Stack inspection facts below 480 local width. Editor outlines have a 48 minimum and use 4 before feedback, 12 between field groups and 24 between sections. Pin dialog actions with 12 vertical padding and 8 between buttons. At increased scale follow the [text priority order](../../apps/admin/design/contracts.md#enlarged-text).

Use active theme colors for the chart, its markers and range selections. Display day boundaries in UTC in both languages. A dash denotes unavailable delivery outcomes. Zero denotes a measured count or an empty day.

## 1. Brand character

Guardian is a **family companion** for school life — not a staff data terminal.

| Trait | Expression |
|-------|------------|
| Warm and approachable | Rounded geometry, soft shadows, Poppins headings / Inter UI |
| Action-oriented | Home surfaces what needs attention; CTAs are obvious |
| Trustworthy | Clear official vs provisional labels; calm empty states |
| Child-aware | Student context always visible when content is child-specific |
| Bilingual-ready | French-first copy; short nav labels for 390 px phones |

The supplied outlined EDAYA logos are the wordmark. Never reconstruct `edaya` in UI type.

---

## 2. Palette

### Brand tokens

| Token | Hex | Role |
|-------|-----|------|
| `primary` | `#2563EB` | Actions, active nav, links, avatar fill |
| `primaryLight` | `#60A5FA` | Secondary accents only (not progress track) |
| `accent` | `#FBBF24` | Highlights |
| `background` | `#F0F7FF` | Scaffold / canvas |
| `onBackground` | `#1E293B` | Primary text |
| `primaryContainer` | `#DBEAFE` | Soft primary fill (chips, selected/unread tint base, progress track) |
| `successContainer` | `#F0FDF4` | Green fill for session/category accents where green is intentional |
| `accentContainer` | `#FEF3C7` | Warning / pending fill |
| `errorContainer` | `#FEF2F2` | Error / overdue fill |
| `onErrorContainer` | `#B91C1C` | Text on error fill |
| `onSurfaceVariant` | `#5B6B82` | Secondary / muted text |
| `outlineVariant` | `#E2E8F0` | Dividers and input borders only — never card chrome |
| `surface` | `#FFFFFF` | Card fill |
| `error` | `#B91C1C` | Error icon / emphatic error title |
| `segmentUnselected` | `#EFF6FF` | Unselected segmented-control fill (`surfaceContainerHighest`) |

### Semantic chip tones

Status chips and badges must use this mapping (background / foreground):

| Tone | Background | Foreground |
|------|------------|------------|
| `neutral` | `#F1F5F9` | `#5B6B82` |
| `info` | `#DBEAFE` | `#2563EB` |
| `success` | `#DBEAFE` | `#1E293B` |
| `warning` | `#FEF3C7` | `#92400E` |
| `error` | `#FEF2F2` | `#B91C1C` |

`success` chip fill is primary-container blue (not `successContainer` green). Green `successContainer` is reserved for non-chip accents (for example session category backgrounds) and must not redefine the `success` chip tone without a spec change.

Unread emphasis on list rows uses `primaryContainer` at **35%** opacity. Selected list rows use `primaryContainer` at **55%** opacity.

---

## 3. Typography

Bundled, offline fonts. Logos are artwork, never UI text.

| Role | Family | Usage |
|------|--------|-------|
| Brand | EDAYA outlined logo PNG (`EdayaBrandLogo`) | Splash, bootstrap, login, invite, waiting |
| Display / headline | Poppins (600) | Screen heroes, large numbers, section titles |
| Title / body / label | Inter | UI copy, nav, buttons, lists, numeric data |

| Style | Family | Size (sp) | Weight |
|-------|--------|-----------|--------|
| `displaySmall` | Poppins | 28 | 600 |
| `headlineMedium` | Poppins | 24 | 600 |
| `headlineSmall` | Poppins | 24 | 600 |
| Feature title | Poppins | 18 | 600 |
| `titleLarge` | Poppins | 20 | 600 |
| `titleMedium` | Inter | 16 | 600 |
| `titleSmall` | Inter | 14 | 600 |
| `bodyLarge` | Inter | 16 | 400 |
| `bodyMedium` | Inter | 14 | 400 |
| `bodySmall` | Inter | 12 | 400 |
| `labelLarge` | Inter | 14 | 600 |
| `labelSmall` | Inter | 12 | 500 |

Login canvas and card fills must use the active theme together with its text and control colors. Fixed light surfaces must explicitly use the color logo, including the white startup screen. Logo artwork keeps its requested width even inside a stretched column; clear space must not stretch the artwork. Login copy follows the selected language and advertised sign-in methods.

Minimum logo widths: vertical 88, horizontal 128, symbol 32. Symbol on native splash and Flutter bootstrap; vertical on login, invite, and waiting. Do not place the logo on authenticated hub chrome.

On the native update screen, center the vertical logo and localized heading above a short instruction. Stack the store action, inline failure guidance and Retry inside a scrollable safe area. Pair the error icon with wrapping guidance and announce the failure once. Honor saved appearance, language and enlarged text before sign-in.

Teacher v2's Android launcher pairs the supplied white symbol with the primary-blue background (`#2563EB`), matching its legacy launcher asset. Keep the native splash background white with its color symbol. Android notification small icons use the dedicated monochrome `ic_stat_notification` drawable in both foreground and background notifications; adaptive launcher artwork is not a small notification icon.

---

## 4. Spacing, radii, elevation

### Spacing (4 pt grid)

| Token | Value (dp) | Typical use |
|-------|------------|-------------|
| `xxs` | 4 | Tight gaps inside rows |
| `xs` | 8 | List gap between cards |
| `sm` | 12 | Icon-to-text gap |
| `md` | 16 | Screen gutter, card padding |
| `lg` | 20 | Larger inner padding |
| `xl` | 24 | Section gap |
| `xxl` | 32 | Sparse vertical rhythm |

Normative aliases:

| Alias | Value |
|-------|-------|
| `screenPadding` | 16 |
| `cardPadding` | 16 |
| `sectionGap` | 24 |
| `listGap` | 8 |

### Radii

| Token | Value (dp) | Usage |
|-------|------------|-------|
| `sm` | 12 | Inputs, small wells |
| `md` | 16 | All content cards |
| `lg` | 20 | Sheets / large containers (not default cards) |
| `pill` | 999 | Chips, progress caps, nav indicator |

### Elevation

Borderless cards use soft shadow only — **no stroke**, no `outlineVariant` border around the card.

```
BoxShadow(color: #141E293B, blurRadius: 12, offset: (0, 4))
```

Material elevation on the card itself must be **0**; shadow is applied via decoration.

---

## 5. Card specification (normative)

Guardian surfaces are **borderless** by default. Separation comes from the `#F0F7FF` canvas, white (or tinted) fill, and elevation — not from gray outlines.

| Property | Value | Notes |
|----------|-------|-------|
| Border | None | No `BorderSide` / outline on card chrome |
| Fill | `#FFFFFF` (`surface`) | Optional tint for unread / attention / selected |
| Radius | 16 (`md`) | Default for all content cards |
| Padding | 16 default | Call sites may override (e.g. denser shell chrome cards) |
| Elevation | Soft shadow above | See §4 |
| Gap between cards | 8 | Vertical list spacing |

**Must use borderless cards for:** list rows, fee summary blocks, session tiles, inbox items, student context card, settings groups, login form container, attention rows.

**May keep borders for:** text fields, segmented controls, and dividers **inside** a card — not around the card.

Segmented controls inherit `AppTheme.segmentedButtonTheme`: selected fill `primary` with `onPrimary` label; unselected fill `#EFF6FF` with navy label. The Messages/Avis control is full width and must not show a selected check icon.

**Must not use:** outlined Material `Card` with a stroke as the default content container.

### Progress bar

| Property | Value |
|----------|-------|
| Height | 8 dp |
| Track | `primaryContainer` (`#DBEAFE`) |
| Fill | `primary` (`#2563EB`) |
| Caps | Pill radius |
| Value | Clamped to `[0, 1]` |

---

## 6. Accessibility

| Rule | Requirement |
|------|-------------|
| Touch target | Minimum **48 × 48** dp for interactive controls |
| Contrast | Primary text on white ≥ **4.5:1** |
| Status | Always **icon + label + color** (never color alone) |
| Text scale | See **Text scale** below |
| Motion | See **Reduced motion** below |

### Text scale (200%)

The UI must remain usable when the platform text scale factor is **2.0** (200%).

**Must:**

- Keep primary nav labels short enough that all five FR destinations remain readable without truncation that hides meaning at 200% on a **390** logical-px width.
- Prefer wrapping or ellipsis on secondary lines over overlapping controls.
- Keep touch targets at least 48×48 even when labels grow (do not shrink hit areas to fit larger type).
- Avoid fixed-height text boxes that clip body copy at 200%.

**Must not:**

- Rely on tiny custom font sizes (e.g. 9–10 sp) for essential labels in chrome or primary lists.
- Use layout that assumes single-line nav labels at default scale only.

**Verification:** Manual QA on device/OS large-text settings before release. Automated text-scale pumps are not required for now.

### Page transitions

Full-page Material routes paint the active scaffold background inside the platform transition. Empty space between cards and text moves with the page on push and pop. Modal sheets retain their scrim and the visible workspace behind them.

### Reduced motion

When `MediaQuery.disableAnimations` is **true** (or the platform equivalent for reduced motion):

**Must:**

- Skip or replace non-essential motion (decorative transitions, staggered entrances, looping indicators that are purely ornamental).
- Keep functional feedback that is not animation-dependent (color, icons, text, progress values).

**Must not:**

- Gate critical information exclusively behind an animation that never completes when animations are disabled.
- Introduce custom controllers that ignore `disableAnimations` / reduced-motion flags.

When the app has no custom animations, compliance is vacuous but the rule still applies as soon as motion is added.

**Verification:** Manual QA with the platform reduced-motion / disable-animations setting before release. Automated reduced-motion tests are not required for now.

---

## 7. Font licensing

| Font | Constraint |
|------|------------|
| Inter | Production-safe (SIL OFL); bundled in `edaya_shared` |
| Poppins Semibold | Production-safe (SIL OFL); headings only, never a typed wordmark |
| EDAYA outlined logos | Supplied artwork; PNG derivatives in `edaya_shared/assets/brand/` |

---

## 8. Non-normative

The following must **not** be treated as design-language requirements:

- Historical “before → after” production redesign tables
- Phase / migration narratives that treat a prototype as the source of truth
- Untokenized icon wells (ad-hoc padding 8 + radius 10) and raw Material `Colors.*` or one-off hex fills outside the palette tables above
- Shipping Galak Round Demo (or any personal-use-only display font) in the app binary
- Reconstructing the EDAYA wordmark as UI text (`Text('edaya')`)
- Redefining chip `success` as green `successContainer` without changing §2
- Card radius `lg` (20) as the default for attention or list cards (default remains `md` 16)
- Progress track colored with `primaryLight` instead of `primaryContainer`

## Correction workflow feedback

Use existing detail scaffolds, surface cards, form controls and localized labels for correction workflows. Distinguish saved locally, synchronized, pending review, conflict and decision outcomes. The official value must remain visible while a proposal is pending. Daily attendance and discipline remain class detail workflows; they do not add primary navigation destinations.

## Dark mode and large-text review

Use the active `ColorScheme` for text, icons, highlights, progress, errors and surface fills; use the active scaffold background for page and shell chrome. Fixed brand-blue avatars with white initials and white signature paper are intentional paired-color exceptions. Do not combine light-only fills with dark-mode foregrounds.

Calendar dates use `CalendarWeekStrip`: 48dp minimum targets, full-date screen-reader labels, selected semantics and horizontal scrolling when enlarged text cannot fit seven dates. Week navigation sits above the dates. Guardian date and attendance actions wrap as complete controls. Term toggles retain a 48dp minimum height. At 200% text, navigation grows vertically and uses short labels without losing its tooltip; student and teacher context stack to preserve identity and class/subject information.

Run `EDAYA_DESIGN_REVIEW_THEME=dark dart run edaya_repo:repo maintenance design-review teacher` and the same command for `guardian`. Repeat with `EDAYA_DESIGN_REVIEW_TEXT_SCALE=2` for 200% phone captures. Dark output is under each app's `design-review/dark/`; enlarged captures are in its `large-text/` directory. Fixture captures cover phone, medium and tablet layouts at normal text size. Phone captures record Flutter contrast, 48dp touch-target and accessible-label checks beside each PNG. The script fails on guideline or recorded layout failures by default; generated screenshots alone are not a passing accessibility result.

## Conversation history

Both apps use shared message bubbles: sent right on the blue container, received left on the neutral surface, with corresponding theme foregrounds. Retain author, selectable body and localized timestamp in that order. Direction, position and semantic labels supplement color; no receipt indicators. Follow the component registry's width and large-text contract.

### Report grouping labels

Use Module / Module for result groups, and Coefficient / Coefficient for subject weights. Show an explicit module weight or sum-of-contributing-coefficients label beside the captured module result. Keep an unavailable grade distinct from a numeric zero. Report cards retain their existing shared card and typography treatment.

In teacher v2, attendance choice chips are interactive status selectors. Their selected fill is pastel green for Present, pastel red for Absent and pastel orange for Late, paired with a checkmark, readable text and a neutral outline for unselected choices. Use the corresponding dark-mode tones. Keep 8 dp between choices and a minimum 48 dp touch target.

## Feature header refinement

Feature pages use the existing 20sp section token for page headings and keep the class/pupil picker on the same row. Constrain and ellipsize picker text while preserving full accessible labels and 48dp touch targets. Large accessibility text may use simplified controls or stack when necessary. This is a feature-header variant: both Home pages retain their existing type scale, header, context cards, spacing and layout. The Guardian Presence tile alone is removed when history moves into Agenda.

Feature lists use 16 dp screen gutters and 8 dp between cards. Forms use 12 dp between controls, with 24 dp between distinct sections. Roll-call pupil cards have 8 dp vertical padding and 4 dp between the name and attendance choices.
