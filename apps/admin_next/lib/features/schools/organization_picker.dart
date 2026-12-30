import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/models.dart';
import '../../core/session.dart';
import '../../ui/controls.dart';
import '../../ui/lang.dart';
import '../../ui/theme.dart';
import '../shared/people.dart';

/// Organization names by id, for filters and forms that hold only an id.
class OrganizationNames extends LevitController {
  OrganizationNames(this.session);
  final Session session;

  late final _names = own(LxMap<String, String>(isSensitive: true));
  final _asked = <String>{};

  String? of(String? id) {
    final names = _names();
    if (id == null || names.containsKey(id)) return names[id];
    if (session.can('ORGANIZATION_READ') && _asked.add(id)) {
      Future.microtask(() async {
        try {
          final result = await session.api.listOrganizations({
            'ids': [id],
            'limit': 1,
            'offset': 0,
          });
          remember([for (final row in result.items) Organization(row)]);
        } catch (_) {
          _asked.remove(id);
        }
      });
    }
    return null;
  }

  void remember(Iterable<Organization> rows) {
    if (isClosed) return;
    final known = _names.value;
    if (rows.every((r) => known[r.id] == r.name)) return;
    _names.value = {...known, for (final r in rows) r.id: r.name};
  }

  Future<List<Organization>> search(String text, Future<void> cancelled) async {
    final result = await session.cancelledBy(cancelled).listOrganizations({
      'limit': 25,
      'offset': 0,
      if (text.isNotEmpty) 'search': text,
    });
    final rows = [for (final row in result.items) Organization(row)];
    remember(rows);
    return rows;
  }
}

class OrganizationFilter extends StatelessWidget {
  const OrganizationFilter({
    super.key,
    required this.names,
    required this.value,
    required this.onChanged,
  });

  /// `none` selects schools without an organization.
  final String? value;
  final OrganizationNames names;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Popover(
    width: 320,
    anchor: (context, toggle, open) => LWatch(
      () => FilterFace(
        label: context.t('Organization', 'Organisation'),
        value: value == null
            ? null
            : value == 'none'
            ? context.t('None', 'Aucune')
            : names.of(value) ?? value,
        open: open,
        onTap: toggle,
        onClear: () => onChanged(null),
      ),
    ),
    content: (context, close) => SearchPicker<Organization>(
      hint: context.t('Organization name', 'Nom de l’organisation'),
      find: names.search,
      fixed: [
        PopoverOption(
          label: context.t('No organization', 'Sans organisation'),
          selected: value == 'none',
          onTap: () {
            close();
            onChanged('none');
          },
        ),
      ],
      option: (context, row) => PopoverOption(
        label: row.name,
        detail: row.archived ? context.t('Archived', 'Archivée') : null,
        selected: row.id == value,
        onTap: () {
          close();
          onChanged(row.id);
        },
      ),
    ),
  );
}

class OrganizationField extends StatelessWidget {
  const OrganizationField({
    super.key,
    required this.names,
    required this.value,
    required this.onChanged,
  });

  final OrganizationNames names;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => Popover(
    width: 380,
    anchor: (context, toggle, open) => PickerFace(
      open: open,
      onTap: toggle,
      child: LWatch(
        () => Text(
          value == null
              ? context.t('No organization', 'Aucune organisation')
              : names.of(value) ?? value!,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: context.type.bodyMedium,
        ),
      ),
    ),
    content: (context, close) => SearchPicker<Organization>(
      hint: context.t('Organization name', 'Nom de l’organisation'),
      // Archived organizations cannot take schools.
      find: (text, cancelled) async => [
        for (final row in await names.search(text, cancelled))
          if (!row.archived) row,
      ],
      fixed: [
        PopoverOption(
          label: context.t('No organization', 'Aucune organisation'),
          selected: value == null,
          onTap: () {
            close();
            onChanged(null);
          },
        ),
      ],
      option: (context, row) => PopoverOption(
        label: row.name,
        selected: row.id == value,
        onTap: () {
          close();
          onChanged(row.id);
        },
      ),
    ),
  );
}
