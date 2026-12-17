# Flutter Admin UI

Read the workspace guidance, [product](PRODUCT.md), [EDAYA Design Pack](DESIGN.md) and [page recipes](design/patterns.md) before UI work. State which recipe and existing widget cover the change. Keep custom presentation inside lib/design only when it has a reusable contract. Reuse the actual theme and components. Default to DeskCalendar on Syncfusion SfCalendar and DeskDataGrid on SfDataGrid. Use SfDateRangePicker for date bounds. Keep EDAYA styling in the adapters. Keep the API, grants, navigation, business rules and translated strings in the feature.

Follow the [review and release steps](design/README.md). Inspect rendered English and French screens at desktop, intermediate and narrow widths, including enlarged text. A green analyzer cannot establish alignment. Compare against the nearest existing page. Document exceptions and new components. Use [component contracts](design/contracts.md) and [calendar guidance](design/calendar.md) when composing new surfaces.
