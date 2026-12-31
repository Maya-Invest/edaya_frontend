import 'dart:async';

import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import '../core/scope.dart';
import '../core/session.dart';
import '../features/tools/tools.dart';
import 'places.dart';

bool _open = false;

/// Find a person, a class or a page from anywhere, or start a common task.
Future<void> showPalette(BuildContext context) async {
  if (_open) return;
  _open = true;
  try {
    final to = await showLevitDialog<String>(
      context: context,
      barrierColor: const Color(0x990F172A),
      builder: (context) => LScopedView<_Palette>.put(
        () => _Palette(context.session, context.book.classes),
        builder: (context, palette) => _PaletteView(palette),
      ),
    );
    if (to != null && context.mounted) context.nav.go(to);
  } finally {
    _open = false;
  }
}

enum _Kind { person, room, page, task }

class _Entry {
  const _Entry(this.kind, this.label, this.to, {this.icon, this.detail});
  final _Kind kind;
  final String label, to;
  final IconData? icon;
  final String? detail;
}

class _Palette extends LevitController with LevitTasksMixin, LevitTimeMixin {
  _Palette(this.session, this.readClasses);
  final Session session;
  final Future<List<Json>> Function() readClasses;

  late final text = own(LxVar('', isSensitive: true));
  late final cursor = own(0.lx);
  late final people = own(LxVar<List<(Place, Json)>>(const [], isSensitive: true));
  late final classes = own(LxVar<List<Json>>(const []));
  late final searching = own(false.lx);
  final entries = <_Entry>[];

  @override
  void onInit() {
    super.onInit();
    unawaited(
      runLatestOrNull<void>('classes', (task) async {
        if (!Place.classes.opens(session.desk.can)) return;
        try {
          final found = await readClasses();
          task.throwIfCancelled();
          classes.value = found;
        } catch (_) {
          task.throwIfCancelled();
        }
      }),
    );
  }

  void type(String value) {
    Levit.batch(() {
      text.value = value;
      cursor.value = 0;
    });
    // Whatever was on its way answers an older text.
    cancelTimer('people');
    cancelTask('people');
    final wanted = value.trim();
    if (wanted.length < 2) {
      Levit.batch(() {
        people.value = const [];
        searching.value = false;
      });
      return;
    }
    searching.value = true;
    debounce('people', const Duration(milliseconds: 220), () {
      unawaited(
        runLatestOrNull<void>('people', (task) async {
          final work = session.desk;
          final api = work.client.cancelledBy(task.cancelled);
          Future<List<(Place, Json)>> look(Place place, String path, String field) async {
            if (!place.opens(work.can)) return const [];
            try {
              final data = await api.runGetQuery('/core/directory/$path', {
                'q': wanted,
                'limit': 6,
                'offset': 0,
              });
              return [for (final row in data.list(field)) (place, row)];
            } catch (_) {
              task.throwIfCancelled();
              return const [];
            }
          }

          final found = await Future.wait([
            look(Place.students, 'students', 'rows'),
            look(Place.guardians, 'guardians', 'guardiansRaw'),
            look(Place.teachers, 'teachers', 'teachers'),
            look(Place.staff, 'staff', 'staff'),
          ]);
          task.throwIfCancelled();
          Levit.batch(() {
            people.value = [for (final list in found) ...list];
            searching.value = false;
          });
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
    final query = palette.text().trim();
    final can = context.can;
    final classes = palette.classes();
    final names = namesOf(classes);
    String t(Copy copy) => context.t(copy.$1, copy.$2);
    final tasks = [
      if (can('STUDENT_CREATE'))
        _Entry(
          _Kind.task,
          context.t('Register a student', 'Inscrire un élève'),
          '/school/students?do=new',
          icon: Icons.person_add_alt,
        ),
      if (can('PARENT_MANAGE'))
        _Entry(
          _Kind.task,
          context.t('Add a guardian', 'Ajouter un responsable'),
          '/school/guardians?do=new',
          icon: Icons.group_add_outlined,
        ),
      if (can('PAYMENT_RECORD'))
        _Entry(
          _Kind.task,
          context.t('Record a payment', 'Encaisser un paiement'),
          '/finance/payment?do=new',
          icon: Icons.payments_outlined,
        ),
      if (can('DISCIPLINE_CREATE') || can('DISCIPLINE_MANAGE'))
        _Entry(
          _Kind.task,
          context.t('Report an incident', 'Signaler un incident'),
          '/school/events?do=new',
          icon: Icons.add_alert_outlined,
        ),
      if (can('COMMUNICATION_DRAFT_MANAGE'))
        _Entry(
          _Kind.task,
          context.t('Write an announcement', 'Rédiger une annonce'),
          '/school/announcements?do=new',
          icon: Icons.campaign_outlined,
        ),
      if (Tool.imports.opens(context.work))
        _Entry(
          _Kind.task,
          context.t('Import a file', 'Importer un fichier'),
          '${Tool.imports.path}?do=new',
          icon: Tool.imports.icon,
        ),
      for (final tool in Tool.values.skip(1))
        if (tool.opens(context.work))
          _Entry(_Kind.page, t(tool.label), tool.path, detail: t(tool.detail), icon: tool.icon),
    ];
    return [
      for (final (place, row) in palette.people())
        _Entry(
          _Kind.person,
          personName(row),
          '${place.path}/${Uri.encodeComponent(row.id)}',
          detail: [t(place.label), ?names[row['classId']], ?row.opt('identifier')].join(' · '),
        ),
      if (query.isNotEmpty)
        for (final row in classes)
          if (matches(query, [row['name'], row['gradeName']]))
            _Entry(
              _Kind.room,
              row.s('name'),
              '/classes/${Uri.encodeComponent(row.id)}/students',
              icon: Icons.meeting_room_outlined,
              detail: context.t('Class', 'Classe'),
            ),
      if (query.isEmpty) ...tasks,
      for (final place in Place.values)
        if (place.opens(can) && matches(query, [t(place.label)]))
          _Entry(_Kind.page, t(place.label), place.path, icon: place.icon),
      if (query.isNotEmpty) ...[
        ...tasks.where((task) => matches(query, [task.label])),
        for (final page in Setup.values)
          if (page.opens(can) && matches(query, [t(page.label), t(page.detail)]))
            _Entry(
              _Kind.page,
              t(page.label),
              page.path,
              icon: page.icon,
              detail: t(Place.setup.label),
            ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final c = context.ed;
    void go(_Entry entry) => Navigator.pop(context, entry.to);
    final entries = _entries(context);
    palette.entries
      ..clear()
      ..addAll(entries);
    final cursor = palette.cursor().clamp(0, entries.isEmpty ? 0 : entries.length - 1);
    return Align(
      alignment: const Alignment(0, -.55),
      child: Padding(
        padding: const EdgeInsets.all(Gap.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580, maxHeight: 480),
          child: Material(
            color: c.surface,
            borderRadius: BorderRadius.circular(Corner.surface + 4),
            clipBehavior: Clip.antiAlias,
            child: CallbackShortcuts(
              bindings: {
                const SingleActivator(LogicalKeyboardKey.arrowDown): () => palette.move(1),
                const SingleActivator(LogicalKeyboardKey.arrowUp): () => palette.move(-1),
              },
              child: Column(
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
                          'A person, a class or a page',
                          'Une personne, une classe ou une page',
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
                                  ? context.t('Searching…', 'Recherche…')
                                  : context.t('Nothing matches.', 'Aucun résultat.'),
                              style: context.type.bodySmall,
                            ),
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            padding: const EdgeInsets.all(6),
                            itemCount: entries.length,
                            itemBuilder: (context, i) =>
                                _Row(entries[i], active: i == cursor, onTap: () => go(entries[i])),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  });
}

class _Row extends StatelessWidget {
  const _Row(this.entry, {required this.active, required this.onTap});
  final _Entry entry;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: active,
    child: InkWell(
      canRequestFocus: false,
      borderRadius: BorderRadius.circular(Corner.control),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: active ? context.ed.tint : null,
          borderRadius: BorderRadius.circular(Corner.control),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 32,
              child: Center(
                child: entry.kind == _Kind.person
                    ? Avatar(label: entry.label, size: 28)
                    : Icon(
                        entry.icon,
                        size: 20,
                        color: entry.kind == _Kind.task ? context.ed.primary : context.ed.muted,
                      ),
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
              Flexible(
                child: Text(
                  entry.detail!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.labelSmall,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
