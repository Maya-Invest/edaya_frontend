# Flutter Admin design review

14 December 2026 · EDAYA Design Pack 1.1.0, with presentation corrections in 1.1.1

This review covers [Flutter Admin](../../apps/admin/) only. The [route map](../../apps/admin/lib/routing/routes.dart) defines nine signed-in destinations. Adding sign-in and the five other tab views gives fifteen views. Billing redirects to Overview and Organizations redirects to Schools. Neither has a separate screen.

## Approved decisions

All eleven decisions apply to the Flutter Admin design pack. The [component contracts](../../apps/admin/design/contracts.md) and [page recipes](../../apps/admin/design/patterns.md) define the target. The implementation notes and capture inventory below describe the reviewed 1.1.1 build. Approval establishes the design, while adoption in Flutter is a separate step.

### D01 · Approved — filters in a popup

Keep the primary search in the toolbar. Put secondary filters, including the Integrations school lookup and School access, in a single popup anchored to Filters. Follow the Staff webapp’s CollectionFilters pattern with a count of active filters and a reset inside the popup. This supersedes the paired field widths. See the [filter contract](../../apps/admin/design/contracts.md#list-filters). The reviewed Flutter build still has inline fields.

### D02 · Covered by D01

Notifications, Background work and Admin Activity use the same Filters popup. The earlier choice between two and three columns in an expanded toolbar no longer applies. Keep the current draft and UTC date behavior. Only revisit popup sizing if a real example needs a separate rule.

### D03 · Approved — A, align to the avatar

Align the first header, identity group and count at the 12 px cell inset. A 28 px avatar leads the group, followed by an 8 px gap and the email. In compact records the group and count share the local edge. Omit the avatar and gap together when there is no avatar. The Operators screen already follows this rule.

### D04 · Approved — B, content-aware table widths

Support, temporary access and invitations keep a grid while the visible columns have room for their contents. Check the 132 px average and each column’s minimum. Protect the identity, translated statuses, UTC timestamp and authorized commands. Use labelled records when either check fails. See [table sizing](../../apps/admin/design/contracts.md#table-sizing-and-sorting).

### D05 · Approved — B, independently sortable measures

Split Requests and Failures. Right-align numeric headings and values. Place indicators before numeric labels. Keep the active sort visible and show inactive indicators on touch, hover or keyboard focus. At 663 px the full six-column Integrations table becomes labelled records.

### D06 · Approved — always load more automatically

Replace page navigation on all result lists with [infinite loading](../../apps/admin/design/contracts.md#infinite-loading), including compact records and nested results. Preserve the count and position while appending. Cover an unknown total, duplicate IDs, an empty last batch, interrupted loading and retry. This replaces all three proposed pagination footers.

### D07 · Approved — responsive accordion

When the tab row no longer fits, use an accordion with the selected section expanded. Preserve the route, focus, filter context and Back behavior. This replaces the proposed selector. Test Settings and School Activities at 320 px and in French at 200% text.

### D08 · Approved — B with uniform stacking

Make one choice per related group. If any pair requires stacking, stack every pair in that group, including short values. Measure the longest translated preference choice. Retain the local 480 px threshold for inspection facts.

### D09 · Approved — B, consistent editors

Use 48 px minimum outlined fields with persistent labels, 12 px between field groups, 4 px above help or errors and 24 px between sections. Pin the dialog footer with 12 px vertical padding and 8 px between actions. Sign-in actions stay in the page flow.

### D10 · Approved — B, dedicated lookup and conditional actions

Give Accounts a scoped lookup panel. Omit Actions only when the complete collection is known to have no authorized commands. Preserve the column for mixed access and omit unavailable commands per record.

### D11 · Approved — B, preserve essential text

Remove shortcut hints, decorative icons, a duplicated language code and redundant placeholder text in that order as needed. Preserve labels, values, errors, actions, language access and working shortcuts. Verify both languages at 200% text.

## Review record for 1.1.1

The samples use fictitious operators, organizations and records. English and French use the bundled fonts and a mix of light and dark EDAYA. The [capture suite](../../apps/admin/test/admin_layout_test.dart) renders 320, 390, 768, 951, 1024, 1179 and 1440 logical pixels, plus a 390 viewport at 200% text. The 768 view has 656 available after the rail and gutters. A five-column list needs 660. It switches to labelled records while a four-column list stays tabular.

| View | What to compare | Decisions |
| --- | --- | --- |
| Overview | Usage labels, aligned section headings, delivery period, expanded daily figures and invitation conversion at the end | D11 |
| Schools | Tab edge, expanded Organizations, search and access outlines, identity and count | D01, D06 |
| Creation invitations | Recipient search, status, expiry, email dialog | D04, D09 |
| Operators | Initials, permission totals, View, overflow and the permission editor | D03, D05, D09 |
| Integrations | Paired search and school lookup, client prefix, request totals and expiry help | D01, D05, D09 |
| Platform settings | Heading, edit action, description, facts and the invitation control | D07, D08, D09 |
| School defaults | Long French headings, portrait limit, the lower notification and transfer panels | D07, D08 |
| Support cases | Unresolved filter, paired statuses, row actions and creation form | D04, D09 |
| Temporary access | Case and school identity, expiry, authorized menu and read-only row | D04, D10 |
| Notifications | Delivery history, UTC filter, aligned Inspect and channels | D02, D06 |
| Background work | Attempts, status, filters and retry menu placement | D02, D05 |
| Platform accounts | Empty lookup, clear scope and inspection dialog | D10 |
| Admin Activity | Filter panel, UTC picker, timestamp, View and detail dialog | D02, D06, D08 |
| My account | Identity, authenticator values, language, color preferences and page finder | D08, D11 |
| Sign-in | Artwork and form separation, contact, verification code and persistent utilities | D09, D11 |

The [pack instructions](../../apps/admin/design/README.md) reproduce the captures. Files use the page key, optional state, locale and viewport under `apps/admin/build/pack`. The `large` suffix is 390 at 200% text. Additional states use 1440, 951 and 390 where applicable. The temporary-access menu is shown at 1440. The screenshots are visual evidence of these samples. They do not establish screen-reader behavior, every possible permission combination or every mutation result.

## Verification of the reviewed build

- Captured 350 current Flutter frames, including 240 base and enlarged-text views. The viewer pairs 318 of them with the pre-change frame. New coverage includes the bottom of long pages, daily figures, the activity detail, a temporary-access menu and the verification code step.
- Visually checked all fourteen signed-in page and tab views in the running French dark-mode web app with the local fixture account. The live sample had empty invitations, integrations, cases, grants, deliveries and background jobs. The Flutter fixtures cover populated versions. Sign-in and verification were inspected with synthetic widget captures, preserving the active browser session.
- The current page tests measure input outlines, first-column inset, direct actions, numeric edges, header centers and the expanded filter bounds. The full workspace verification passed with 87 Admin tests, plus 24 isolated Admin integration scenarios. No operator records were modified in the browser.
