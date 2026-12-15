import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:go_router/go_router.dart';
import '../session.dart';
import '../routing/routes.dart';
import '../shared/widgets/components.dart';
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
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: SizedBox(
            width: 520,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 14,
              children: [if (note != null) Text(note), facts(s, data)],
            ),
          ),
          actions: [
            TextButton(
              autofocus: true,
              onPressed: () => Navigator.pop(ctx),
              child: Text(t('Close', 'Fermer')),
            ),
          ],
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

  Widget heading(String title) =>
      Text(title, style: Theme.of(context).textTheme.titleLarge);
  Widget row(List<Widget> items) => Wrap(
    spacing: 10,
    runSpacing: 10,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: items,
  );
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
  Widget tabs(Map<String, String> values) => row([
    for (final e in values.entries)
      ChoiceChip(
        label: Text(e.value),
        selected: tab == e.key,
        onSelected: (_) => go({'tab': e.key}, clear: true),
      ),
  ]);
  Widget search({List<Widget> extra = const []}) {
    return row([
      SizedBox(
        width: 300,
        child: TextFormField(
          key: ValueKey(q['q']),
          initialValue: q['q'],
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            labelText: t('Search', 'Rechercher'),
          ),
          onFieldSubmitted: (v) =>
              go({'q': v.trim().isEmpty ? null : v.trim(), 'offset': null}),
        ),
      ),
      ...extra,
      TextButton(
        onPressed: () => go({'tab': q['tab']}, clear: true),
        child: Text(t('Clear all', 'Tout effacer')),
      ),
    ]);
  }

  List<Json> rows(Json data) => (data['items'] as List? ?? []).cast<Json>();
  Widget badge(dynamic status) {
    final c = Theme.of(context).colorScheme;
    final bad = [
      'suspended',
      'revoked',
      'failed',
      'denied',
      'dead',
      'expired',
    ].contains(status);
    return Align(
      alignment: Alignment.centerLeft,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: bad ? c.errorContainer : c.primaryContainer,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Text(
            label(s, status),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: bad ? c.onErrorContainer : c.onPrimaryContainer,
            ),
          ),
        ),
      ),
    );
  }

  Widget table(
    Json data,
    List<String> columns,
    List<Widget> Function(Json) cells, {
    bool paginate = true,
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
    return Panel(
      children: [
        if (records.isEmpty)
          Text(t('No matching records.', 'Aucun résultat.'))
        else
          LayoutBuilder(
            builder: (ctx, box) {
              final wide = box.maxWidth >= columns.length * 142;
              final c = Theme.of(ctx).colorScheme;
              Widget line(List<Widget> content, {bool header = false}) =>
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: wide
                        ? Row(
                            children: [
                              for (final (index, cell) in content.indexed)
                                Expanded(
                                  flex:
                                      index == 0 || index == columns.length - 1
                                      ? 3
                                      : 2,
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: cell,
                                  ),
                                ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 10,
                            children: [
                              for (final (index, cell) in content.indexed) ...[
                                if (index > 0 && index < columns.length - 1)
                                  Text(
                                    columns[index],
                                    style: Theme.of(ctx).textTheme.labelSmall,
                                  ),
                                cell,
                              ],
                            ],
                          ),
                  );
              return Column(
                children: [
                  if (wide)
                    line([
                      for (final col in columns)
                        Text(
                          col,
                          style: TextStyle(
                            color: c.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ]),
                  for (final item in records) ...[
                    Divider(color: c.outlineVariant),
                    line(cells(item)),
                  ],
                ],
              );
            },
          ),
        if (paginate && (offset > 0 || hasNext))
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final item = menu.firstWhere((i) => i.$1 == path);
    return SelectionArea(
      child: SingleChildScrollView(
        key: PageStorageKey(path),
        padding: EdgeInsets.all(
          MediaQuery.sizeOf(context).width < 600 ? 14 : 30,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1460),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 18,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        t(item.$2, item.$3),
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                    IconButton(
                      onPressed: refresh,
                      tooltip: t('Refresh', 'Actualiser'),
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),

                LWatch(() {
                  final status = controller.result.value;
                  if (status is LxError<Json>) {
                    return Panel(
                      children: [
                        problem(context, message(s, status.error)),
                        action(t('Retry', 'Réessayer'), refresh),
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
                      if (active &&
                          identical(controller.result.value, status)) {
                        unawaited(openSelection(data, id));
                      }
                    });
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 18,
                    children: content(data),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
