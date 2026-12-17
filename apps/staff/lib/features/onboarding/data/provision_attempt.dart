import 'dart:convert';
import 'package:edaya_staff/common/models/uuid.dart';

import 'package:edaya_staff/common/models/record.dart';

/// A lost response can be reconciled only with the exact original command.
/// Retain an encoded snapshot to isolate it from subsequent form edits.
class ProvisionAttempt {
  const ProvisionAttempt._(this.schoolId, this.requestId, this._snapshot);

  factory ProvisionAttempt.create(Json payload, {String? schoolId}) {
    if (schoolId != null && !_valid.hasMatch(schoolId)) {
      throw const FormatException('Invalid provision school');
    }
    return ProvisionAttempt._(
      schoolId ?? newUuid(),
      newUuid(),
      _encode(payload),
    );
  }

  factory ProvisionAttempt.fromJson(Json json) {
    final school = json['schoolId'];
    final request = json['requestId'];
    if (school is! String ||
        !_valid.hasMatch(school) ||
        request is! String ||
        !_valid.hasMatch(request)) {
      throw const FormatException('Invalid provision identity');
    }
    final data =
        json['payload'] ?? jsonDecode(json['fingerprint'] as String? ?? 'null');
    if (data is! Json ||
        data['school'] is! Json ||
        data['structure'] is! Json) {
      throw const FormatException('Invalid provision payload');
    }
    return ProvisionAttempt._(school, request, _encode(data));
  }

  final String schoolId, requestId;
  final String _snapshot;
  Json get payload => jsonDecode(_snapshot);
  Json toJson() => {
    'schoolId': schoolId,
    'requestId': requestId,
    'payload': payload,
  };
  bool matches(Json payload) => _snapshot == _encode(payload);

  static String _encode(Json data) => jsonEncode(_ordered(data));

  static Object? _ordered(Object? value) => switch (value) {
    Json map => {
      for (final key in map.keys.toList()..sort()) key: _ordered(map[key]),
    },
    List list => list.map(_ordered).toList(),
    _ => value,
  };

  static final _valid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    caseSensitive: false,
  );
}
