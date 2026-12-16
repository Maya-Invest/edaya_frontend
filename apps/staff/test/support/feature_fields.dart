import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/widgets/navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Include fields in the feature and its dialogs, independent of sidebar mode.
Finder get featureFields => foreground(
  find.byElementPredicate(
    (element) =>
        element.widget is TextField &&
        element.findAncestorWidgetOfExactType<Navigation>() == null,
    description: 'text fields outside the workspace menu',
  ),
);

/// The calling surface stays painted under a sheet or editor.
Finder foreground(Finder finder) {
  final layers = find.byType(StaffReveal);
  if (layers.evaluate().isEmpty) return finder;
  return find.descendant(of: layers.last, matching: finder);
}
