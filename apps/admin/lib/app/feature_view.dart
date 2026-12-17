import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../design/edaya.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:go_router/go_router.dart';
import '../session.dart';
import '../routing/routes.dart';
import '../shared/widgets/components.dart';
import '../shared/widgets/admin_grid.dart';
import '../shared/localization/labels.dart';
import '../shared/editors/editor.dart';
import '../stub.dart' if (dart.library.js_interop) '../browser.dart' as browser;
import 'workspace_controller.dart';

class FeaturePage<C extends FeatureController> extends StatefulWidget {
  const FeaturePage(this.controller, this.location, this.view, {super.key});
  final C controller;
  final AdminLocation location;
  final FeatureView<C> Function() view;
  @override
  // The injected constructor creates a fresh feature-specific State.
  // ignore: no_logic_in_create_state
  FeatureView<C> createState() => view();
}

/// Only Flutter overlay and focus handles live here. The route scope owns
/// all data and tasks, even while an overlay borrows the page's scope.
abstract class FeatureView<C extends FeatureController>
    extends State<FeaturePage<C>> {
  C get controller => widget.controller;
  AdminSession get s => controller.workspace.session;
  Operator get user => controller.workspace.user;
  AdminLocation get location => widget.location;
  Uri get uri => location.uri;
  bool can(String key) => user.can(key);
  String t(String en, String fr) => s.t(en, fr);
  String get path => location.path;
  String get tab => location.tab;
  Map<String, String> get q => location.q;
  int get offset => location.offset;
  String? get selection => location.selection;
  bool get active => mounted && controller.current;
  List<Widget> content(Json data);
  void refresh() => unawaited(controller.refresh());
  void go(Map<String, String?> changes, {bool clear = false}) {
    if (active) context.go(location.change(changes, clear: clear).toString());
  }

  Object? _opening;
  BuildContext? modal;
  ModalRoute<dynamic>? _dialogRoute;
  @override
  void didUpdateWidget(FeaturePage<C> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location.selection != selection) {
      _opening = null;
      _dismissOverlay();
      controller.taskEngine.cancel('selection');
    }
  }

  void _dismissOverlay() {
    final route = _dialogRoute;
    if (route == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (route.isActive) route.navigator?.removeRoute(route);
    });
  }

  @override
  void dispose() {
    _opening = null;
    _dismissOverlay();
    super.dispose();
  }

  Future<T?> dialog<T>(Widget child, {bool dismissible = true}) async {
    if (!active) return null;
    BuildContext? openedContext;
    final previous = FocusManager.instance.primaryFocus;
    // Browser accessibility mode can move DOM focus to the body while the
    // semantics tree for a new route is being installed.
    final stopListening = browser.listenForEscape(() {
      final ctx = modal;
      if (!dismissible ||
          ctx == null ||
          !ctx.mounted ||
          ModalRoute.of(ctx)?.isCurrent != true) {
        return;
      }
      unawaited(Navigator.of(ctx).maybePop());
    });
    try {
      return await showLevitDialog<T>(
        context: context,
        barrierDismissible: dismissible,
        builder: (ctx) {
          modal = openedContext = ctx;
          _dialogRoute = ModalRoute.of(ctx);
          return LWatch(() {
            if (!active) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (ctx.mounted) Navigator.pop(ctx);
              });
              return const SizedBox.shrink();
            }
            return child;
          });
        },
      );
    } finally {
      stopListening();
      if (identical(modal, openedContext)) {
        modal = null;
        _dialogRoute = null;
      }
      if (mounted &&
          previous?.context?.mounted == true &&
          previous!.canRequestFocus) {
        previous.requestFocus();
      }
    }
  }

  Future<void> details(String title, Json data, {String? note}) async {
    await dialog<void>(
      Builder(
        builder: (ctx) => Dialog(
          insetPadding: const EdgeInsets.all(Desk.group),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: Desk.maxForm + Desk.section * 2,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(Desk.section),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: Desk.inset,
                      children: [
                        Semantics(
                          header: true,
                          namesRoute: true,
                          child: Text(
                            title,
                            style: Theme.of(ctx).dialogTheme.titleTextStyle,
                          ),
                        ),
                        if (note != null) Text(note),
                        facts(s, data),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Desk.group,
                    vertical: Desk.related,
                  ),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      autofocus: true,
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(t('Close', 'Fermer')),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> showSelected(Json data, String id) async {
    final row = rows(data).where((r) => r['id'] == id).firstOrNull;
    if (row != null) {
      await details(
        '${row['name'] ?? row['email'] ?? row['subject'] ?? row['clientId'] ?? row['action'] ?? t('Details', 'Détails')}',
        row,
        note: row['sparkManaged'] == true
            ? t(
                'Credential changes and policy controls are blocked for Spark.',
                'Les modifications des accès et règles Spark sont bloquées.',
              )
            : null,
      );
    } else {
      notify(t('Record unavailable', 'Enregistrement indisponible'));
    }
  }

  Future<void> openSelection(Json data, String id) async {
    if (!active || selection != id || _opening != null) return;
    final handle = _opening = Object();
    try {
      await showSelected(data, id);
    } catch (e) {
      if (identical(handle, _opening)) notify(message(s, e));
    } finally {
      if (mounted && identical(handle, _opening) && active && selection == id) {
        _opening = null;
        Router.neglect(context, () => context.go(location.listUri.toString()));
      }
    }
  }

  void notify(String text) {
    if (active) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<Json?> edit(
    String action,
    String title,
    String permission,
    Inputs fields,
    Json Function(Draft) payload,
    Future<Json> Function(Json) send, {
    Json initial = const {},
    String? submit,
    bool guard = false,
    bool reload = true,
  }) async {
    if (!can(permission)) return null;
    final result = await dialog<Json>(
      Editor(
        owner: controller,
        title: title,
        permission: permission,
        fields: fields,
        initial: initial,
        action: action,
        payload: payload,
        send: send,
        guard: guard,
        submit: submit ?? t('Confirm', 'Confirmer'),
      ),
    );
    if (!active || result == null) return null;
    if (reload) refresh();
    return result;
  }

  Widget? get primaryAction => null;

  Widget createButton(String title, VoidCallback onPressed) =>
      FilledButton.icon(
        icon: const Icon(Icons.add, size: Desk.icon),
        onPressed: onPressed,
        label: Text(title),
      );

  Widget heading(String title) =>
      Text(title, style: Theme.of(context).textTheme.titleLarge);
  Widget row(List<Widget> items) => DeskGroup(items);
  Widget action(String text, VoidCallback call, {bool primary = false}) =>
      primary
      ? FilledButton(onPressed: call, child: Text(text))
      : OutlinedButton(onPressed: call, child: Text(text));
  Widget view(Json item) => RecordButton(
    text: t('View', 'Voir'),
    select: () => go({
      path == '/users'
              ? 'operator'
              : tab == 'notifications'
              ? 'delivery'
              : 'detail':
          item['id'],
    }),
  );
  Widget recordActions(
    Json item,
    List<(String, VoidCallback)> actions, {
    bool showView = true,
  }) {
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (showView) view(item),
        if (actions.isNotEmpty)
          PopupMenuButton<int>(
            tooltip: t('More actions', 'Autres actions'),
            icon: const Icon(Icons.more_horiz, size: 18),
            onSelected: (index) => actions[index].$2(),
            itemBuilder: (_) => [
              for (final (index, entry) in actions.indexed)
                PopupMenuItem(value: index, child: Text(entry.$1)),
            ],
          ),
      ],
    );
  }

  Widget tabs(Map<String, String> values) => DeskTabs(
    values: values,
    selected: tab,
    onSelected: (key) => go({'tab': key}, clear: true),
  );

  Widget search({
    required String label,
    String? caption,
    double pairedWidth = Desk.facet,
    List<Widget> extra = const [],
  }) {
    return LayoutBuilder(
      builder: (ctx, box) {
        final stacked =
            Desk.stackFilters(box.maxWidth, MediaQuery.textScalerOf(ctx)) ||
            (caption != null &&
                box.maxWidth < Desk.search + Desk.related + pairedWidth);
        return Wrap(
          spacing: Desk.related,
          runSpacing: caption == null ? Desk.related : Desk.group,
          crossAxisAlignment: caption != null
              ? WrapCrossAlignment.start
              : WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: stacked ? box.maxWidth : Desk.search,
              child: DeskSearch(
                key: ValueKey(q['q']),
                initial: q['q'] ?? '',
                label: label,
                caption: caption,
                submit: (v) => go({
                  'q': v.trim().isEmpty ? null : v.trim(),
                  'offset': null,
                  'previous': null,
                }),
              ),
            ),
            for (final child in extra)
              if (caption != null && stacked)
                SizedBox(width: box.maxWidth, child: child)
              else
                child,
            if (q.keys.any((key) => key != 'tab'))
              TextButton.icon(
                onPressed: () => go({'tab': q['tab']}, clear: true),
                icon: const Icon(Icons.clear_all),
                label: Text(t('Clear all', 'Tout effacer')),
              ),
          ],
        );
      },
    );
  }

  List<Json> rows(Json data) => (data['items'] as List? ?? []).cast<Json>();
  Widget recordIdentity(String title, String detail) => Column(
    mainAxisSize: MainAxisSize.min,
    spacing: Desk.micro,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Tooltip(
        message: title,
        excludeFromSemantics: true,
        child: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
      if (detail.isNotEmpty)
        Tooltip(
          message: detail,
          excludeFromSemantics: true,
          child: Text(
            detail,
            style: Theme.of(context).textTheme.bodySmall,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
    ],
  );
  Widget badge(dynamic status) {
    final tone = switch (status) {
      'suspended' ||
      'revoked' ||
      'failed' ||
      'denied' ||
      'dead' ||
      'expired' => DeskTone.danger,
      'active' ||
      'succeeded' ||
      'delivered' ||
      'completed' ||
      'approved' => DeskTone.success,
      'pending' || 'uncertain' || 'retryable' => DeskTone.warning,
      'in-progress' => DeskTone.info,
      _ => DeskTone.neutral,
    };
    return DeskStatus(label(s, status), tone: tone);
  }

  Widget table(
    Json data,
    List<DeskColumn> columns,
    List<Widget> Function(Json) cells, {
    required List<Object?> Function(Json) sortValues,
    bool paginate = true,
    Widget? tools,
    Widget? expandedTools,
  }) {
    final records = rows(data);
    final next = data['nextOffset'] as int?;
    final hasNext = tab == 'notifications'
        ? next != null
        : data['total'] == null
        ? records.length == 25
        : offset + records.length < data['total'];
    final prev = (q['previous'] ?? '')
        .split(',')
        .where((v) => int.tryParse(v) != null)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (records.isEmpty && tools != null) tools,
        if (records.isEmpty && expandedTools != null) expandedTools,
        if (records.isEmpty)
          DeskEmpty(
            switch ((path, tab)) {
              ('/tenants', 'schools') => t(
                'No schools found.',
                'Aucune école trouvée.',
              ),
              ('/tenants', _) => t(
                'No invitations found.',
                'Aucune invitation trouvée.',
              ),
              ('/integrations', _) => t(
                'No integrations found.',
                'Aucune intégration trouvée.',
              ),
              ('/support', 'cases') => t(
                'No cases found.',
                'Aucun dossier trouvé.',
              ),
              ('/support', _) => t(
                'No temporary access found.',
                'Aucun accès temporaire trouvé.',
              ),
              ('/operations', 'notifications') => t(
                'No deliveries found.',
                'Aucun envoi trouvé.',
              ),
              ('/operations', _) => t(
                'No jobs found.',
                'Aucune tâche trouvée.',
              ),
              ('/activity', _) => t(
                'No activity found.',
                'Aucune activité trouvée.',
              ),
              _ => t('No operators found.', 'Aucun opérateur trouvé.'),
            },
            action: q.keys.any((key) => key != 'tab')
                ? action(
                    t('Reset filters', 'Réinitialiser les filtres'),
                    () => go({'tab': q['tab']}, clear: true),
                  )
                : null,
          )
        else
          LayoutBuilder(
            builder: (ctx, box) {
              if (DeskGridLayout(
                columns,
                box.maxWidth,
                MediaQuery.textScalerOf(ctx),
              ).fits) {
                return AdminGrid(
                  key: ValueKey((
                    data,
                    s.locale,
                    Theme.of(ctx).colorScheme,
                    columns.length,
                  )),
                  tools: tools,
                  expandedTools: expandedTools,
                  session: s,
                  columns: columns,
                  records: records,
                  cells: cells,
                  sortValues: sortValues,
                  paged: paginate && (offset > 0 || hasNext),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ?tools,
                  ?expandedTools,
                  const SizedBox(height: Desk.related),
                  for (final item in records) ...[
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: Desk.inset),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: Desk.related,
                        children: [
                          for (final (index, cell) in cells(item).indexed)
                            if (index == 0)
                              DefaultTextStyle.merge(
                                style: DeskGridCell.style(ctx, identity: true),
                                child: cell,
                              )
                            else if (columns[index].$2 == DeskField.actions)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: cell,
                              )
                            else
                              recordFact(
                                columns[index].$1,
                                DefaultTextStyle.merge(
                                  style: DeskGridCell.style(
                                    ctx,
                                    numeric:
                                        columns[index].$2 == DeskField.number,
                                  ),
                                  child: cell,
                                ),
                              ),
                        ],
                      ),
                    ),
                  ],
                  const Divider(height: 1),
                  DeskGridSummary(
                    resultSummary(
                      s,
                      records.length,
                      paginate && (offset > 0 || hasNext),
                    ),
                    compact: true,
                  ),
                ],
              );
            },
          ),
        if (paginate && (offset > 0 || hasNext)) ...[
          row([
            if (offset > 0)
              action(
                t('Previous', 'Précédent'),
                () => go({
                  'offset': prev.isEmpty
                      ? '${math.max(0, offset - 25)}'
                      : prev.removeLast(),
                  'previous': prev.isEmpty ? null : prev.join(','),
                }),
              ),
            if (records.isNotEmpty)
              Text('${offset + 1} – ${offset + records.length}'),
            if (hasNext)
              action(
                t('Next', 'Suivant'),
                () => go({
                  'offset': '${next ?? offset + 25}',
                  if (next != null) 'previous': [...prev, '$offset'].join(','),
                }),
              ),
          ]),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = menu.firstWhere((i) => i.$1 == path);
    return SelectionArea(
      child: SingleChildScrollView(
        key: PageStorageKey(path),
        child: DeskPage(
          title: t(item.$2, item.$3),
          reading: path == '/account' || path == '/settings',
          refresh: IconButton(
            onPressed: refresh,
            tooltip: t('Refresh', 'Actualiser'),
            icon: const Icon(Icons.refresh, size: Desk.icon),
          ),
          primary: primaryAction,
          body: LWatch(() {
            final status = controller.result.value;
            if (status is LxError<Json>) {
              return Panel(
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: Theme.of(context).colorScheme.error,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: problem(context, message(s, status.error)),
                      ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: action(t('Retry', 'Réessayer'), refresh),
                  ),
                ],
              );
            }
            if (status is! LxSuccess<Json>) {
              return const LinearProgressIndicator();
            }
            final data = status.value;
            final id = selection;
            if (id != null && _opening == null) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (active && identical(controller.result.value, status)) {
                  unawaited(openSelection(data, id));
                }
              });
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Desk.group,
              children: content(data),
            );
          }),
        ),
      ),
    );
  }
}
