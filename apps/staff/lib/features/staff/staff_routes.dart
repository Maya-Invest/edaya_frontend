import 'package:edaya_staff/router/destination.dart';

/// Staff links preserve search filters. The retired roles loader deliberately
/// dropped the query and opened the directory.
Uri? staffRedirect(Uri uri) {
  final parts = uri.pathSegments;
  const staff = Destination.staff;
  return switch (parts) {
    ['configuration', 'roles'] => Uri(path: staff.path),
    ['configuration', 'roles', final id] when id.isNotEmpty => Uri(
      path: staff.detail(id),
    ),
    ['school', 'staff', 'assignments'] ||
    ['school', 'staff', '', 'assignments'] => Uri(path: staff.path),
    ['school', 'staff', final id, 'assignments'] when id.isNotEmpty =>
      uri.replace(pathSegments: ['', 'school', 'staff', id, 'permissions']),
    ['configuration', 'staff'] => uri.replace(path: staff.path),
    ['configuration' || 'school', 'staff', final id] when id.isNotEmpty =>
      uri.replace(path: staff.detail(id)),
    _ => null,
  };
}
