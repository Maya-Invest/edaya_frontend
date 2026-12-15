# EDAYA Web Design Pack

Admin and Staff share the [pack](../../apps/admin/DESIGN.md) and [component contracts](../../apps/admin/design/contracts.md). Import `package:edaya_web_design/edaya.dart` for Desk roles, components, calendar and grid. Import `package:edaya_web_design/campus.dart` for the sign-in illustration. Admin’s original import paths re-export the same implementation.

Use [Admin Schools](../../apps/admin/lib/features/tenants/tenants.dart) for an operator example and [Staff directories](../../apps/staff/lib/common/directory/directory_page.dart) for a school example. The consuming feature supplies localized labels and callbacks. Keep this package free of app sessions, backend models, routing, grants and query state. Follow the [release checks](../../apps/admin/design/README.md#review-and-publication) when changing the pack.
