# EDAYA Design Pack · Flutter Web

Admin and Staff share this presentation pack through [edaya_web_design](../../../packages/edaya_web_design/lib/edaya.dart). The platform routes and permissions apply to Admin alone. The bundled Flutter implementation and token snapshot are version 1.3.0. Open EDAYA-Design-Pack.html in the release folder or ZIP for an offline reference with theme switching, width calculations and synthetic Flutter captures. Use the [contracts](contracts.md) for new work. The decision examples illustrate the approved behavior. The Flutter captures and widgets are the reviewed baseline and can predate these decisions. The source snapshot requires the edaya_mobile workspace to compile.

### 1.3.0 searchable side menus and collection headers

[DeskMenuSearch and DeskMenuHeading](../../../packages/edaya_web_design/lib/navigation.dart) add inline filtering and independent section toggles for long menus. They borrow state and callbacks from the consuming application. Existing pack users need no migration. The [Staff sidebar](../../staff/lib/app_shell/widgets/navigation.dart) demonstrates the [menu contract](contracts.md#searchable-side-menus). Check the [Staff tests](../../staff/test/staff_menu_test.dart) and [seeded browser journey](../../staff/tool/live/menu.mjs) for keyboard access, saved folds and compact layouts. Admin keeps its platform page finder.

The [collection controls](../../../packages/edaya_web_design/lib/collection_toolbar.dart) implement the [Staff collection header](contracts.md#staff-collection-headers). The [directory toolbar](../../staff/lib/common/directory/directory_toolbar.dart) pairs live search and one filter control with a count, one optional primary action and the shared page and collection menu.

### Approved Admin guidance · 14 December 2026

Use the Decisions section in the guide to try continuous loading, automatic accordion layout and group-wide stacking. Follow the [page review](page-review.md) when adopting the rules. Existing low-level field constraints in the snapshot are a floor for legacy widgets. Compose editor outlines at a minimum of 48 px using Desk.target. Apply content minima after Desk.showGrid checks the column average. Use the new toolbar popup in place of legacy inline filters. Supersede per-page navigation, wrapping tabs and independent row stacking in new implementations.

### 1.2.0 directory tables

Use Screens → Compare tables to inspect all nine Flutter directories at the same 1,179 px window width in English or French. The capture test exports each grid’s measured boundaries next to its screenshot. The offline guide uses these bounds to show the original grid and count.

In FeatureView.table, pair each translated heading with a DeskField role. Replace numeric indices with DeskField.number. Supply one typed sort value per data column and keep any actions last. DeskGridLayout checks the available space. AdminGrid and the gallery share DeskDataGrid.directory, DeskGridCell and DeskGridSummary. The existing low-level grid constructor remains available. Identity emphasis, text insets and row heights remain stable as records change. Keyboard users can focus headings and cycle the sort. Check the [column rules](contracts.md#table-sizing-and-sorting) before adding a role.

### 1.1.1 corrections

Tab text now starts at the content edge. Search retains a field label after submission and prioritizes it under text enlargement. The Admin examples show aligned field faces and trailing numeric columns. No API migration or color, type or spacing token changes are needed. Recheck translated labels, focus order and row commands when updating an existing page. The widget review exercises all destinations and tabs with populated fixtures, including compact records at 200% text.

## Choose a starting point

- [Product](../PRODUCT.md) defines who the app serves. [Design system](../DESIGN.md) sets the rules. [Recipes](patterns.md) cover real pages, copy, states and review.
- [App shell](../../../docs/specs/app-shell-spec.md) defines navigation, scope, collection ownership, the active surface and return behavior. Open Handbook → App shell or use the guide fragment `#handbook/appShell`. The chapter contains the common rules and the platform profile.
- [Page brief and acceptance record](page-review.md) is a copyable checklist for implementation reviews.
- [Component contracts](contracts.md) cover detailed anatomy and responsive states. [Calendar](calendar.md) defines dates, event inspection and schedule behavior.
- [Source identity](../../../packages/edaya_shared/design-system/tokens.json) supplies the brand. Use the generated Flutter import and supplied artwork. [Desk](../lib/design/foundations.dart) and [theme](../lib/design/theme.dart) resolve web roles. [Published values](tokens.json) come from that runtime.
- [Widget API](../lib/design/components.dart) is public through [edaya.dart](../lib/design/edaya.dart). The [grid](../lib/shared/widgets/admin_grid.dart), [shell](../lib/app/navigation.dart), [editor](../lib/shared/editors/editor.dart) and [Schools example](../lib/features/tenants/tenants.dart) remain adapters to Admin.
- [Component registry](../../../docs/specs/shared-components-spec.md) and [Admin design specification](../../../docs/specs/design-language-spec.md) govern workspace integration. Update both when changing a reusable pattern.

## Default vendors and examples

Use DeskCalendar with SfCalendar for event browsing, and DeskDataGrid with SfDataGrid for comparison tables. Use DateRangeDialog with SfDateRangePicker for query bounds. The [calendar adapter](../lib/design/calendar.dart), [grid adapter](../lib/design/data_grid.dart) and [interactive examples](../tool/design_gallery.dart) show the public contracts. Register Material and Syncfusion localization delegates. Use EDAYA roles from the active theme. Do not fork the vendor source or add a second renderer for a route.

The preview uses synthetic data only. The desktop browser guide can load the real widgets from the gallery build below. Opening the single HTML file directly uses Flutter captures with view, language and width controls. The ZIP includes example source, excludes the vendor distribution and requires the workspace’s dependencies for compilation.

## Compose a new surface

Use the app's existing FeatureView when possible. It already supplies the scroll view, page frame, grants and route lifecycle. Never nest DeskPage inside it. This isolated example shows the frame boundary for a standalone page. Supply localized strings, authorized callbacks and a query from the route.

```dart
import 'package:edaya_admin/design/edaya.dart';
import 'package:flutter/material.dart';

Widget directory({
  required String title,
  required String searchLabel,
  required String query,
  required ValueChanged<String> search,
  required Widget results,
  Widget? create,
}) => SingleChildScrollView(
  child: DeskPage(
    title: title,
    primary: create,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        DeskGroup([
          SizedBox(
            width: Desk.search,
            child: DeskSearch(
              key: ValueKey(query),
              initial: query,
              label: searchLabel,
              submit: search,
            ),
          ),
        ]),
        results,
      ],
    ),
  ),
);
```

Obtain current colors from Theme.of(context).colorScheme. Staff’s [directory](../../staff/lib/common/directory/directory_page.dart) uses the same components. DeskSearch defaults to explicit submission. Staff uses DeskSearchField with the same layout and an editing controller owned by the directory scope. Campus accepts a product label and defaults to Admin. Use DeskStatus with a localized label and DeskTone selected by the owning feature. Use Desk.navigation for the window, LayoutBuilder for local constraints and Desk.showGrid with MediaQuery.textScalerOf(context) followed by the content width check for rows. Apply Desk.motion to custom durations. Keep services and state out of lib/design.

## Review and publication

From apps/admin in the bootstrapped Flutter workspace, run the following with Python 3.9+ and Flutter on PATH. The release build needs the original workspace assets and fresh captures. It uses the Python standard library and makes no network calls.

```sh
flutter test --no-pub --dart-define=ADMIN_CAPTURES=build/pack test/design_pack_test.dart test/admin_layout_test.dart test/syncfusion_test.dart
python3 design/build.py --check
python3 design/build.py
```

To serve the local guide with live Syncfusion components, run these commands and open /EDAYA-Design-Pack.html on the loopback server. The build includes its own renderer assets. The gallery is a separate Flutter entry point and adds no routes to Admin.

```sh
flutter build web --no-pub --no-web-resources-cdn --no-wasm-dry-run --base-href /gallery/ --output build/design-pack/gallery -t tool/design_gallery.dart
python3 -m http.server 5187 --bind 127.0.0.1 --directory build/design-pack
```

For an intentional token change update the source and Desk.version first. Add --dart-define=UPDATE_DESIGN_PACK=true to that Flutter command once to export tokens.json. Edit the prose below the generated frontmatter in DESIGN.md. Run python3 design/build.py to refresh the frontmatter, Impeccable sidecar, build/design-pack/EDAYA-Design-Pack.html and build/EDAYA-Design-Pack.zip. Run the checks again without the update flag. Keep publication output outside source control. The ZIP is a reference snapshot. It excludes server connections, business data and dependencies. Original PNG and SVG logos, fonts, licenses and shared brand tokens are included under packages/edaya_shared. The cover of the reference uses larger display type for documentation. Use the page role for actual product headings.

Increment the patch for corrections, minor for compatible additions and major for changed role meanings, removed APIs or incompatible geometry. Record the reason, migration, page evidence and accessibility impact with the change. Never hand-edit the generated token JSON, sidecar or generated YAML. The sidecar's preview ramps are illustrative. Only named runtime pairs are approved.

[Token and alignment tests](../test/design_pack_test.dart) check theme drift, contrast, breakpoints, reading order and presentation isolation. [Widget review](../test/admin_layout_test.dart) covers seven widths, synthetic data and selected interactions. Review the actual browser separately. Run the [workspace](../../../AGENTS.md) verification and isolated Admin journeys for functional changes. Do not publish production screenshots or secrets.
