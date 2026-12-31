import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';

import '../../app/places.dart';
import '../../core/scope.dart';
import 'import_kind.dart';

export 'import_kind.dart' show ImportKind;

/// Opens an import of one kind from the list those records are in.
class ImportButton extends StatelessWidget {
  const ImportButton(this.kind, {super.key});
  final ImportKind kind;

  @override
  Widget build(BuildContext context) => !kind.allowed(context.work)
      ? const SizedBox.shrink()
      : OutlinedButton.icon(
          onPressed: () => context.nav.open(Place.imports.path, {'kind': kind.key}),
          icon: Icon(Place.imports.icon, size: 18),
          label: Text(context.t('Import', 'Importer')),
        );
}
