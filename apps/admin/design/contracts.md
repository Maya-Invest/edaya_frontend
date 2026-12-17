# Component contracts

## Implementation defaults

Use Syncfusion for event calendars, date ranges and comparison tables in Flutter Web. Use the workspace copy of version 35.2.12, existing Material bridge, localization delegates and EDAYA theme. Keep vendor classes behind presentation adapters. Choose the recipe by user task first.

| Task | Default | Boundary |
| --- | --- | --- |
| Browse comparable entities | DeskDataGrid on SfDataGrid | AdminGrid presents authorized rows, typed sorting and column choices. The feature owns infinite loading. |
| Inspect one entity per line | Labelled record list | Preserve the same data and actions when the grid no longer fits. |
| Browse dated events | DeskCalendar on SfCalendar | The caller supplies dates, occurrences, zone, translations and callbacks. |
| Select filter bounds | DateRangeDialog on SfDateRangePicker | The caller owns drafts, query submission and UTC boundaries. |
| View trends | DeliveryChart on SfCartesianChart | Keep the reporting period, series labels and daily text equivalent. |
| Search or refine a Staff collection | DeskCollectionToolbar with a single select, DeskQuickFilter or DeskFilterMenu | The feature owns the query, authorized choices, active count and commands. |
| Find a destination in a long menu | DeskMenuSearch and DeskMenuHeading | The workspace owns authorized groups, query, focus, fold preferences and navigation. |
| Enter a single value | Themed Material fields | Use existing validation, input types and submission workflow. |

The named widgets above exist today. The contracts below also describe patterns to follow when a feature needs a new drawer, multi-step task, picker, timetable editor or batch operation. They do not enable permissions or new backend commands.

## Searchable side menus

Place DeskMenuSearch between the workspace identity and the scrollable links. Use the menu’s available width with 12 px insets and a stable 48 px field. Keep the clear action inside its trailing edge. Hide the shortcut hint and decorative icon before they compete with enlarged text. Give an icon rail a named search action that opens a temporary expanded menu. Keep the content edge fixed. Allow the entire menu to scroll when the keyboard leaves too little height.

Use one controlled DeskMenuHeading per group. Align its text with the leading edge of row icons. Allow wrapping and expose expansion to assistive technology. Use a 40 px minimum on desktop and 48 px in a drawer. Rotate the chevron in 150 ms, immediately under reduced motion. Remove hidden rows from focus order. Show the active destination once in the folded heading. While filtering, show static section names above matching links. Keep the previous folds for clearing search.

## Alignment and density

Think in three horizontal edges. The page edge aligns heading, tabs, toolbar, table outline and section rules. The cell edge is 12 inside the table, shared by the first column header, the identity group and the count. A 28 px avatar starts at this edge. Leave 8 px before the identity text and align its supporting line to that text. Omit the gap when there is no avatar. Compact records reuse their local leading edge for the avatar and count. The control edge is the visible painted outline or filled face. Hit padding may extend outside that face without overlapping another target.

| Element | Geometry at normal scale | When space runs out |
| --- | --- | --- |
| List toolbar | Primary search at 256 with a 48 outline. Keep 8 between related controls. Align Filters and Columns on the search centerline. | Allow search to use the full line. Keep the popup in the viewport and let its contents scroll vertically. |
| External labels | Inter 12, 6 above a field with a 48 minimum. A paired submit face matches the field. | Align the bottoms of the controls. When wrapping, keep the label with its field. |
| Toolbar actions | 36 minimum face inside a padded 48 target. Center trailing tools on the first control line. | Leave the trailing utility reachable. Wrap the related cluster before clipping a label. |
| Horizontal rows | 40 heading, 52 record, 72 detailed record. Inset 12 on either side. | Switch to labels when the column budget fails or text grows. |
| Actions and count | Align the heading with its action labels. Count starts at the first cell inset, 12 below the rule. | Narrow record lists may reduce the inset. Change cells and count together. |
| Reading and editing | 800 reading measure. 512 single form. 16 inside a panel and 12 between facts. | If one pair needs to stack, stack the whole group. Keep dialog actions pinned. |

Measure the input border rectangle, including top and bottom, after fonts load. Exclude helper text and the outer form wrapper. Permit at most one logical pixel of rounding. Compare the empty, focused, filled, disabled and validation states. If inline errors increase a field group’s height, align the controls to the field row and put messages in a separate row.

## Controls and command states

- **Primary.** Name the outcome with a verb. Use the filled style once per task. Preserve the label width when showing progress. Disable duplicate submissions and announce the result.
- **Secondary.** Use outlined for a nearby view change and text for a low-emphasis row action. Use a 1 unit divider as decoration. A boundary needed to recognize input or state uses the stronger input role.
- **Icon.** Use 18 icons, 8 between icon and label, a visible focus indicator and a localized accessible name including the record when ambiguous. Use the same action order at each width. Avoid a tooltip as the only explanation.
- **State.** Hover uses subtle primary ink on the surface. Keyboard focus uses a visible 2 unit ring or field outline. Press uses Material feedback. Selected uses selected fill and ink plus programmatic state. Disabled retains its reason nearby. Hide unavailable grants entirely. Destructive uses the danger role and a verb specific to the affected item.
- **Tabs, segments and chips.** Tabs change the active content location and reflect a durable URL key. Segments change one view. A choice chip selects one of several values. A filter chip toggles independent inclusion. A status label is read-only. Keep segments together when wrapping and bring the chosen option into view.
- **Checkbox, radio and switch.** Checkbox supports independent and mixed selection. A radio group has one legend and one current value. A switch expresses an immediate reversible setting. Use a checkbox inside a form whose changes wait for Save. Show pending and rollback if an immediate write fails.

### Responsive sections

Use DeskTabs while the full set of authorized destinations, gaps and hit targets fits on one line at the actual text scale. When it fails, use a vertical accordion with exactly the selected section expanded. Replace the entire tab strip. Never wrap the tabs or replace them with a dropdown. A single destination needs no switcher.

Each header spans the content frame, with at least a 48 px target, a leading label and a trailing chevron. Allow long labels to wrap inside the header. Use a thin divider between sections. Show the panel directly below its header. Opening a sibling closes the previous one. Keep the current header open on repeated activation so the URL always identifies a visible panel.

Use a heading with a keyboard-focusable button. Expose expanded state, the associated panel and the selected section name. Enter or Space opens a section. Keep collapsed contents out of the focus order. Preserve existing destination and draft policies. Restore the selected section on Back, reload and resize. A layout change alone must preserve scroll, focus, query and results without a new request. Reuse the same content and controls in both modes.

### Enlarged text

At every scale, protect visible labels, entered values, errors, actions and the language switch. As available width decreases, remove only redundant cues in this order.

1. Hide the shortcut hint and keep Cmd/Ctrl K working.
2. Remove decorative or repeated icons. Preserve icons that are the only control.
3. Hide EN or FR only when English or Français is already visible.
4. Omit placeholder text that repeats a persistent label. Move unique format or search help into visible supporting text.

Wrap, grow or stack before clipping essential text. Keep working keyboard and pointer paths. Check Find a page and Trouver une page, Email address and Adresse courriel, and the full language names at 200% text.

## Fields and validation

Use a 48 px minimum painted outline at normal scale for editor fields, including text, select, search, dates and sign-in. Grow for larger text. Leave 12 px between field groups and 24 px between sections. Place help or validation 4 px below the outline, aligned to the field text. Replace help with actionable errors and keep needed format information visible.

Pin the title and action row of an editor dialog around an independently scrollable body. Use a fine divider, 12 px vertical padding, matching horizontal content insets and 8 px between actions. Keep Cancel before the commit verb. Wrap translated actions in order instead of clipping them. Keep the submit action in place and announce progress while saving. For example, show Annuler and Créer, then Création en cours… while pending. Keep sign-in actions in the page flow.

- Identify the field with persistent text. Hints show a format or example. Pair a field with its required or optional status, units and associated inline error. Keep labels visible after typing. Use the complete translated label in semantics.
- Match input type to meaning. Human codes are text and retain leading zeroes. Money and marks preserve exact decimals and currency or scale. Dates distinguish civil days from instants. Provide explicit format help and permit keyboard entry and paste.
- For a select, keep the committed choice visible. Expose the selected state in the menu, retain keyboard focus after close and render the full value in a readable alternative if shortened. A searchable picker shows identity and disambiguating context. It must support loading, no match, retry and deliberate confirmation for assignments.
- Validate on submission and on correction of previously invalid values. Keep server errors attached to their fields. Summarize cross-field failures above the first group and focus the first invalid control. Preserve all other edits. Avoid firing writes from validation.
- For file intake, show supported type and size, selected filename, validation, replace/remove, progress and a clear retry. For previews keep provenance and version visible. Separate a local choice, upload, association and issued document in the copy.

## Collection behavior

### Staff collection headers

The app bar owns the main page title. Give each independent list, grid or related collection one DeskCollectionToolbar. Use a local heading only when needed to identify a tab, record or subcollection. Omit unavailable slots and empty menus. Keep the same toolbar in the empty state so a user can recover from a search with no matches.

Start with live search where supported. Keep its leading icon and Enter shortcut. Omit a trailing submit button. Offer at most one secondary filter control. A single criterion can use a select or a DeskQuickFilter toggle. Put multiple criteria inside one anchored DeskFilterMenu labelled Filter (Filtrer). Use DeskFilterChoice for named options and DeskFilterPanel for ranges or more complex inputs. Count applied non-default criteria, excluding search, sort and workspace context. Show a separate reset icon with a localized tooltip only when the filters can be reset. Preserve search and scope. Escape dismisses the topmost popup.

Align a single live insight, at most one primary action and a three-dot menu to the trailing edge, in that order. Combine secondary page actions with supported collection commands such as refresh, columns, sort, view, selection and export. Exclude filters and filter reset from that menu. Keep contextual row and selection actions with their targets. On small screens let the controls and insight wrap while keeping the primary action and menu together. Use the Staff compact theme with 40 px minimum input and button faces, 48 px button targets and room to grow at larger text sizes.

For a collection inside a tab or a record, supply the optional `heading` only when it identifies a distinct section. Put counts or progress in `summary`. A collapsible history uses `expanded` and `onToggle` together, with the feature controller owning the state. The toggle stays on the leading edge and announces its expanded state. Preserve the enclosing record title. Keep a thread and its composer together as a conversation.

### List filters

For Admin lists, keep primary search in the toolbar. Place all secondary criteria in a single popup anchored to the Filters button. Opening it leaves the table in place. Keep Columns independent. For example, Integrations keeps client search visible and places the school lookup in the popup. Schools keeps name search visible and places School access in the popup.

Show the number of applied criteria on the trigger when nonzero. Include the count in its accessible name. Exclude search text, defaults and unsubmitted edits. Count a date range once. Reset filters clears secondary criteria and preserves the search. Respect the collection’s submission policy. Escape closes the topmost popup without committing drafts and returns focus to its trigger. Keep every field reachable by keyboard and inside the viewport at increased text sizes.

A list header owns its heading, meaningful result count, search, filter summary and authorized commands. Keep the query policy explicit per collection. Admin’s school search commits on Enter or its arrow. School access applies immediately. The operations filter panel and date bounds stay draft until Filter. For future immediate-facet collections use one panel, a count of active facets and a 250 ms search delay with immediate Enter and clear. Never mix immediate controls with an unexplained Apply action.

### Table sizing and sorting

All directories use the same square grid, one-pixel horizontal dividers and a navigation-colored header. Use Inter throughout. Align every header and value to the same 12 px cell inset. Center content vertically. Keep a 40 px header and a 12 px gap above the count. In compact records, remove the extra horizontal inset and retain identity emphasis, field labels and authorized actions.

| Element | Size and weight | Placement |
| --- | --- | --- |
| Column heading | 12 medium | Muted, 16 px sort marker, 4 px label gap |
| Primary identity | 13 semibold | Leading, with or without a portrait |
| Supporting text | 12 regular | Muted, 4 below the identity |
| Value | 13 regular | Leading for text, trailing with tabular figures for numbers |
| Status | 12 medium | Leading, 8 by 4 padding, 4 between stacked badges |
| Inspection | 13 medium | Leading under Actions, 48 px target |
| Result count | 12 regular | Muted, aligned with the identity group |

Choose one density for each directory from its declared roles. Use 52 for standard rows and 72 whenever a column requires supporting text, paired badges, a stacked timestamp or a status with expiry. A short value, an empty detail or a hidden column never changes density. At default scale the current Flutter minima include both insets and space for the sort marker.

| DeskField | Minimum width | Example |
| --- | --- | --- |
| identity / person / detail | 160 / 212 / 170 | Recipient, operator, school with city |
| text / identifier | 116 / 182 | City, long school reference |
| status / pairedStatus / timedStatus | 116 / 176 / 148 | Access, status and priority, approval with expiry |
| timestamp / number | 124 / 128 | UTC date and time, attempts |
| actions | 128 | View and overflow menu |

Use the actual width inside the page gutters. Require both the 132 px average per visible column and the sum of the per-column minima. Include the action column in both calculations only when present. Measure translated headers with sort indicators, the 12 px cell insets and representative long values. Use stable widths for a given layout, locale and text scale. Avoid resizing columns as new batches arrive. Fall back to labelled records when either width check fails or when 14 px text scales above 16 px.

For example, a 951 px window with a 240 px sidebar and two 24 px gutters leaves 663 px. For Support, 177 for the case, 182 for the school, 176 for status and 128 for actions fit the example. Check school-ci-abidjan-plateau-2026-000874 and En attente de l’école with Urgente. Allow two lines for an ID and two vertically arranged badges in a 72 px row. Split a timestamp at the UTC time, keeping time and zone together. If a value still needs shortening, expose the complete value by keyboard and touch and preserve the distinguishing part of the identifier.

Give each numeric measure its own typed sort, including Requests and Failures. Align digits and headings to the trailing edge with the indicator before the label. Reserve the indicator space to prevent a shift. Always show the active direction. For an unsorted column show the neutral indicator on touch, and on hover or keyboard focus with a pointer. Announce the measure, direction and scope. In compact records keep independent labels for both values.

- Keep identity mandatory and stable. Place one supporting line below the name. For a person, preserve the original spelling, use a supplied portrait or fallback initials and keep the contextual role distinct from lifecycle state. Preserve text selection without triggering the row.
- Use typed sort keys for instants, decimals and status. Show current direction and announce its scope. Prefer sorting the complete query. For local sorting, sort the entire loaded set on every append, preserve the visible anchor and label the scope “Loaded records only” while more remain. Both the row and its overflow menu must keep the original ID after sorting or column changes.
- Reserve the utility area before dividing space among data columns. Admin freezes the identity and reserves 128 for actions when present. For a selection-first workspace, define a dedicated pinned utility column instead. Never hide the only inspection path. Keep numeric headers and quantities end-aligned, dates above time and zone, status in a single semantic pair.
- Restore column keys only after checking authorization and available fields. Ignore obsolete preferences. A reset returns to the approved default. Keep column preferences separate from filter state.
- Use single inspection and bulk selection as independent states. The checkbox or menu never opens the row. Name the scope of Select all. For partial data distinguish loaded records from all matches. On a filter or scope change clear incompatible selection. Show selection count, eligible actions, clear and exit. Confirm the final target set before irreversible writes.

### Infinite loading

Always append automatically as the scroll position approaches the end of a collection. Apply this to data grids, compact records, nested directories and search suggestions. Keep one scroll owner per list. User-facing page numbers, Previous, Next and a required Load more button are excluded. Transport offsets and cursors belong to the data owner.

- Start with one batch. If it does not fill the viewport, continue until the list scrolls or the source is exhausted. For a complete response such as Operators, render the records once and stop.
- Permit one append at a time per query. Bind results to the current actor, scope, search, filters and sort. Deduplicate on stable identity, preserve the visible record and focus, and discard stale responses. Stop on exhaustion. Halt repeated continuations or a non-advancing batch without entering a retry loop.
- For Notifications follow nextOffset exactly and stop when absent. For offset lists honor a supplied total. Otherwise continue after a full batch and stop on a short or empty batch. Organizations fetches 26 to display 25. Carry the extra record into the next batch or fetch it again at offset + 25, never skip or count it twice.
- Keep a count at the first cell inset, such as “50 of 134 loaded” or “50 loaded” when the total is unknown. Announce loading, failure and completion politely. On failure keep all rows and show an inline Retry for that same batch. At the end show the final count once. Use a dedicated empty state for zero results.
- Support keyboard scrolling, a reachable path past the results and focus restoration after inspection. Automatic loading must never move focus. Reset the continuation on a new query or server sort. Returning from a detail restores the query and the record position without adding browser history for every batch.

### Lookup and read-only results

Use a bounded lookup panel when the initial task is to identify one account. State the scope, required verified identifier and authorized action. Show the lookup outcome in context. Avoid an empty directory before a search. Preserve verification, grants and inspection behavior.

Omit Actions and its width budget only when the complete list is known to have no permitted commands, including inspection. Keep the column stable when grants are mixed or future batches are unknown. Leave individual unauthorized cells empty without placeholder menus. Use the same grants in compact records.

## Context, inspection and overlays

The persistent shell exposes only authorized locations. A context selector shows the committed scope until an explicit switch succeeds. Guard dirty work, invalidate stale requests and refresh permissions. A local term or class filter must not silently change the entire workspace. The platform operator shell remains independent.

Use one inspection surface at a time. For a record drawer, use half the window from 1024 and full width below. Use the [app shell](../../../docs/specs/app-shell-spec.md) to resolve focus ownership, the previous record and the return destination. Its header contains identity, state, contextual Back, Close and at most two direct safe actions. Put secondary commands in overflow. Related records replace the current inspection with a reversible path. Restore scroll, active tab, source query and focus on return.

### Facts and preferences

Choose one layout for every row in the same semantic group, such as Preferences or an inspection section. When one pair needs to stack, place every value below its label in that group, including the rows before it. Separate panels make this choice independently.

For inspection facts, stack below 480 px of local width. From 480 px, pair only if the entire group fits. Settings may keep short trailing values at smaller widths. Measure each label and complete value or trigger at the current text scale with a 16 px minimum gap and intact hit targets. Include the longest translated choice. If any pair cannot fit on one line, stack the group. Leave 4 px from label to value and 12 px between stacked pairs. Re-evaluate on width, locale and text scale changes.

### Inspection and dialogs

A missing value, an unavailable resource and a restricted field require distinct treatment. Keep history ordered with actual time and actor. Align original and proposed values on the same baseline, then stack at narrow widths with explicit labels.

Use a bounded dialog for a single edit or confirmation. Start with 512 and permit up to 768 for a justified multi-column form. Cap width to the available viewport with safe margins. Scroll the body, keep the title and final actions reachable, trap focus and support Escape when dismissal is safe. Restore focus on return. A destructive dialog identifies the scope, consequence, affected count when known and reason when required. Use an explicit confirm verb. For long or multi-record work use a workspace with its own URL, progress, actions and return destination.

## Complex workspaces

### Roster, attendance and marks
Keep person identity and current group visible while navigating across values. Include date or period, scale, mode and working status. In a multi-cell editor preserve arrow-key navigation, a clear edit mode, Escape to abandon a cell draft and a keyboard alternative to pointer gestures. A blank, absent, exempt, zero and ungraded value are different. Identify locked cells and why. Keep totals and pending changes separate from persisted values.

### Messages, reviews and audit
Show title, actor, date and a readable status. Unread needs a text or semantic equivalent. Keep full message context when replying or resolving. For a correction show before, proposed value, reason, evidence and consequences. Separate review permission from edit permission. For activity logs distinguish actor, subject, outcome and timestamp, with technical facts under disclosure. Never expose secrets in diagnostics.

### Finance, documents and import
Always show currency, sign, effective date, authoritative status and stable reference. Align decimal quantities. A confirmation repeats the amount and subject. A successful payment opens a durable receipt. A refresh failure after a confirmed write explains which part succeeded. Never use a retry that repeats the payment.

For generation and import show source, preview, conflicts, row-level errors and the committed result separately. Keep valid rows available during correction. Show accepted, skipped and failed counts with the same scope. Give templates, downloads, retries and voiding separate eligibility rules. Preserve exact identifiers and avoid supporting a destructive operation solely through an icon.

## Verification matrix

Use the page review form alongside these contracts. Test a full operator, a restricted operator, a read-only state and an unavailable capability. Test empty and populated pages, failures on initial load and append, a stale response after scope change, invalid input, pending work, conflict, success followed by a refresh error and dismissal with a draft. Use both languages, long realistic names, keyboard-only traversal, 200% text, reduced motion and actual browser zoom. Inspect the rendered output at both sides of every local breakpoint. Record which conditions were exercised.

## Layered workspaces

Use one DeskWorkspace around the scroll viewport on Staff Dashboard, Student Profile and School Profile. Resolve the canvas, fills and outlines from the active color scheme in both themes. Preserve the default surface elsewhere.

- Use one summary panel for the dashboard metrics, student portrait and status with local navigation, or school identity.
- Use an emphasis section for Needs attention when there are actions. Keep the heading visible independently of its color.
- Use standard panels for independent groups. Use inset for secondary content and flat for a group that inherits its surrounding surface without extra padding. Keep ordinary panels at zero elevation.
- Use DeskSection for a text heading with optional navigation. When the heading opens a destination, keep its chevron and the full heading target. Preserve independent row actions and custom edit controls. Allow headings to wrap at narrow widths.
