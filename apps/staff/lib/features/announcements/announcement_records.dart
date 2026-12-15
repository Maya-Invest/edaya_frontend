import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';

const priorities = ['normal', 'important', 'urgent'];
const stages = ['draft', 'published', 'archived'];
const broadcasts = ['school', 'all_staff', 'all_guardians', 'all_students'];
const recipients = [
  ...broadcasts,
  'grade_level',
  'class_group',
  'staff_member',
  'guardian',
  'student',
];
const listPath = '/school/announcements';
String dateOf(Json item) => item['publishedAt'] ?? item['createdAt'];
List<Json> audience(Json item) => rows(item['targets']);
typedef PersonRef = (String, String);
String recipientKind(String? kind) => switch (kind) {
  'staff' || 'teacher' => 'staff_member',
  _ => kind ?? '',
};
String? labelFor(Map<PersonRef, String> labels, String? kind, String? id) {
  if (id == null) return null;
  if (kind == null) {
    return labels.entries
        .where((entry) => entry.key.$2 == id)
        .singleOrNull
        ?.value;
  }
  return labels[(recipientKind(kind), id)];
}

class AnnouncementRecords {
  const AnnouncementRecords(this.work);
  final Workspace work;
  SchoolClient get client => work.client;
  Future<List<Json>> load() async {
    final result = await client.announcements.listAll({
      'schoolId': work.schoolId,
    });
    final grouped = <String, List<Json>>{};
    for (final item in result) {
      if (item['schoolId'] != work.schoolId || item['id'] is! String) {
        throw const FormatException();
      }
      grouped[item['id']] = [];
    }
    if (result.isNotEmpty) {
      // The endpoint is already scoped to this member. Attach only records
      // whose parent is present in this same authorized snapshot.
      for (final target in await client.announcementTargets.listAll()) {
        grouped[target['announcementId']]?.add(target);
      }
    }
    final items = [
      for (final row in result)
        {
          ...row,
          'targets': grouped[row['id']]!,
          'status':
              row['status'] ??
              (row['publishedAt'] == null ? 'draft' : 'published'),
        },
    ];
    items.sort((a, b) => dateOf(b).compareTo(dateOf(a)));
    return items;
  }

  EntityResource resource(String kind) => switch (kind) {
    'staff_member' => client.staffMembers,
    'guardian' => client.guardians,
    'student' => client.students,
    'class_group' => client.classGroups,
    'grade_level' => client.gradeLevels,
    _ => throw const FormatException(),
  };
  Future<List<Json>> choices(String kind, [Set<String>? ids]) async {
    final isClass = kind == 'class_group';
    if (isClass && work.yearId == null) return [];
    final values = await resource(kind).listAll({
      'schoolId': work.schoolId,
      if (isClass) 'academicYearId': work.yearId,
      if (kind == 'staff_member') 'accountKind': 'human',
      if (ids != null) 'id': {r'$in': ids.toList()},
    });
    final items = <Json>[];
    for (final row in values) {
      if (row['schoolId'] != work.schoolId ||
          row['id'] is! String ||
          (isClass && row['academicYearId'] != work.yearId)) {
        continue;
      }
      final String label = isClass || kind == 'grade_level'
          ? row['name']
          : name(row);
      if (label.isNotEmpty) {
        items.add({
          'id': row['id'],
          'label': label,
          'gradeLevelId': row['gradeLevelId'],
        });
      }
    }
    return items..sort((a, b) => (a['label'] as String).compareTo(b['label']));
  }

  Future<Map<PersonRef, String>> labels(
    List<Json> entries, {
    bool history = false,
  }) async {
    final groups = <String, Set<String>>{};
    for (final row in entries) {
      final String? id = row[history ? 'recipientId' : 'targetId'];
      if (id == null) continue;
      final kind = recipientKind(row[history ? 'recipientKind' : 'targetKind']);
      for (final key
          in kind.isEmpty ? ['guardian', 'student', 'staff_member'] : [kind]) {
        if (!recipients.contains(key) || broadcasts.contains(key)) continue;
        (groups[key] ??= {}).add(id);
      }
    }
    final labels = <PersonRef, String>{};
    for (final entry in groups.entries) {
      final key = entry.key, ids = entry.value;
      try {
        for (var offset = 0; offset < ids.length; offset += 50) {
          final chunk = ids.skip(offset).take(50).toSet();
          for (final row in await choices(key, chunk)) {
            if (chunk.contains(row['id'])) {
              labels[(key, row['id'] as String)] = row['label'];
            }
          }
        }
      } on ApiError catch (e) {
        if (e.status != 403) rethrow;
      }
    }
    return labels;
  }

  Future<List<Json>> deliveries(String id) async {
    final items = await client.messageDeliveries.listAll({
      'announcementId': id,
    });
    if (items.any(
      (r) => r['schoolId'] != work.schoolId || r['announcementId'] != id,
    )) {
      throw const FormatException();
    }
    final names = await labels(items, history: true);
    return [
      for (final row in items)
        {
          ...row,
          'label': labelFor(names, row['recipientKind'], row['recipientId']),
        },
    ];
  }
}
