# Page recipes and review

## Start with the task

Choose the surface in the [app shell](../../../docs/specs/app-shell-spec.md) before selecting controls. Keep an ordinary row command in its menu. Use inspection for additional facts and related data. Distinguish a single-save editor from a resumable task.

Write one sentence naming the actor, the scope, the decision and the evidence of success. For example, an operator checking a school’s onboarding needs the organization, school name, access and onboarding result together before opening its record. Choose a recipe below. Match an existing route before creating a new layout.

- Name the route, its stable identity key, grants, data owner, translated title and primary task.
- List the URL keys for section, query, filters and selection, plus the scroll anchor. State what survives close, Back, reload and account change.
- Sketch the reading order at 320 and 1440. Mark the first content edge, the end of every control group and the control that wraps first.
- Specify the longest realistic French and English values, unavailable fields, failure recovery, keyboard path and reduced-motion behavior.
- Record any exception with its reason, affected widths, test and removal condition. Promote repeated exceptions to a reviewed component.

## Finding a workspace page

Follow the [Staff example](../../staff/lib/app_shell/widgets/navigation.dart) for a menu with many destinations. Pass the workspace controller’s text and focus handles into DeskMenuSearch. Bind its clear action only while there is text. Render the filtered groups in order and pass each section’s own expansion state to DeskMenuHeading. Set onToggle to null for a static search result heading. Check a match inside a folded group, a withheld grant, a clear and a return to the same page. Repeat from the icon rail and the mobile drawer.

## Overview and reporting

Start with the snapshot and its timestamp. Put counts on one horizontal run where space permits. Align numeric baselines and label each measure. Group information by reporting period. Never let the delivery selector imply a change to the entire overview. Keep the invitation total scoped to its 30 days.

Show delivery history beside attention items at adequate content width. Stack actionable items first on narrow layouts. Use the same UTC bounds for a point, a daily link and the destination filter. Leave a gap for unavailable outcomes. Draw measured zero at the baseline. Pair a series with a marker and label. Include daily figures for keyboard and non-visual access. Omit links and sections the actor cannot use.

## Staff collection

See the [Staff specimen](../../staff/lib/features/design_specimens/sample_collection.dart) and [Students toolbar](../../staff/lib/common/directory/directory_toolbar.dart). Put the title in the app bar. In DeskCollectionToolbar pair live search with one Filter button for status, class and pending portraits. Check that the reset icon appears after a change and preserves search. Place the count, Add student and the three-dot menu on the right. Check that the menu includes table and list commands and excludes filters. Repeat at narrow width and enlarged text.

For an embedded collection, see [student placement history](../../staff/lib/features/students/profile/student_profile_page.dart) and [delivery attempts](../../staff/lib/features/notification_log/delivery_page.dart). Use the toolbar heading to name a subsection and the trailing summary to report its count. Check that expanding one channel leaves other channels unchanged. Keep record actions attached to the row that owns them.

## Admin directory or activity list

Use FeatureView for route state and its existing scroll frame. The order is DeskPage, optional sections, active scope, controls, applied filters, results and loading status. Use DeskTabs while the translated row fits and the [single-open accordion](contracts.md#responsive-sections) otherwise. On Settings and School Activities expand the current section in place and keep its existing URL key. Put an action on the heading only when it applies to that scope. Keep organization management inside DeskDisclosure on Schools. Never hide a selected organization in a collapsed panel.

Use DeskSearch for explicit submission and identify the entity in the label. Key a new field to the committed query if navigation replaces the draft. Put secondary criteria in the [Filters popup](contracts.md#list-filters). Keep date and filter drafts separate until applied. Reset the loaded set and continuation on a new query. Keep column selection on the control line. When controls wrap, preserve their left edge, order and 8 gap. At a narrow width retain a labelled path to every filter.

Use AdminGrid for comparable rows. Align the identity heading and record count to the leading edge of the group, including its avatar when present. Align other text headings with their values. Put the human identity first, disambiguation below it and right-align numeric measures. Give Requests and Failures independent sort controls. Use typed sort keys and a deterministic identity for tie breaking. Freeze the identity and reserve 128 for actions when present. Omit the column for collections known to be entirely read-only. Keep it for mixed permissions and unknown future batches. Use the same record object for View and its menu after sorting. Identify sorting of partial results. Keep status labels separate from commands.

Declare column roles on the directory once. Use DeskGridLayout.fits for the compact switch, DeskDataGrid.directory for the sortable table and DeskGridSummary for both counts. Calculate layout from the actual box. A 951 window with a 240 sidebar and two 24 insets leaves 663. Five columns need at least 660. Also check the sum of the [content minima](contracts.md#table-sizing-and-sorting). The six-column Integrations view needs at least 792 and must become labelled records here. At 200% text always use records. Keep names, labels, selection and commands together. Never require horizontal scrolling to discover the only action. Test column changes, long text, removal of the last record and zero results.

Use [infinite loading](contracts.md#infinite-loading) on every collection. Follow the supplied continuation automatically. Keep rows and focus during append and retry. Preserve the scroll anchor on return from inspection. Prevent requests after exhaustion. Keep the same loading behavior in compact records.

For a [lookup-only task](contracts.md#lookup-and-read-only-results) such as platform accounts, start with the scope, the verified identifier required and one inspection action. Show the result or recovery in context.

## Detail and editor

Keep account and settings content within the reading measure. Group facts by task. Apply [one layout per group](contracts.md#facts-and-preferences). When any row stacks, stack all rows in the group. Keep the 480 threshold for inspection facts. Use a 16 section heading, a short description only when useful and a clear edit affordance. Use a panel for a self-contained edit or independent task. Keep identifiers, values and units selectable where useful. Wrap names before truncating context. Give clipped technical identifiers a complete accessible alternative.

Show the affected identity in the title or immediately below. Use one logical form group per section, a 512 measure for a single column, a 48 minimum outline, 4 before help or errors, 12 gaps between fields and 24 between sections. Keep units, required state and help close to fields. Use persistent labels, native keyboard types and logical traversal. Keep errors in the layout so they push the next field down. Validate on submit and guide focus to the first error. Preserve valid values and server feedback.

Pin the dialog title and action row around a scrollable body. Separate the action row with a divider. Give it 12 vertical padding and 8 between actions. Place cancel before the explicit commit verb. Explain irreversible effects and name the subject before asking for confirmation. Keep pending writes single-flight. Protect dirty drafts on close and navigation. On conflict retain the draft, explain the revision change and offer a deliberate reload where supported. Never silently replay a mutation. After success show the resulting identity or changed fact and return focus to the invoking control or its nearest surviving neighbour.

## Sign-in and utility screens

Keep a single readable column and a visible path to language and appearance controls at every step. Allow keyboard submission, password managers, paste and independently scrolling content. Wide sign-in may show the supplied campus illustration outside the form. Keep sign-in actions in the page flow. Follow the [text priority order](contracts.md#enlarged-text) for the finder, sign-in and preferences. Keep decorative artwork out of semantics. Avoid duplicating the wordmark inside signed-in pages.

## States and copy

- **Loading.** Reserve the title, scope and controls. Show one labelled progress indicator in the changing region. Keep valid same-context rows on refresh only when safe. Clear old data on actor or scope change.
- **First use.** Name what will appear and offer the authorized creation action. An operator without creation rights needs an explanation they can act on.
- **No matches.** Preserve the applied filter and offer a reset. Use DeskEmpty with a specific label such as “No schools match” or “Aucune école trouvée”.
- **Unavailable.** Use an em dash with accessible meaning. Distinguish unknown, an empty list and a measured zero.
- **Failure.** State what failed and what is safe to retry. “Couldn’t load schools. Try again.” and “Impossible de charger les écoles. Réessayer.” Keep request details and personal data out of error text.
- **Restricted.** Hide unauthorized actions. For a permitted action blocked by a record state, show the reason near the disabled control. Keep restricted records out of finders, counts and fallback UIs.
- **Saving and saved.** Keep the action in place while pending. Announce its outcome without stealing focus. For long-running operations show the authoritative status and a safe return path.
- **Conflict or expired session.** Preserve only drafts the actor may still see. Clear sensitive data on sign-out. Explain how to restore access without promising that a pending write was cancelled.

Use short, sentence-case labels with a verb for actions and nouns for locations. Translate complete messages with counts and locale-sensitive dates. Prefer “Invite by email” and “Inviter par e-mail” to an ambiguous “Submit”. Show the timezone when a day boundary changes interpretation. Never use translated labels as keys.

## Review before merge

- Compare the shell, heading, first control, first record and last action side by side with the closest existing route. Trace their left and right edges. Check nested padding, line height, icon centering, clipped descenders and accidental gaps from minimum targets.
- Test 320, 390, 768, 951, 1024, 1179 and 1440, plus either side of the changed threshold. Include a short window, 200% text, light and dark EDAYA, optional Material colors, French accents and a long unbroken value.
- Walk Tab and Shift+Tab from navigation through the last action. Test Cmd/Ctrl K, Enter, Space, Escape, focus after close, visible focus when scrolling, sorting semantics and accessible names for icon-only commands. Check reduced motion and use a screen reader for changed workflows.
- Test slow, empty, failed, denied, populated and stale results. Cross a sort with a menu action and return via Back. Verify no missing grant, old selection, unintended submission or hidden recovery.
- Attach synthetic before and after captures, the relevant automated tests and any remaining manual gaps. Treat wrong-record actions, clipped essential text, invisible focus and leaked prior scope as release blockers.
