# Staff shell walkthrough

Use the [Staff profile](../../specs/staff-shell-spec.md) with the [common Flutter Web shell](../../specs/app-shell-spec.md). The profile names the Staff variations. Domain permissions, supported features, URLs and save rules remain authoritative. The [migration notes](../staff-flutter-migration.md) track source comparisons separately.

## Open locally

From the edaya_mobile root run

```sh
python3 docs/reference/staff-shell/build.py
python3 docs/reference/staff-shell/build.py --check
```

Open `apps/admin/build/design-pack/EDAYA-Staff-Shell.html` directly or serve its directory on loopback. The HTML includes both specifications, local artwork, fonts and font licenses. Shell reference opens the reader. The page uses native dialogs, popovers and container queries in a current browser. Its hash addresses make the same file usable offline. This build is independent from the Admin handbook and ZIP.

## Review paths

1. Open Students, filter by 6e A and dismiss with Escape. Confirm three identities, a count of one on Filter and a stable toolbar. Select an identity in selection mode, sort or change view and check the same person stays selected.
2. Follow Aïcha Koné → Mariam Koné. Back restores the student and the relationship link. Close on the guardian restores the filtered roster and original identity. Reload the guardian to test direct entry without that origin.
3. Open Edit profile, change the name, then use Cancel or browser Back. Keep editing must retain the draft. Discard should leave once. A save updates the local records. With a matching text search, changing a name can remove it from the results.
4. In the sidebar choose Collège Horizon. Apply requires an explicit year. Cancel returns to the previous school, including when the mobile sheet is open. École du Parc has a successful empty year catalog. Applying it should show no previous records.
5. Compare 1023, 1024 and 1072 widths. Collapse the 256 sidebar to 56 at 1024. Confirm the title, toolbar and table follow the available width. At 320 scroll the grid to the last value. Keep actions pinned. Repeat in French and check keyboard focus, wrapping and the 480 fact-grid threshold at 1056.
6. Use the account control to inspect Profile, Notifications and Security. Open Shell reference and switch between Staff workspace and Common shell and Admin.

## Limits of the example

The example represents a registrar with a small illustrative menu. It uses fictional local data, initials, a complete short result set, a one-field profile form and read-only account examples. All records and preferences reset on reload. The reader is in English. Operational labels in the example switch between English and French.

The HTML demonstrates geometry and navigation. The Flutter implementation uses EDAYA components and Syncfusion adapters. There are no service calls, authentication flows, durable writes or access checks in this example. Verify grants, late responses, conflict handling, recovery, persistence, paging and assistive technology against the actual application before accepting a feature.
