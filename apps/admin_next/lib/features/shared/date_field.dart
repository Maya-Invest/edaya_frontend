import 'package:flutter/material.dart';

import '../../ui/lang.dart';
import '../../ui/theme.dart';
import 'people.dart';

/// A local date and time that can be left empty.
class MomentField extends StatelessWidget {
  const MomentField({super.key, required this.value, required this.onChanged, required this.empty});

  final DateTime? value;
  final String empty;
  final ValueChanged<DateTime?> onChanged;

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final start = value ?? now.add(const Duration(days: 90));
    final day = await showDatePicker(
      context: context,
      initialDate: start.isBefore(now) ? now : start,
      firstDate: now,
      lastDate: DateTime(now.year + 10),
    );
    if (day == null || !context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: value == null
          ? const TimeOfDay(hour: 23, minute: 59)
          : TimeOfDay.fromDateTime(value!),
    );
    if (time != null) {
      onChanged(DateTime(day.year, day.month, day.day, time.hour, time.minute));
    }
  }

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: PickerFace(
          open: false,
          onTap: () => _pick(context),
          child: Text(
            value == null ? empty : context.lang.dateTime(value!.toIso8601String()),
            style: context.type.bodyMedium!.copyWith(
              color: value == null ? context.ed.muted : context.ed.ink,
            ),
          ),
        ),
      ),
      if (value != null)
        IconButton(
          tooltip: context.t('Remove the date', 'Retirer la date'),
          onPressed: () => onChanged(null),
          icon: const Icon(Icons.close, size: 18),
        ),
    ],
  );
}
