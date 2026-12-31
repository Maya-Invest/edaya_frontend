import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/scope.dart';

/// A history read in pages. The first page is already there; the button at the
/// end adds the next one.
class MoreList extends StatefulWidget {
  const MoreList({
    super.key,
    required this.first,
    required this.next,
    required this.builder,
    this.field = 'items',
  });

  final Json first;
  final Future<Json> Function(String cursor) next;
  final Widget Function(BuildContext context, List<Json> items) builder;
  final String field;

  @override
  State<MoreList> createState() => _MoreListState();
}

class _MoreListState extends State<MoreList> with LevitStateMixin {
  late final _items = own(LxVar<List<Json>>(widget.first.list(widget.field), isSensitive: true));
  late final _cursor = own(LxVar<String?>(widget.first.opt('nextCursor')));
  late final _busy = own(false.lx);
  late final _failed = own(LxVar<String?>(null));

  @override
  void didUpdateWidget(MoreList old) {
    super.didUpdateWidget(old);
    if (identical(old.first, widget.first)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Levit.batch(() {
        _items.value = widget.first.list(widget.field);
        _cursor.value = widget.first.opt('nextCursor');
        _failed.value = null;
      });
    });
  }

  Future<void> _more(String cursor) async {
    final t = context.lang.t;
    final from = widget.first;
    _busy.value = true;
    _failed.value = null;
    try {
      final page = await widget.next(cursor);
      if (!mounted || !identical(from, widget.first)) return;
      final seen = {for (final row in _items.value) row.id};
      Levit.batch(() {
        _items.value = [
          ..._items.value,
          for (final row in page.list(widget.field))
            if (seen.add(row.id)) row,
        ];
        _cursor.value = page.opt('nextCursor');
      });
    } catch (error) {
      if (mounted) _failed.value = describeRead(error, t);
    } finally {
      if (mounted) _busy.value = false;
    }
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final cursor = _cursor();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        widget.builder(context, _items()),
        if (_failed() case final message?) Notice(message, tone: Tone.warn),
        if (cursor != null)
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.only(top: Gap.md),
              child: OutlinedButton(
                onPressed: _busy() ? null : () => _more(cursor),
                child: Text(
                  _busy()
                      ? context.t('Loading…', 'Chargement…')
                      : context.t('Show more', 'Afficher la suite'),
                ),
              ),
            ),
          ),
      ],
    );
  });
}
