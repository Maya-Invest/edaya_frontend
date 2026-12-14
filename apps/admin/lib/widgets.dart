part of 'main.dart';

class Panel extends StatelessWidget {
  const Panel({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    borderRadius: BorderRadius.circular(18),
    child: Padding(
      padding: EdgeInsets.all(MediaQuery.sizeOf(context).width < 600 ? 16 : 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: children,
      ),
    ),
  );
}

Widget problem(BuildContext ctx, String text) => Semantics(
  liveRegion: true,
  child: Text(text, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
);
String message(AdminSession s, Object e) {
  if (e is api.ApiError) {
    final code = e.body is Map ? (e.body as Map)['code'] : null;
    if (e.status == 409 && code == 'ADMIN_REVISION_CONFLICT') {
      return s.t(
        'Settings changed since you opened this page. Your changes have been kept. Close and reload before editing again.',
        'Les paramètres ont changé. Vos modifications sont conservées. Fermez et rechargez avant de modifier.',
      );
    }
    if (e.status == 409) {
      return s.t(
        'The record has changed. Your draft is still here. Reload the latest version before saving.',
        'La fiche a changé. Votre brouillon est conservé. Actualisez la fiche avant d’enregistrer.',
      );
    }
    if (code is String && RegExp(r'^[a-zA-Z_0-9]+$').hasMatch(code)) {
      return code;
    }
  }
  if (e is FormatException) return e.message;
  return s.t(
    'Request failed. Please retry.',
    'Échec de la demande. Réessayez.',
  );
}

Widget choice(
  String title,
  String value,
  Map<String, String> items,
  ValueChanged<String> changed,
) => DropdownButtonFormField<String>(
  key: ValueKey((title, value)),
  initialValue: items.containsKey(value) ? value : null,
  isExpanded: true,
  decoration: InputDecoration(labelText: title),
  items: [
    for (final e in items.entries)
      DropdownMenuItem(
        value: e.key,
        child: Text(e.value, overflow: TextOverflow.ellipsis),
      ),
  ],
  onChanged: (v) {
    if (v != null) changed(v);
  },
);

Widget facts(AdminSession s, Json data) {
  String format(dynamic value) {
    if (value == null) return '—';
    if (value is String && RegExp(r'^\d{4}-\d\d-\d\dT').hasMatch(value)) {
      return timestamp(value);
    }
    if (value is List) return value.map(format).join('\n');
    if (value is Map) {
      return value.entries
          .map((e) => '${label(s, e.key)} · ${format(e.value)}')
          .join('\n');
    }
    return label(s, value);
  }

  return Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      for (final entry in data.entries)
        if (!['apiKey', 'token', 'secret'].contains(entry.key))
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label(s, entry.key),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              SelectableText(format(entry.value)),
            ],
          ),
    ],
  );
}

typedef Inputs = List<Widget> Function(Draft d);

class Draft {
  Draft(this.values, this.s, this.refresh);
  final Json values;
  final AdminSession s;
  final VoidCallback refresh;
  String getString(String key) => values[key]?.toString().trim() ?? '';
  Widget field(
    String key,
    String title, {
    bool optional = false,
    int? min,
    int? max,
    int lines = 1,
  }) => TextFormField(
    key: ValueKey(key),
    initialValue: getString(key),
    maxLines: lines,
    decoration: InputDecoration(
      labelText: title,
      alignLabelWithHint: lines > 1,
    ),
    onChanged: (v) {
      values[key] = min == null ? v.trim() : int.tryParse(v);
    },
    validator: (v) {
      final raw = v?.trim() ?? '';
      if (raw.isEmpty) return optional ? null : s.t('Required', 'Obligatoire');
      if (key == 'email' &&
          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(raw)) {
        return s.t('Invalid email', 'Courriel invalide');
      }
      if (min != null) {
        final n = int.tryParse(raw);
        if (n == null || n < min || n > max!) return '$min – $max';
      }
      return null;
    },
  );
  Widget check(String key, String title) => CheckboxListTile(
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    title: Text(title),
    value: values[key] == true,
    onChanged: (v) {
      values[key] = v;
      refresh();
    },
  );
  Widget select(
    String key,
    String title,
    Map<String, String> items, {
    VoidCallback? after,
  }) => choice(title, getString(key), items, (v) {
    values[key] = v;
    after?.call();
    refresh();
  });
  Widget multi(String key, String title, Iterable<String> items) {
    final selected = (values[key] as List? ?? []).cast<String>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        for (final id in items)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(label(s, id)),
            value: selected.contains(id),
            onChanged: (v) {
              values[key] = v == true
                  ? [...selected, id]
                  : selected.where((e) => e != id).toList();
              refresh();
            },
          ),
      ],
    );
  }

  Widget school() => SchoolLookup(s.client, s.t('School', 'École'), (id) {
    values['schoolId'] = id;
  });
}

class SchoolLookup extends StatefulWidget {
  const SchoolLookup(this.directory, this.title, this.select, {super.key});
  final api.PlatformDirectory directory;
  final String title;
  final ValueChanged<String> select;
  @override
  State<SchoolLookup> createState() => _SchoolLookupState();
}

class _SchoolLookupState extends State<SchoolLookup> {
  final text = TextEditingController();
  Timer? timer;
  int ticket = 0;
  int offset = 0;
  int highlighted = 0;
  bool failed = false, busy = false;
  PageResult? page;
  @override
  void dispose() {
    timer?.cancel();
    text.dispose();
    super.dispose();
  }

  void lookup(String query, [int start = 0]) {
    final id = ++ticket;
    timer?.cancel();
    widget.select('');
    setState(() {
      offset = start;
      highlighted = 0;
      page = null;
      failed = false;
      busy = query.trim().isNotEmpty;
    });
    if (!busy) return;
    timer = Timer(const Duration(milliseconds: 220), () async {
      try {
        final data = await widget.directory.lookupSchools({
          'search': query.trim(),
          'offset': start,
          'limit': 5,
        });
        if (mounted && ticket == id) {
          setState(() => page = PageResult.fromResponse(data));
        }
      } catch (_) {
        if (mounted && ticket == id) setState(() => failed = true);
      } finally {
        if (mounted && ticket == id) setState(() => busy = false);
      }
    });
  }

  void choose(Json school) {
    text.text = "${school['name']} · ${school['id']}";
    setState(() => page = null);
    widget.select(school['id']);
  }

  @override
  Widget build(BuildContext context) {
    final rows = page?.rows ?? [];
    final fr = Localizations.localeOf(context).languageCode == 'fr';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Focus(
          onKeyEvent: (_, event) {
            if (rows.isEmpty || event is! KeyDownEvent) {
              return KeyEventResult.ignored;
            }
            if (event.logicalKey == LogicalKeyboardKey.arrowDown ||
                event.logicalKey == LogicalKeyboardKey.arrowUp) {
              setState(
                () => highlighted =
                    (highlighted +
                        (event.logicalKey == LogicalKeyboardKey.arrowDown
                            ? 1
                            : -1)) %
                    rows.length,
              );
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: TextFormField(
            controller: text,
            decoration: InputDecoration(
              labelText: widget.title,
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: lookup,
            onFieldSubmitted: (_) {
              if (rows.isNotEmpty) choose(rows[highlighted]);
            },
          ),
        ),
        if (busy) const LinearProgressIndicator(),
        if (failed)
          TextButton(
            onPressed: () => lookup(text.text, offset),
            child: Text(fr ? 'Réessayer' : 'Retry'),
          ),
        if (page != null && rows.isEmpty)
          Text(fr ? 'Aucun résultat' : 'No matching schools'),
        for (final (i, item) in rows.indexed)
          ListTile(
            selected: i == highlighted,
            title: Text("${item['name']} · ${item['id']}"),
            onTap: () => choose(item),
          ),
        if (page != null)
          Row(
            children: [
              if (offset > 0)
                TextButton(
                  onPressed: () => lookup(text.text, offset - 5),
                  child: Text(fr ? 'Précédent' : 'Previous'),
                ),
              if (offset + rows.length < (page?.total ?? 0))
                TextButton(
                  onPressed: () => lookup(text.text, offset + 5),
                  child: Text(fr ? 'Suivant' : 'Next'),
                ),
            ],
          ),
      ],
    );
  }
}

class Editor extends StatefulWidget {
  const Editor({
    super.key,
    required this.owner,
    required this.title,
    required this.fields,
    required this.initial,
    required this.action,
    required this.payload,
    required this.send,
    required this.submit,
    required this.permission,
    this.guard = false,
  });
  final WorkspaceState owner;
  final String title, action, submit, permission;
  final Inputs fields;
  final Json initial;
  final Json Function(Draft) payload;
  final Future<Json> Function(Json) send;
  final bool guard;
  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  final form = GlobalKey<FormState>();
  final mutation = Mutation();
  late final draft = Draft(
    {...widget.initial},
    widget.owner.s,
    () => setState(() => dirty = true),
  );
  String error = '';
  bool dirty = false;
  bool get current =>
      mounted &&
      widget.owner.mounted &&
      identical(widget.owner.s.actor, widget.owner.widget.user) &&
      widget.owner.can(widget.permission);
  Future<void> save() async {
    if (!current || mutation.busy || !form.currentState!.validate()) return;
    setState(() => error = '');
    try {
      final body = widget.payload(draft);
      if (body.containsKey('schoolId') && '${body['schoolId'] ?? ''}'.isEmpty) {
        throw FormatException(
          draft.s.t('Select a school', 'Sélectionnez une école'),
        );
      }
      final result = await mutation.run(
        widget.owner.widget.user,
        widget.action,
        body,
        widget.send,
        () => current,
      );
      if (current && result != null && mounted) Navigator.pop(context, result);
    } catch (e) {
      if (current) error = message(draft.s, e);
    } finally {
      if (mounted) setState(() {});
    }
  }

  void close() {
    if (!mutation.busy &&
        (!widget.guard ||
            !dirty ||
            browser.confirmDiscard(
              draft.s.t(
                'Discard unsaved changes?',
                'Abandonner les modifications ?',
              ),
            ))) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = draft.s.t;
    return PopScope(
      canPop: !mutation.busy && !(widget.guard && dirty),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) close();
      },
      child: AlertDialog(
        insetPadding: const EdgeInsets.all(16),
        title: Text(widget.title),
        scrollable: true,
        content: SizedBox(
          width: 500,
          child: AbsorbPointer(
            absorbing: mutation.busy,
            child: Form(
              key: form,
              onChanged: () {
                if (!dirty) setState(() => dirty = true);
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 12,
                children: [
                  ...widget.fields(draft),
                  if (error.isNotEmpty) problem(context, error),
                  if (mutation.busy) const LinearProgressIndicator(),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: mutation.busy ? null : close,
            child: Text(t('Close', 'Fermer')),
          ),
          FilledButton(
            onPressed: mutation.busy ? null : save,
            child: Text(widget.submit),
          ),
        ],
      ),
    );
  }
}

/// Gives the record trigger a stable focus target across URL updates.
class RecordButton extends StatefulWidget {
  const RecordButton({required this.text, required this.select, super.key});
  final String text;
  final VoidCallback select;
  @override
  State<RecordButton> createState() => _RecordButtonState();
}

class _RecordButtonState extends State<RecordButton> {
  final focus = FocusNode();
  @override
  void dispose() {
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextButton(
    focusNode: focus,
    onPressed: () {
      focus.requestFocus();
      widget.select();
    },
    child: Text(widget.text),
  );
}
