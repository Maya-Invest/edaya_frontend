import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/school_dates.dart';
import 'package:edaya_staff/features/school_notifications/school_event.dart';

class LogQuery {
  LogQuery(Uri uri) {
    for (final key in keys) {
      final value = uri.queryParameters[key]?.trim() ?? '';
      if (value.isEmpty) continue;
      if (key == 'source' ||
          (options[key]?.contains(value) ??
              (SchoolDates.civil(value) != null))) {
        values[key] = value;
      }
    }
  }
  static final options = {
    'event': [for (final event in SchoolEvent.values) event.key],
    'channel': const ['email', 'sms', 'whatsapp', 'push'],
    'outcome': const [
      'read',
      'confirmed_delivered',
      'accepted_only',
      'uncertain',
      'failed',
      'skipped',
      'pending',
    ],
    'recipient': const ['staff', 'guardian', 'student', 'teacher'],
  };
  static final keys = [...options.keys, 'from', 'to', 'source'];
  final values = <String, String>{};
  int get count => values.length - (values.containsKey('source') ? 1 : 0);
  String get source => values['source'] ?? '';

  static String _edge(String value, bool end) {
    final day = SchoolDates.civil(value)!;
    final local = DateTime(day.year, day.month, day.day + (end ? 1 : 0));
    return local
        .toUtc()
        .subtract(Duration(milliseconds: end ? 1 : 0))
        .toIso8601String();
  }

  Json request(int offset) => {
    for (final pair in values.entries)
      switch (pair.key) {
        'recipient' => 'recipientKind',
        'event' => 'eventKey',
        'source' => 'sourceKey',
        _ => pair.key,
      }: switch (pair.key) {
        'from' || 'to' => _edge(pair.value, pair.key == 'to'),
        _ => pair.value,
      },
    'limit': 50,
    'offset': offset,
  };

  static Uri record(Uri current, String? id) => current.replace(
    pathSegments: ['', 'configuration', 'notification-log', ?id],
  );
}
