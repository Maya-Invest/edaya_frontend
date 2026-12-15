import 'package:edaya_staff/router/destination.dart';
import 'package:edaya_staff/common/models/record.dart';

class DirectoryQuery {
  DirectoryQuery(this.kind, Map<String, String> query, {this.classId})
    : fields = Map.unmodifiable({
        for (final e in query.entries)
          if (e.value.trim().isNotEmpty &&
              switch (e.key) {
                'q' => true,
                'sortDir' => const {'asc', 'desc'}.contains(e.value),
                'sort' => sorts(kind).contains(e.value),
                'status' => statuses(kind).contains(e.value),
                'photoReview' =>
                  kind == Destination.students &&
                      classId == null &&
                      e.value == 'pending',
                'class' =>
                  kind == Destination.students &&
                      classId == null &&
                      e.value != 'all',
                'periodId' => classId != null,
                'view' =>
                  kind == Destination.students &&
                      const {'cards', 'list'}.contains(e.value),
                'cardColumns' =>
                  kind == Destination.students &&
                      const {'1', '2', '3', '4', '5'}.contains(e.value),
                _ => false,
              })
            e.key: e.key == 'view' && e.value == 'cards'
                ? 'list'
                : e.value.trim(),
      });
  final Destination kind;
  final String? classId;
  final Map<String, String> fields;
  static List<String> statuses(Destination d) => switch (d) {
    Destination.students => ['active', 'inactive', 'graduated', 'archived'],
    Destination.teachers => ['active', 'inactive'],
    _ => [],
  };
  static List<String> sorts(Destination d) => [
    'name',
    'roster',
    ...switch (d) {
      Destination.students => ['status', 'class', 'average', 'attendance'],
      Destination.guardians => ['relation', 'phone', 'students'],
      Destination.teachers => ['status', 'assignments'],
      Destination.staff => ['role', 'classes'],
      _ => <String>[],
    },
  ];
  Uri address({String? id, Map<String, String?> changes = const {}}) {
    final values = {...fields, ...changes}
      ..removeWhere((_, v) => v == null || v.isEmpty);
    final path = classId == null
        ? kind.path
        : '/classes/${Uri.encodeComponent(classId!)}/students';
    return Uri(
      path: id == null
          ? path
          : classId == null
          ? kind.detail(id)
          : '$path/${Uri.encodeComponent(id)}/profile',
      queryParameters: values.isEmpty ? null : values,
    );
  }

  Json request(int offset) => {
    for (final field in fields.entries)
      if (field.key != 'view' && field.key != 'cardColumns')
        (field.key == 'class' ? 'classGroupId' : field.key): field.value,
    'offset': offset,
    'limit': 40,
    if (classId != null) ...{
      'view': 'class-roster',
      'classGroupId': classId,
      'sort': fields['sort'] ?? 'roster',
    },
  };
}
