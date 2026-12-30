import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';

import '../../app/search_text.dart';
import '../../app/words.dart';

/// Picks pupils of a class by name. With [single], the list closes on the
/// pupil chosen and opens again to change it.
class PupilPicker extends StatefulWidget {
  const PupilPicker({
    super.key,
    required this.pupils,
    required this.selected,
    required this.onChanged,
    this.single = false,
  });

  final List<Map<String, dynamic>> pupils;
  final Set<String> selected;

  /// Told which pupil was tapped.
  final ValueChanged<String>? onChanged;
  final bool single;

  static String nameOf(Map pupil) =>
      '${pupil['firstName'] ?? ''} ${pupil['lastName'] ?? ''}'.trim();

  @override
  State<PupilPicker> createState() => _PupilPickerState();
}

class _PupilPickerState extends State<PupilPicker> {
  final _search = TextEditingController();
  bool _changing = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final closed = widget.single && widget.selected.isNotEmpty && !_changing;
    final query = searchText(_search.text);
    final pupils = [
      for (final pupil in widget.pupils)
        if (closed
            ? widget.selected.contains(pupil['id'])
            : widget.selected.contains(pupil['id']) ||
                  searchText(PupilPicker.nameOf(pupil)).contains(query))
          pupil,
    ];
    if (!closed) {
      pupils.sort(
        (a, b) => PupilPicker.nameOf(a).compareTo(PupilPicker.nameOf(b)),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        if (!closed && widget.pupils.length > 6)
          TextField(
            key: const ValueKey('pupil-picker-search'),
            controller: _search,
            decoration: InputDecoration(
              hintText: context.tr.searchForAStudent,
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: (_) => setState(() {}),
          ),
        if (pupils.isEmpty)
          MobileNote(
            icon: Icons.person_search_outlined,
            text: context.tr.noStudentsFound,
          )
        else
          MobileRows(
            children: [
              for (final pupil in pupils)
                _row(context, scheme, pupil, closed: closed),
            ],
          ),
      ],
    );
  }

  Widget _row(
    BuildContext context,
    ColorScheme scheme,
    Map<String, dynamic> pupil, {
    required bool closed,
  }) {
    final id = pupil['id'] as String;
    final chosen = widget.selected.contains(id);
    return MobileRow(
      key: ValueKey('pick-$id'),
      title: PupilPicker.nameOf(pupil),
      selected: chosen,
      chevron: false,
      leading: Icon(
        widget.single
            ? (chosen
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked)
            : (chosen ? Icons.check_box : Icons.check_box_outline_blank),
        color: chosen ? scheme.primary : scheme.onSurfaceVariant,
      ),
      trailing: closed
          ? Text(
              words(context, 'Changer', 'Change'),
              style: Theme.of(
                context,
              ).textTheme.labelLarge?.copyWith(color: scheme.primary),
            )
          : null,
      onTap: widget.onChanged == null
          ? null
          : closed
          ? () => setState(() => _changing = true)
          : () {
              _changing = false;
              _search.clear();
              widget.onChanged!(id);
            },
    );
  }
}
