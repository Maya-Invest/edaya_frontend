import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/clock.dart';
import '../../core/csv.dart';
import '../../core/errors.dart';
import '../../core/listing.dart';
import '../../core/scope.dart';
import '../../core/storage.dart';

/// A spreadsheet column for the export.
typedef CsvCol = (String label, Object? Function(Json row) value);

/// The same address, panel and action state for a page that is not a list.
class BenchScope extends StatelessWidget {
  const BenchScope({
    super.key,
    required this.base,
    required this.builder,
    this.byPath = true,
    this.defaults = const {},
  });
  final String base;
  final bool byPath;
  final Map<String, String> defaults;
  final Widget Function(BuildContext context, Bench bench) builder;

  @override
  Widget build(BuildContext context) => LScopedView<Bench>.put(
    () => Bench(
      context.session,
      context.nav,
      base: base,
      byPath: byPath,
      defaults: defaults,
      load: (_) async => const ListPage([]),
    ),
    key: ValueKey(base),
    // The address decides what a page shows, so the page follows it even where
    // only a plain widget inside reads it.
    builder: (context, bench) {
      bench.query;
      return builder(context, bench);
    },
  );
}

/// The list page: heading, search, filters, rows, paging and one panel.
///
/// A feature supplies its read, its columns and what the panel shows. Every
/// state in between behaves the same everywhere.
class ListBench extends StatelessWidget {
  const ListBench({
    super.key,
    required this.base,
    required this.title,
    required this.load,
    required this.columns,
    required this.labelOf,
    required this.emptyTitle,
    required this.panel,
    this.topics = const [],
    this.byPath = false,
    this.defaults = const {},
    this.search,
    this.description,
    this.actions,
    this.filters,
    this.leading,
    this.emptyDetail,
    this.emptyIcon = Icons.inbox_outlined,
    this.emptyAction,
    this.groupOf,
    this.panelWidth = 456,
    this.wide = false,
    this.wideFor,
    this.intro,
    this.bulk,
    this.csv,
    this.csvName,
    this.above,
    this.gallery,
  });

  final String base, title, emptyTitle;
  final ListLoad load;
  final List<String> topics;
  final bool byPath;
  final Map<String, String> defaults;

  /// The hint of the search field. Without one the list has no search.
  final String? search;
  final String? description, emptyDetail;
  final IconData emptyIcon;
  final Widget? Function(BuildContext context, Bench bench)? emptyAction;
  final List<Widget> Function(BuildContext context, Bench bench, ListPage? page)? actions;
  final List<Widget> Function(BuildContext context, Bench bench)? filters;
  final List<Col<Json>> columns;
  final Widget Function(BuildContext context, Json row)? leading;
  final String Function(Json row) labelOf;
  final String Function(Json row)? groupOf;
  final double panelWidth;

  /// The record is a whole file, so it takes the room beside its list.
  final bool wide;

  /// The same, decided by what the panel shows.
  final bool Function(Bench bench)? wideFor;
  final Widget? Function(BuildContext context, Bench bench, ListPage? page)? intro;

  /// What can be done to several rows at once. Turns on row selection.
  final List<Widget> Function(BuildContext context, Bench bench, Set<String> ids)? bulk;
  final List<CsvCol>? csv;
  final String? csvName;
  final Widget? above;

  /// The same rows as cards, offered as a second view.
  final Widget Function(BuildContext context, Json row, VoidCallback open)? gallery;

  /// The open panel. [id] is null while creating, [row] is null when the
  /// record is not among the loaded rows.
  final Widget? Function(BuildContext context, Bench bench, String? id, Json? row) panel;

  @override
  Widget build(BuildContext context) => LScopedView<Bench>.put(
    () => Bench(
      context.session,
      context.nav,
      base: base,
      load: load,
      topics: topics,
      byPath: byPath,
      defaults: defaults,
    ),
    key: ValueKey(base),
    builder: _view,
  );

  Widget _view(BuildContext context, Bench bench) {
    final status = bench.page();
    final page = status.lastValue;
    final id = bench.selectedId;
    final action = bench.action;
    final loading = status.isWaiting;
    final t = context.t;

    final side = action != null || id != null ? panel(context, bench, id, bench.selected) : null;
    final checked = bench.checked;

    final Widget body;
    if (status case LxError(:final error)) {
      body = forbidden(error)
          ? EmptyState(
              icon: Icons.lock_outline,
              title: t('No access', 'Accès refusé'),
              detail: describeRead(error, t),
            )
          : FailedState(message: describeRead(error, t), retry: bench.refresh);
    } else if (page == null) {
      body = const LoadingState();
    } else if (page.items.isEmpty) {
      body = bench.filtered || page.offset > 0
          ? EmptyState(
              icon: Icons.filter_alt_off_outlined,
              title: t('Nothing matches these filters', 'Aucun résultat avec ces filtres'),
              action: OutlinedButton(
                onPressed: bench.clearFilters,
                child: Text(t('Clear filters', 'Effacer les filtres')),
              ),
            )
          : EmptyState(
              icon: emptyIcon,
              title: emptyTitle,
              detail: emptyDetail,
              action: emptyAction?.call(context, bench),
            );
    } else if (gallery != null && bench.filter('view') == 'cards') {
      body = LayoutBuilder(
        builder: (context, box) {
          final columns = (box.maxWidth / 176).floor().clamp(1, 8);
          return GridView.builder(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              mainAxisExtent: 208,
              crossAxisSpacing: Gap.md,
              mainAxisSpacing: Gap.md,
            ),
            itemCount: page.items.length,
            itemBuilder: (context, i) =>
                gallery!(context, page.items[i], () => bench.open(page.items[i])),
          );
        },
      );
    } else {
      body = RecordList<Json>(
        items: page.items,
        columns: columns,
        idOf: (row) => row.id,
        labelOf: labelOf,
        leading: leading,
        groupOf: groupOf,
        selectedId: id,
        dimmed: loading,
        onOpen: bench.open,
        checked: bulk == null ? null : checked,
        onCheck: bulk == null ? null : bench.check,
        sort: bench.filterOrNull('sort'),
        descending: bench.filter('dir') == 'desc',
        onSort: bench.sortBy,
      );
    }

    final banner = checked.isNotEmpty && bulk != null
        ? _BulkBar(
            count: checked.length,
            onClear: () => bench.check(const {}),
            actions: bulk!(context, bench, checked),
          )
        : intro?.call(context, bench, page);
    return Workbench(
      title: title,
      count: page?.total == null ? null : context.lang.number(page!.total!),
      description: description,
      panelWidth: panelWidth,
      wide: wideFor?.call(bench) ?? (wide && id != null),
      above: above,
      actions: [
        IconButton(
          tooltip: t('Refresh', 'Actualiser'),
          onPressed: loading ? null : bench.refresh,
          icon: const Icon(Icons.refresh),
        ),
        if (gallery != null)
          IconButton(
            tooltip: bench.filter('view') == 'cards'
                ? t('Show as a list', 'Afficher en liste')
                : t('Show photos', 'Afficher les photos'),
            onPressed: () =>
                bench.setFilter({'view': bench.filter('view') == 'cards' ? null : 'cards'}),
            icon: Icon(
              bench.filter('view') == 'cards' ? Icons.view_list_outlined : Icons.grid_view_outlined,
            ),
          ),
        if (csv != null)
          LWatch(
            () => IconButton(
              tooltip: t('Export as CSV', 'Exporter en CSV'),
              onPressed: bench.exporting() || page == null || page.items.isEmpty
                  ? null
                  : () => _export(context, bench),
              icon: bench.exporting() ? const Loader(size: 18) : const Icon(Icons.download),
            ),
          ),
        ...?actions?.call(context, bench, page),
      ],
      filters: [
        if (search != null)
          SearchField(
            value: bench.filter('q'),
            hint: search!,
            onChanged: (value) => bench.setFilter({'q': value.isEmpty ? null : value}),
          ),
        ...?filters?.call(context, bench),
        if (bench.filtered)
          TextButton(
            onPressed: bench.clearFilters,
            child: Text(t('Clear filters', 'Effacer les filtres')),
          ),
      ],
      body: banner == null
          ? body
          : LayoutBuilder(
              builder: (context, box) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // The list always keeps room, even with very large text.
                  ConstrainedBox(
                    constraints: BoxConstraints(maxHeight: box.maxHeight * .6),
                    child: SingleChildScrollView(child: banner),
                  ),
                  const SizedBox(height: Gap.md),
                  Expanded(
                    child: Align(alignment: Alignment.topCenter, child: body),
                  ),
                ],
              ),
            ),
      footer: page == null || (page.offset == 0 && !page.more)
          ? null
          : Pager(
              offset: page.offset,
              count: page.items.length,
              total: page.total,
              onPrevious: page.offset == 0 || loading
                  ? null
                  : () => bench.turnTo(page.offset - pageSize),
              onNext: !page.more || loading
                  ? null
                  : () => bench.turnTo(page.offset + page.items.length),
            ),
      panel: side,
      onClosePanel: action != null ? null : bench.close,
    );
  }

  Future<void> _export(BuildContext context, Bench bench) async {
    final messenger = ScaffoldMessenger.of(context);
    final t = context.lang.t;
    final day = now().toIso8601String().substring(0, 10);
    bench.exporting.value = true;
    try {
      final rows = await bench.everything();
      downloadCsv('${csvName ?? base.split('/').last}-$day.csv', [
        [for (final col in csv!) col.$1],
        for (final row in rows) [for (final col in csv!) col.$2(row)],
      ]);
      showToast(
        messenger,
        rows.length == 1
            ? t('1 row exported.', '1 ligne exportée.')
            : t('${rows.length} rows exported.', '${rows.length} lignes exportées.'),
      );
    } catch (error) {
      showToast(messenger, describeRead(error, t), tone: Tone.warn);
    } finally {
      if (!bench.isClosed) bench.exporting.value = false;
    }
  }
}

class _BulkBar extends StatelessWidget {
  const _BulkBar({required this.count, required this.onClear, required this.actions});
  final int count;
  final VoidCallback onClear;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    container: true,
    child: Container(
      padding: const EdgeInsets.fromLTRB(Gap.md, 6, 6, 6),
      decoration: BoxDecoration(
        color: context.ed.tint,
        borderRadius: BorderRadius.circular(Corner.control),
      ),
      child: Wrap(
        spacing: Gap.sm,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            context.t('$count selected', count == 1 ? '1 sélectionné' : '$count sélectionnés'),
            style: context.type.titleSmall!.copyWith(color: context.ed.onTint),
          ),
          const SizedBox(width: Gap.xs),
          ...actions,
          TextButton(
            onPressed: onClear,
            child: Text(context.t('Clear selection', 'Désélectionner')),
          ),
        ],
      ),
    ),
  );
}

/// Shown when a link names a record the list does not hold.
class MissingRecord extends StatelessWidget {
  const MissingRecord(this.bench, {super.key});
  final Bench bench;

  @override
  Widget build(BuildContext context) => LWatch(
    () => Inspector(
      title: context.t('Record', 'Fiche'),
      onClose: bench.close,
      child: bench.page().lastValue == null && bench.page().isWaiting
          ? const LoadingState()
          : Notice(
              context.t(
                'This record is not in the list. It may have been removed, or your filters may hide it.',
                'Cet élément n’est pas dans la liste. Il a peut-être été supprimé ou vos filtres le masquent.',
              ),
              tone: Tone.warn,
            ),
    ),
  );
}

/// A form in the panel. It says what happened once the change is confirmed.
class FormPanel extends StatelessWidget {
  const FormPanel({
    super.key,
    required this.title,
    required this.submit,
    required this.items,
    required this.onSubmit,
    required this.onClose,
    this.onDone,
    this.done,
    this.subtitle,
    this.leading,
    this.danger = false,
    this.allowUnchanged = true,
    this.draft,
  });

  /// A form opened over a list or a record of [bench].
  FormPanel.on(
    Bench bench, {
    super.key,
    required this.title,
    required this.submit,
    required this.items,
    required this.onSubmit,
    VoidCallback? onDone,
    this.done,
    this.subtitle,
    this.leading,
    this.danger = false,
    this.allowUnchanged = true,
    this.draft,
  }) : onClose = bench.endAction,
       onDone = onDone ?? bench.finish;

  final String title, submit;
  final Widget? subtitle, leading;
  final List<FormItem> items;

  /// Sends the change. Whatever it throws is explained in the form.
  final Future<void> Function(FormValues values) onSubmit;
  final VoidCallback onClose;
  final VoidCallback? onDone;

  /// The confirmation shown once the panel closes.
  final String? done;
  final bool danger, allowUnchanged;
  final String? draft;

  @override
  Widget build(BuildContext context) {
    final messenger = ScaffoldMessenger.of(context);
    return Inspector(
      title: title,
      subtitle: subtitle,
      leading: leading,
      scroll: false,
      onClose: () async {
        if (await context.drafts.confirmLeave(context)) onClose();
      },
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          // A form over a whole file keeps lines short enough to read.
          constraints: const BoxConstraints(maxWidth: 640),
          child: PanelForm(
            items: items,
            submit: submit,
            danger: danger,
            allowUnchanged: allowUnchanged,
            draft: draft,
            onCancel: onClose,
            onDone: () {
              if (done != null) showToast(messenger, done!);
              (onDone ?? onClose)();
            },
            onSubmit: (values) => context.attempt(() => onSubmit(values)),
          ),
        ),
      ),
    );
  }
}

/// A link to another page, written as what is found there.
class PanelLink extends StatelessWidget {
  const PanelLink({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.detail,
    this.trailing,
  });

  final IconData icon;
  final String label;
  final String? detail;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    link: true,
    child: InkWell(
      borderRadius: BorderRadius.circular(Corner.control),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
        child: Row(
          children: [
            Icon(icon, size: 19, color: context.ed.primary),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: context.type.labelMedium),
                  if (detail != null) Text(detail!, style: context.type.labelSmall),
                ],
              ),
            ),
            trailing ?? Icon(Icons.arrow_forward, size: 16, color: context.ed.muted),
          ],
        ),
      ),
    ),
  );
}

/// Remembers which optional columns a person wants in one list.
Set<String>? savedColumns(String list) => preference('columns-$list')?.split(',').toSet();
void saveColumns(String list, Set<String> columns) => remember('columns-$list', columns.join(','));

/// Runs a change from a button and says how it went.
Future<bool> runNow(
  BuildContext context,
  Future<void> Function() change, {
  required String done,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final error = await context.attempt(change);
  if (error != '') {
    showToast(messenger, error ?? done, tone: error == null ? Tone.neutral : Tone.danger);
  }
  return error == null;
}

/// Lets a person choose which optional columns a list shows.
class ColumnPicker extends StatelessWidget {
  const ColumnPicker({
    super.key,
    required this.options,
    required this.shown,
    required this.onChanged,
  });

  final Map<String, String> options;
  final Set<String> shown;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) => Popover(
    width: 280,
    anchor: (context, toggle, open) => OutlinedButton.icon(
      onPressed: toggle,
      icon: const Icon(Icons.view_column_outlined, size: 18),
      label: Text(context.t('Columns', 'Colonnes')),
    ),
    content: (context, close) => ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 420),
      child: SingleChildScrollView(
        child: _ColumnChoices(options: options, shown: shown, onChanged: onChanged),
      ),
    ),
  );
}

class _ColumnChoices extends StatefulWidget {
  const _ColumnChoices({required this.options, required this.shown, required this.onChanged});
  final Map<String, String> options;
  final Set<String> shown;
  final ValueChanged<Set<String>> onChanged;

  @override
  State<_ColumnChoices> createState() => _ColumnChoicesState();
}

class _ColumnChoicesState extends State<_ColumnChoices> with LevitStateMixin {
  late final _shown = own(LxVar<Set<String>>(widget.shown));

  @override
  Widget build(BuildContext context) => LWatch(
    () => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final e in widget.options.entries)
          CheckboxListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 6),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(e.value, style: context.type.bodyMedium),
            value: _shown().contains(e.key),
            onChanged: (on) {
              final next = {..._shown.value};
              on ?? false ? next.add(e.key) : next.remove(e.key);
              _shown.value = next;
              widget.onChanged(next);
            },
          ),
      ],
    ),
  );
}

/// A record that could not be opened, with the way back to its list.
class ReadFailure extends StatelessWidget {
  const ReadFailure(this.bench, this.error, this.retry, {super.key});
  final Bench bench;
  final Object error;
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Inspector(
    title: context.t('Record', 'Fiche'),
    onClose: bench.close,
    child: missing(error)
        ? Notice(
            context.t('This record no longer exists.', 'Cette fiche n’existe plus.'),
            tone: Tone.warn,
          )
        : forbidden(error) || error is Refusal
        ? Notice(describeRead(error, context.t), tone: Tone.warn)
        : FailedState(message: describeRead(error, context.t), retry: retry),
  );
}

/// Reads what a form starts from before showing it. The read happens once, so
/// a change elsewhere never replaces what is being typed.
class FormRead<T> extends StatelessWidget {
  const FormRead(this.bench, {super.key, required this.load, required this.builder});
  final Bench bench;
  final Future<T> Function() load;
  final Widget Function(BuildContext context, T value) builder;

  @override
  Widget build(BuildContext context) => Reads<T>(
    key: ValueKey((bench.selectedId, bench.action, bench.subject)),
    load: load,
    waiting: Inspector(title: '', onClose: bench.endAction, child: const LoadingState()),
    failed: (context, error, retry) => Inspector(
      title: context.t('Not available', 'Indisponible'),
      onClose: bench.endAction,
      child: forbidden(error) || error is Refusal
          ? Notice(describeRead(error, context.t), tone: Tone.warn)
          : FailedState(message: describeRead(error, context.t), retry: retry),
    ),
    builder: builder,
  );
}
