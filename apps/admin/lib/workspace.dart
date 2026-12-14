part of 'main.dart';

class Workspace extends StatefulWidget {
  const Workspace({
    super.key,
    required this.uri,
    required this.user,
    required this.session,
  });
  final Uri uri;
  final Operator user;
  final AdminSession session;
  @override
  State<Workspace> createState() => WorkspaceState();
}

class WorkspaceState extends State<Workspace> {
  AdminSession get s => widget.session;
  api.PlatformClient get client => s.client;
  bool can(String key) => widget.user.can(key);
  String t(String en, String fr) => s.t(en, fr);
  String get path => widget.uri.path;
  Map<String, String> get q => widget.uri.queryParameters;
  String get tab => switch (path) {
    '/tenants' =>
      can('INVITATION_READ') &&
              (q['tab'] == 'invitations' ||
                  !can('SCHOOL_READ') && !can('ORGANIZATION_READ'))
          ? 'invitations'
          : 'schools',
    '/support' => q['tab'] == 'access' ? 'access' : 'cases',
    '/settings' => q['tab'] == 'schools' ? 'schools' : 'platform',
    '/operations' =>
      q['tab'] ??
          (can('NOTIFICATION_LOG_READ')
              ? 'notifications'
              : can('OPERATIONS_READ')
              ? 'jobs'
              : 'accounts'),
    _ => '',
  };
  int get offset => math.max(0, int.tryParse(q['offset'] ?? '') ?? 0);
  Json get paging => {
    'limit': 25,
    'offset': offset,
    if (q['q']?.trim().isNotEmpty == true) 'search': q['q']!.trim(),
  };
  int days = 7;
  int revision = 0;
  String? opened;
  BuildContext? modal;
  Json? inspected;
  bool auditPending = false;
  late Future<Json> pending;
  @override
  void initState() {
    super.initState();
    pending = load();
  }

  @override
  void didUpdateWidget(Workspace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uri == widget.uri) return;
    String key(Uri uri) => Uri(
      queryParameters: {...uri.queryParameters}
        ..removeWhere(
          (k, _) => [
            'detail',
            'delivery',
            'operator',
            'modal',
            'modalTarget',
          ].contains(k),
        ),
    ).toString();
    if (key(oldWidget.uri) != key(widget.uri)) {
      revision++;
      pending = load();
      inspected = null;
    }
    if (opened != selection && modal?.mounted == true) {
      final previous = modal!;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (previous.mounted) Navigator.of(previous).pop();
      });
    }
  }

  String? get selection =>
      q['detail'] ??
      q['operator'] ??
      q['delivery'] ??
      (q['modal'] == 'edit-settings' ? q['modalTarget'] : null);
  Future<Json> load() async {
    switch (path) {
      case '/':
        return overviewData();
      case '/tenants':
        return directoryData();
      case '/users':
        return {
          'items': (await client.list())
              .where(
                (u) => u.email.toLowerCase().contains(
                  (q['q'] ?? '').toLowerCase(),
                ),
              )
              .toList(),
        };
      case '/settings':
        return client.getSettings({});
      case '/integrations':
        return client.listIntegrations({
          ...paging,
          if (q['schoolId']?.isNotEmpty == true) 'schoolId': q['schoolId'],
        });
      case '/support':
        return tab == 'cases'
            ? client.listSupportCases({
                ...paging,
                'unresolved': q['unresolved'] == 'true',
              })
            : client.listSupportGrants(paging);
      case '/operations':
        if (tab == 'notifications' && can('NOTIFICATION_LOG_READ')) {
          return client.listNotificationDeliveries({
            'limit': 25,
            'offset': offset,
            ...filters(q, tab),
          });
        }
        if (tab == 'jobs' && can('OPERATIONS_READ')) {
          return client.listOperations({...paging, ...filters(q, tab)});
        }
        return {};
      case '/activity':
        return client.listActivity({...paging, ...filters(q, 'activity')});
      case '/account':
        final result = await s.auth.security();
        if (result.error != null) throw result.error!;
        return result.data!.toJson();
    }
    return {};
  }

  void updateWorkspace(VoidCallback update) => setState(update);
  void refresh() {
    if (mounted && s.actor == widget.user) {
      setState(() {
        revision++;
        pending = load();
      });
    }
  }

  void go(Map<String, String?> changes, {bool clear = false}) {
    final params = clear ? <String, String>{} : {...q};
    for (final e in changes.entries) {
      if (e.value == null) {
        params.remove(e.key);
      } else {
        params[e.key] = e.value!;
      }
    }
    context.go(
      Uri(
        path: path,
        queryParameters: params.isEmpty ? null : params,
      ).toString(),
    );
  }

  Future<T?> dialog<T>(Widget child, {bool dismissible = true}) async {
    if (!mounted || s.actor != widget.user) return null;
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
          modal = ctx;
          return LWatch(() {
            if (s.actor != widget.user) {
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
      modal = null;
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

  Future<void> openSelection(Json data, String id) async {
    if (!mounted || selection != id || opened != null) return;
    opened = id;
    try {
      if (path == '/settings') {
        if (can('SETTINGS_MANAGE')) await editSettings(data, id);
      } else if (path == '/operations' &&
          tab == 'notifications' &&
          can('NOTIFICATION_LOG_READ')) {
        final result = await client.inspectNotificationDelivery({
          'deliveryId': id,
          if (q['schoolId'] != null) 'schoolId': q['schoolId'],
        });
        if (mounted && selection == id) {
          await details(t('Delivery details', 'Détails de l’envoi'), result);
        }
      } else {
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
    } catch (e) {
      notify(message(s, e));
    } finally {
      opened = null;
      if (mounted && s.actor == widget.user && selection == id) {
        go({
          'detail': null,
          'operator': null,
          'delivery': null,
          'modal': null,
          'modalTarget': null,
        });
      }
    }
  }

  void notify(String text) {
    if (mounted && s.actor == widget.user) {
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
        owner: this,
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
    if (!mounted || s.actor != widget.user || result == null) return null;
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

  List<Widget> content(Json data) => switch (path) {
    '/' => overview(data),
    '/tenants' => directory(data),
    '/users' => operators(data),
    '/settings' => settings(data),
    '/integrations' => integrations(data),
    '/support' => support(data),
    '/operations' => operations(data),
    '/activity' => activity(data),
    _ => [
      Panel(
        children: [
          heading(widget.user.email),
          Text(
            '${t('Authenticator enabled', 'Application d’authentification activée')} · ${label(s, data['totpEnabled'])}',
          ),
          Text(
            '${t('Authenticator required', 'Application d’authentification obligatoire')} · ${label(s, data['totpRequired'])}',
          ),
          row(preferences(s)),
          ApiSettings(s),
        ],
      ),
    ],
  };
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
                FutureBuilder<Json>(
                  future: pending,
                  builder: (ctx, snap) {
                    if (snap.connectionState != ConnectionState.done) {
                      return const LinearProgressIndicator();
                    }
                    if (snap.hasError) {
                      return Panel(
                        children: [
                          problem(ctx, message(s, snap.error!)),
                          action(t('Retry', 'Réessayer'), refresh),
                        ],
                      );
                    }
                    final data = snap.requireData;
                    final id = selection;
                    if (id != null && opened == null) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        openSelection(data, id);
                      });
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 18,
                      children: content(data),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
