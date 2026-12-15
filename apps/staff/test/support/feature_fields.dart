import 'package:edaya_staff/app_shell/widgets/navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Include fields in the feature and its dialogs, independent of sidebar mode.
Finder get featureFields => find.byElementPredicate(
  (element) =>
      element.widget is TextField &&
      element.findAncestorWidgetOfExactType<Navigation>() == null,
  description: 'text fields outside the workspace menu',
);
