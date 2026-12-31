import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../core/scope.dart';
import 'places.dart';

/// The page an address belongs to, whatever record, filter or tab it shows.
/// A class counts as one page: its tabs are side by side. Null is outside the
/// school workspace.
String? pageOf(Uri uri) {
  final s = uri.pathSegments;
  return switch (s) {
    ['classes', final id, ...] => '/classes/$id',
    ['classes'] || ['dashboard', ...] || ['account'] || ['account', 'notifications'] => '/${s[0]}',
    ['school', 'excuses', ...] => '/school/excuses',
    ['finance', 'checks', ...] => '/finance/checks',
    ['configuration', ...] => Setup.of(uri.path)?.path ?? Place.of(uri.path)?.path,
    _ => Place.of(uri.path)?.path,
  };
}

/// Shows above every heading the page people came from.
class WayBack extends StatelessWidget {
  const WayBack({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final from = context.nav.trail.lastOrNull;
    return Wayfinder(
      back: from == null ? null : _Link(from, key: ValueKey(from)),
      child: child,
    );
  });
}

class _Link extends StatelessWidget {
  const _Link(this.from, {super.key});
  final Uri from;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    Widget link(String label) => BackLink(label, onTap: context.nav.back);
    String say(Copy label) => t(label.$1, label.$2);
    if (from.pathSegments case ['classes', final id, final path, ...]) {
      final tab = ClassTab.values.where((x) => x.path == path).firstOrNull;
      Widget named(String name) => link([name, if (tab != null) say(tab.label)].join(' · '));
      final unnamed = named(t('Class', 'Classe'));
      return Reads<List<Json>>(
        load: context.book.classes,
        waiting: unnamed,
        failed: (_, _, _) => unnamed,
        builder: (context, classes) =>
            named(classes.where((c) => c.id == id).firstOrNull?.s('name') ?? t('Class', 'Classe')),
      );
    }
    return link(switch (from.pathSegments) {
      ['school', 'excuses', ...] => t('Absence reasons', 'Motifs d’absence'),
      ['finance', 'checks', ...] => t('Balance check', 'Contrôle des soldes'),
      ['account'] || ['account', 'notifications'] => t('My account', 'Mon compte'),
      _ => say(Setup.of(from.path)?.label ?? Place.of(from.path)?.label ?? Place.today.label),
    });
  }
}
