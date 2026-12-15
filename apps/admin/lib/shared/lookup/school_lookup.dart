import '../../design/edaya.dart';
import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:flutter/material.dart';
import '../../session.dart';
import 'dart:async';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/utilities.dart';

class SchoolLookupController extends LevitController
    with LevitTasksMixin, LevitTimeMixin {
  SchoolLookupController(this.directory);
  final api.PlatformDirectory directory;
  final _result = LxVar<LxStatus<PageResult>?>(null, isSensitive: true);
  LxReadable<LxStatus<PageResult>?> get result => _result.asReadable;
  final _highlighted = LxVar(0);
  int get highlighted => _highlighted.value;
  int _offset = 0;
  int get offset => _offset;
  void move(int delta, int length) =>
      _highlighted.value = (highlighted + delta) % length;
  @override
  Future<void> onBeforeClose() async {
    // Stop callbacks synchronously before Levit waits for in-flight I/O.
    cancelAllTimers();
    await super.onBeforeClose();
  }

  void clear() {
    if (isClosed) return;
    cancelTimer('search');
    taskEngine.cancel('lookup');
    _result.value = null;
    _highlighted.value = 0;
  }

  void lookup(String query, [int start = 0]) {
    if (isClosed) return;
    clear();
    _offset = start;
    if (query.trim().isEmpty) return;
    _result.value = LxWaiting();
    debounce('search', const Duration(milliseconds: 220), () {
      if (isClosed) return;
      unawaited(
        runLatestOrNull<void>('lookup', (task) async {
          try {
            final data = await directory.lookupSchools({
              'search': query.trim(),
              'offset': start,
              'limit': 5,
            });
            if (!task.isCancelled && !isClosed) {
              _result.value = LxSuccess(PageResult.fromResponse(data));
            }
          } catch (error, stack) {
            if (!task.isCancelled && !isClosed) {
              _result.value = LxError(error, stack);
            }
          }
        }, metadata: privateTask),
      );
    });
  }
}

class SchoolLookup extends LScopedView<SchoolLookupController> {
  const SchoolLookup(
    this.directory,
    this.title,
    this.select, {
    super.key,
    this.hint,
  });
  final String? hint;
  final api.PlatformDirectory directory;
  final String title;
  final ValueChanged<String> select;
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<SchoolLookupController>(() => SchoolLookupController(directory));
  }

  @override
  Widget buildView(BuildContext context, SchoolLookupController controller) =>
      _LookupInput(title, select, controller, hint);
}

class _LookupInput extends StatefulWidget {
  const _LookupInput(this.title, this.select, this.controller, this.hint);
  final String? hint;
  final String title;
  final ValueChanged<String> select;
  final SchoolLookupController controller;
  @override
  State<_LookupInput> createState() => _LookupInputState();
}

class _LookupInputState extends State<_LookupInput> {
  final text = TextEditingController();
  @override
  void dispose() {
    text.dispose();
    super.dispose();
  }

  void lookup(String query, [int start = 0]) {
    widget.select('');
    widget.controller.lookup(query, start);
  }

  void choose(Json school) {
    text.text = "${school['name']} · ${school['id']}";
    widget.controller.clear();
    widget.select(school['id']);
  }

  @override
  Widget build(BuildContext context) {
    return LWatch(() {
      final c = widget.controller;
      final status = c.result.value;
      final page = status is LxSuccess<PageResult> ? status.value : null;
      final busy = status is LxWaiting,
          failed = status is LxError,
          offset = c.offset,
          highlighted = c.highlighted;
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
                c.move(
                  event.logicalKey == LogicalKeyboardKey.arrowDown ? 1 : -1,
                  rows.length,
                );
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: TextFormField(
              controller: text,
              style: Theme.of(context).textTheme.bodyMedium,
              decoration: InputDecoration(
                isDense: false,
                floatingLabelBehavior: FloatingLabelBehavior.always,
                hintText: MediaQuery.textScalerOf(context).scale(14) > 16
                    ? null
                    : widget.hint,
                labelText: widget.title,
                prefixIcon: const Icon(Icons.search, size: Desk.icon),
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
                if (offset + rows.length < (page.total ?? 0))
                  TextButton(
                    onPressed: () => lookup(text.text, offset + 5),
                    child: Text(fr ? 'Suivant' : 'Next'),
                  ),
              ],
            ),
        ],
      );
    });
  }
}
