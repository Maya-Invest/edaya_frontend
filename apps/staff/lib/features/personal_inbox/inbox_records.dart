import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/common/models/record.dart';

typedef InboxFilters = ({String search, String? status, String? type});
const statuses = ['unread', 'read'];
const types = ['announcement', 'notification'];
const inboxBatch = 25;
String searchTerm(String value) =>
    String.fromCharCodes(value.trim().runes.take(200));
InboxFilters filtersFrom(Uri uri) {
  final values = uri.queryParameters;
  return (
    search: searchTerm(values['search'] ?? ''),
    status: statuses.where((k) => k == values['status']).firstOrNull,
    type: types.where((k) => k == values['type']).firstOrNull,
  );
}

class InboxRecords {
  const InboxRecords(this.work);
  final Workspace work;
  Json query(InboxFilters filters) => {
    'subjectId': work.account.id,
    'recipientKind': 'staff',
    'recipientId': work.member.actor,
    r'$and': [
      {
        r'$or': [
          {
            'eventKey': {r'$exists': false},
          },
          {
            'eventKey': {r'$ne': 'conversation.message'},
          },
        ],
      },
      if (filters.search.isNotEmpty)
        {
          r'$or': [
            for (final key in ['title', 'body'])
              {
                key: {r'$contains': filters.search},
              },
          ],
        },
    ],
    'status': switch (filters.status) {
      'unread' => 'sent',
      'read' => 'read',
      _ => {
        r'$in': ['sent', 'read'],
      },
    },
    if (filters.type != null)
      'announcementId': {r'$exists': filters.type == 'announcement'},
  };
  Json verified(Json row, [String? id]) {
    if (row['id'] is! String ||
        id != null && row['id'] != id ||
        row['schoolId'] != work.schoolId ||
        row['subjectId'] != work.account.id ||
        row['recipientKind'] != 'staff' ||
        row['recipientId'] != work.member.actor) {
      throw ApiError(403, null);
    }
    return row;
  }

  Future<List<Json>> load(Json query, int offset, int limit) async {
    final result = await work.client.messageDeliveries.list({
      ...query,
      r'$orderBy': [
        for (final key in ['sentAt', 'createdAt', 'id'])
          {'field': key, 'direction': 'desc'},
      ],
      r'$limit': limit,
      r'$offset': offset,
    });
    for (final row in result) {
      verified(row);
      if (row['eventKey'] == 'conversation.message' ||
          !const ['sent', 'read'].contains(row['status'])) {
        throw const FormatException('Unexpected inbox item');
      }
    }
    return senders(result);
  }

  Future<Json> item(String id) async {
    final row = verified(await work.client.messageDeliveries.get(id), id);
    return (await senders([row])).single;
  }

  Future<List<Json>> senders(List<Json> result) async {
    final ids = result
        .map((row) => row['announcementId'])
        .whereType<String>()
        .toSet();
    if (ids.isEmpty) return result;
    final announcements = <String, Json>{};
    final names = <String, String>{};
    String unavailable = 'unavailable';
    Future<List<Json>> batch(EntityResource resource, Set<String> keys) async {
      final values = await resource.list({
        'id': {r'$in': keys.toList()},
        r'$limit': keys.length,
      });
      return values
          .where(
            (row) =>
                row['schoolId'] == work.schoolId && keys.contains(row['id']),
          )
          .toList();
    }

    try {
      for (final item in await batch(work.client.announcements, ids)) {
        announcements[item['id']] = item;
      }
      final authors = announcements.values
          .map((item) => item['createdBy'])
          .whereType<String>()
          .toSet();
      if (authors.isNotEmpty) {
        for (final author in await batch(work.client.staffMembers, authors)) {
          final label = name(author);
          if (label.isNotEmpty) names[author['id']] = label;
        }
      }
    } catch (error) {
      if (error is ApiError && error.status == 401) rethrow;
      if (error is ApiError && error.status == 403) unavailable = 'restricted';
    }
    return result.map((row) {
      final id = row['announcementId'];
      if (id == null) return row;
      final announcement = announcements[id];
      final sender = names[announcement?['createdBy']];
      return {
        ...row,
        'announcementAvailable': announcement != null,
        'senderName': sender,
        if (sender == null &&
            (announcement == null || announcement['createdBy'] != null))
          'senderState': unavailable,
      };
    }).toList();
  }
}
