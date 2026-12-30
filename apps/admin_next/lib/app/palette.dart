import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import '../core/directory.dart';
import '../core/labels.dart';
import '../core/models.dart';
import '../core/nav.dart';
import '../core/scope.dart';
import '../core/session.dart';
import '../ui/crest.dart';
import '../ui/lang.dart';
import '../ui/theme.dart';
import 'destinations.dart';

bool _open = false;

/// Jump anywhere: pages, schools by name, and the things people create.
Future<void> showPalette(BuildContext context) async {
  if (_open) return;
  _open = true;
  try {
    final to = await showLevitDialog<String>(
      context: context,
      barrierColor: const Color(0x990F172A),
      builder: (context) => LScopedView<_Palette>.put(
        () => _Palette(context.session, context.directory),
        builder: (context, palette) => _PaletteView(palette),
      ),
    );
    if (to != null && context.mounted) {
      final uri = Uri.parse(to);
      context.nav.open(uri.path, uri.queryParameters);
    }
  } finally {
    _open = false;
  }
}

class _Entry {
  const _Entry(this.label, this.to, {this.icon, this.school, this.detail});
  final String label, to;
  final IconData? icon;
  final School? school;
  final String? detail;
}

class _Palette extends LevitController with LevitTasksMixin, LevitTimeMixin {
  _Palette(this.session, this.directory);
  final Session session;
  final Directory directory;

  late final text = own(LxVar('', isSensitive: true));
  late final cursor = own(0.lx);
  late final schools = own(LxList<School>(isSensitive: true));
  late final searching = own(false.lx);
  final entries = <_Entry>[];

  void type(String value) {
    Levit.batch(() {
      text.value = value;
      cursor.value = 0;
    });
    // Whatever was on its way answers an older text.
    cancelTimer('schools');
    cancelTask('schools');
    final wanted = value.trim();
    if (wanted.length < 2 || !directory.canLookup) {
      schools.value = [];
      searching.value = false;
      return;
    }
    searching.value = true;
    debounce('schools', const Duration(milliseconds: 220), () {
      unawaited(
        runLatestOrNull<void>('schools', (task) async {
          try {
            final rows = await directory.search(wanted, task.cancelled);
            task.throwIfCancelled();
            schools.value = rows;
          } catch (_) {
            task.throwIfCancelled();
            schools.value = [];
          }
          searching.value = false;
        }, metadata: privateTask),
      );
    });
  }

  void move(int delta) {
    if (entries.isEmpty) return;
    cursor.value = (cursor.value + delta) % entries.length;
  }
}

class _PaletteView extends StatelessWidget {
  const _PaletteView(this.palette);
  final _Palette palette;

  List<_Entry> _entries(BuildContext context) {
    final query = palette.text().trim().toLowerCase();
    final session = context.session;
    final canSchools = session.can('SCHOOL_READ');
    String plain(String s) => s
        .toLowerCase()
        .replaceAll(RegExp('[éèêë]'), 'e')
        .replaceAll(RegExp('[àâ]'), 'a')
        .replaceAll('ç', 'c');
    bool matches(String label) => query.isEmpty || plain(label).contains(plain(query));
    final create = [
      if (session.can('SUPPORT_MANAGE'))
        _Entry(
          context.t('Open a support case', 'Ouvrir un dossier d’assistance'),
          Nav.link('/support', {'new': '1'}),
          icon: Icons.add_comment_outlined,
        ),
      if (session.can('INVITATION_MANAGE'))
        _Entry(
          context.t('Invite someone to create a school', 'Inviter à créer une école'),
          Nav.link('/invitations', {'new': '1'}),
          icon: Icons.forward_to_inbox_outlined,
        ),
      if (session.can('ORGANIZATION_MANAGE'))
        _Entry(
          context.t('Add an organization', 'Ajouter une organisation'),
          Nav.link('/organizations', {'new': '1'}),
          icon: Icons.add_business_outlined,
        ),
      if (session.can('USER_MANAGE'))
        _Entry(
          context.t('Add an operator', 'Ajouter un opérateur'),
          Nav.link('/operators', {'new': '1'}),
          icon: Icons.person_add_alt,
        ),
      if (session.can('S2S_CLIENT_MANAGE'))
        _Entry(
          context.t('Create an integration', 'Créer une intégration'),
          Nav.link('/integrations', {'new': '1'}),
          icon: Icons.add_link,
        ),
    ];
    return [
      if (canSchools)
        for (final school in palette.schools())
          _Entry(
            school.name,
            Nav.link('/schools', {'q': school.name, 'id': school.id}),
            school: school,
            detail: school.place,
          ),
      for (final place in Destination.values)
        if ((place.permissions.isEmpty || session.canAny(place.permissions)) &&
            matches(context.copy(place.label, '')))
          _Entry(context.copy(place.label, ''), place.path, icon: place.icon),
      ...create.where((e) => matches(e.label)),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    void go(_Entry entry) => Navigator.pop(context, entry.to);
    return Align(
      alignment: const Alignment(0, -.55),
      child: Padding(
        padding: const EdgeInsets.all(Gap.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580, maxHeight: 460),
          child: Material(
            color: c.surface,
            borderRadius: BorderRadius.circular(Corner.surface + 4),
            clipBehavior: Clip.antiAlias,
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowDown): () => palette.move(1),
                const SingleActivator(LogicalKeyboardKey.arrowUp): () => palette.move(-1),
              },
              child: LWatch(() {
                final entries = _entries(context);
                palette.entries
                  ..clear()
                  ..addAll(entries);
                final cursor = palette.cursor().clamp(0, entries.isEmpty ? 0 : entries.length - 1);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 6),
                      child: TextField(
                        autofocus: true,
                        style: context.type.bodyLarge,
                        onChanged: palette.type,
                        onSubmitted: (_) {
                          if (palette.entries.isNotEmpty) go(palette.entries[cursor]);
                        },
                        decoration: InputDecoration(
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          prefixIcon: Icon(Icons.search, color: c.muted),
                          hintText: context.t(
                            'Go to a school or a page',
                            'Aller à une école ou à une page',
                          ),
                          suffixIcon: palette.searching()
                              ? const Center(widthFactor: 1, child: Loader(size: 18))
                              : null,
                        ),
                      ),
                    ),
                    Divider(height: 1, color: c.line),
                    Flexible(
                      child: entries.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(Gap.xl),
                              child: Text(
                                palette.searching()
                                    ? context.t('Searching schools…', 'Recherche des écoles…')
                                    : context.t('Nothing matches.', 'Aucun résultat.'),
                                style: context.type.bodySmall,
                              ),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              padding: const EdgeInsets.all(6),
                              itemCount: entries.length,
                              itemBuilder: (context, i) {
                                final entry = entries[i];
                                final active = i == cursor;
                                return Semantics(
                                  button: true,
                                  selected: active,
                                  child: InkWell(
                                    canRequestFocus: false,
                                    borderRadius: BorderRadius.circular(Corner.control),
                                    onTap: () => go(entry),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: active ? c.tint : null,
                                        borderRadius: BorderRadius.circular(Corner.control),
                                      ),
                                      child: Row(
                                        children: [
                                          SizedBox(
                                            width: 32,
                                            child: Center(
                                              child: entry.school != null
                                                  ? Crest(
                                                      seed: entry.school!.id,
                                                      name: entry.school!.name,
                                                      size: 28,
                                                    )
                                                  : Icon(entry.icon, size: 20, color: c.muted),
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Text(
                                              entry.label,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: context.type.labelMedium,
                                            ),
                                          ),
                                          if (entry.detail != null)
                                            Text(entry.detail!, style: context.type.labelSmall),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
