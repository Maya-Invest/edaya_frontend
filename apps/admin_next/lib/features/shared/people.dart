import 'dart:async';

import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

import '../../core/errors.dart';
import '../../core/models.dart';
import '../../core/scope.dart';
import '../../core/session.dart';
import '../../ui/controls.dart';
import '../../ui/crest.dart';
import '../../ui/lang.dart';
import '../../ui/theme.dart';

/// A school's name wherever the API gives only its id. Falls back to the id.
class SchoolName extends StatelessWidget {
  const SchoolName(this.id, {super.key, this.style, this.fallback});

  final String? id;
  final TextStyle? style;
  final String? fallback;

  @override
  Widget build(BuildContext context) {
    final directory = context.directory;
    return LWatch.select(
      () => directory.schoolName(id) ?? (directory.namingSchool(id) ? '…' : null),
      (name) => Text(
        name ?? id ?? fallback ?? '—',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style ?? context.type.bodyMedium,
      ),
    );
  }
}

class SchoolCrest extends StatelessWidget {
  const SchoolCrest(this.id, {super.key, this.size = 36});
  final String? id;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (id == null) {
      return SizedBox.square(
        dimension: size,
        child: Icon(Icons.public, size: size * .6, color: context.ed.muted),
      );
    }
    final directory = context.directory;
    return LWatch.select(
      () => directory.schoolName(id),
      (name) => Crest(seed: id!, name: name ?? '…', size: size),
    );
  }
}

/// Opens the school from any record that mentions it.
class SchoolLink extends StatelessWidget {
  const SchoolLink(this.id, {super.key, this.crest = true});
  final String? id;

  /// Off where the panel already shows it.
  final bool crest;

  @override
  Widget build(BuildContext context) {
    if (id == null) {
      return Text(context.t('Platform', 'Plateforme'), style: context.type.bodyMedium);
    }
    final can = context.session.can('SCHOOL_READ');
    final name = SchoolName(
      id,
      style: context.type.bodyMedium!.copyWith(
        color: can ? context.ed.primary : null,
        fontWeight: can ? FontWeight.w600 : null,
      ),
    );
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (crest) ...[SchoolCrest(id, size: 24), const SizedBox(width: Gap.sm)],
        Flexible(child: name),
      ],
    );
    if (!can) return row;
    final directory = context.directory;
    return Semantics(
      link: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => context.nav.open('/schools', {'q': directory.schoolName(id), 'id': id}),
        child: row,
      ),
    );
  }
}

/// Owners and staff act in the audit trail and in support cases too, but the
/// API names only operators.
String outsiderName(BuildContext context, String id) =>
    id == 'bootstrap' ? 'EDAYA' : context.t('School account', 'Compte d’une école');

class OperatorName extends StatelessWidget {
  const OperatorName(this.id, {super.key, this.style, this.fallback});
  final String? id;
  final TextStyle? style;
  final String? fallback;

  @override
  Widget build(BuildContext context) {
    final directory = context.directory;
    return LWatch.select(
      () =>
          directory.operatorName(id) ??
          (directory.namingOperator(id)
              ? '…'
              : directory.isOutsider(id)
              ? outsiderName(context, id!)
              : null),
      (name) => Text(
        name ?? id ?? fallback ?? '—',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style ?? context.type.bodyMedium,
      ),
    );
  }
}

/// Reads the matches for a text, and stops when a newer text replaces it.
typedef Find<T> = Future<List<T>> Function(String text, Future<void> cancelled);

class _Search<T> extends LevitController with LevitTasksMixin, LevitTimeMixin {
  _Search(this.find);
  final Find<T> find;

  late final results = own(LxVar<LxStatus<List<T>>>(LxWaiting<List<T>>(), isSensitive: true));

  @override
  void onInit() {
    super.onInit();
    run('');
  }

  void type(String text) =>
      debounce('type', const Duration(milliseconds: 220), () => run(text.trim()));

  void run(String text) {
    results.value = LxWaiting.fromPrevious(results.value);
    unawaited(
      runLatestOrNull<void>('find', (task) async {
        try {
          final rows = await find(text, task.cancelled);
          task.throwIfCancelled();
          results.value = LxSuccess(rows);
        } catch (error, stack) {
          task.throwIfCancelled();
          results.value = LxError(error, stack);
        }
      }, metadata: privateTask),
    );
  }
}

/// Search results inside a popover, with optional fixed choices above them.
class SearchPicker<T> extends StatelessWidget {
  const SearchPicker({
    super.key,
    required this.hint,
    required this.find,
    required this.option,
    this.fixed = const [],
  });

  final String hint;
  final Find<T> find;
  final Widget Function(BuildContext context, T item) option;
  final List<Widget> fixed;

  @override
  Widget build(BuildContext context) => LScopedView<_Search<T>>.put(
    () => _Search<T>(find),
    autoWatch: false,
    builder: (context, search) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(Gap.sm),
          child: TextField(
            autofocus: true,
            onChanged: search.type,
            decoration: InputDecoration(
              hintText: hint,
              contentPadding: const EdgeInsets.symmetric(vertical: 9),
              prefixIcon: const Icon(Icons.search, size: 18),
              prefixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            ),
          ),
        ),
        Flexible(
          child: LWatch(() {
            final status = search.results();
            final rows = status.lastValue;
            return ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 6),
              children: [
                ...fixed,
                if (status case LxError(:final error))
                  Padding(
                    padding: const EdgeInsets.all(Gap.md),
                    child: Text(describeError(error, context.t), style: context.type.bodySmall),
                  )
                else if (rows == null)
                  const Padding(
                    padding: EdgeInsets.all(Gap.lg),
                    child: Center(child: Loader(size: 20)),
                  )
                else if (rows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(Gap.md),
                    child: Text(
                      context.t('Nothing matches.', 'Aucun résultat.'),
                      style: context.type.bodySmall,
                    ),
                  )
                else
                  for (final row in rows) option(context, row),
              ],
            );
          }),
        ),
      ],
    ),
  );
}

/// Narrows a list to one school, found by name.
class SchoolFilter extends StatelessWidget {
  const SchoolFilter({super.key, required this.value, required this.onChanged});

  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    final directory = context.directory;
    if (!directory.canLookup && value == null) return const SizedBox.shrink();
    return Popover(
      width: 320,
      anchor: (context, toggle, open) => LWatch.select(
        () => value == null ? null : directory.schoolName(value) ?? value,
        (name) => FilterFace(
          label: context.t('School', 'École'),
          value: name,
          open: open,
          onTap: toggle,
          onClear: () => onChanged(null),
        ),
      ),
      content: (context, close) => SearchPicker<School>(
        hint: context.t('School name', 'Nom de l’école'),
        find: directory.search,
        option: (context, school) => PopoverOption(
          label: school.name,
          detail: school.place,
          leading: Crest(seed: school.id, name: school.name, size: 28),
          selected: school.id == value,
          onTap: () {
            close();
            onChanged(school.id);
          },
        ),
      ),
    );
  }
}

/// A form control that opens a picker. It looks like the text fields beside it.
class PickerFace extends StatelessWidget {
  const PickerFace({super.key, required this.child, required this.onTap, required this.open});
  final Widget child;
  final VoidCallback onTap;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    return Semantics(
      button: true,
      expanded: open,
      child: Material(
        color: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Corner.control),
          side: BorderSide(
            color: open ? c.primary : c.outline.withValues(alpha: .7),
            width: open ? 2 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(child: child),
                Icon(Icons.expand_more, size: 20, color: c.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SchoolField extends StatelessWidget {
  const SchoolField({super.key, required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final directory = context.directory;
    return Popover(
      width: 380,
      anchor: (context, toggle, open) => PickerFace(
        open: open,
        onTap: toggle,
        child: value.isEmpty
            ? Text(
                context.t('Choose a school', 'Choisir une école'),
                style: context.type.bodyMedium!.copyWith(color: context.ed.muted),
              )
            : Row(
                children: [
                  SchoolCrest(value, size: 26),
                  const SizedBox(width: Gap.sm),
                  Expanded(child: SchoolName(value)),
                ],
              ),
      ),
      content: (context, close) => SearchPicker<School>(
        hint: context.t('School name', 'Nom de l’école'),
        find: directory.search,
        option: (context, school) => PopoverOption(
          label: school.name,
          detail: school.place,
          leading: Crest(seed: school.id, name: school.name, size: 28),
          selected: school.id == value,
          onTap: () {
            close();
            onChanged(school.id);
          },
        ),
      ),
    );
  }
}
