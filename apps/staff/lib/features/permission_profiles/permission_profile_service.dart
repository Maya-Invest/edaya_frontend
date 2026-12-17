import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/models/record.dart' show Json, rows;
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:flutter/foundation.dart';

class PermissionProfile {
  PermissionProfile(Json row, String schoolId)
    : id = row['id'],
      name = row['name'],
      shortName = row['shortName'] ?? row['name'],
      description = row['description'] ?? '',
      permissions = List<String>.unmodifiable(row['permissions']) {
    if (row['schoolId'] != schoolId || id.isEmpty) {
      throw const FormatException('Invalid profile');
    }
  }
  final String id, name, shortName, description;
  final List<String> permissions;
}

class PermissionOption {
  const PermissionOption(this.code, this.assignable, this.scopes);
  factory PermissionOption.parse(Json row) {
    final policy = row['scopePolicy'] as Json;
    return PermissionOption(
      row['permission'],
      row['staffAssignable'] == true,
      policy['mode'] == 'resources'
          ? List<String>.unmodifiable(policy['allowedKinds'])
          : const [],
    );
  }
  final String code;
  final bool assignable;
  final List<String> scopes;
  String get group => switch (code) {
    'GRADE_SCALE_CONFIGURE' => 'ACADEMIC',
    _ when code.startsWith('GRADE_') => 'ASSESSMENT',
    _ => code.split('_').first,
  };
}

typedef PermissionGroups = Map<String, List<PermissionOption>>;

extension ScopeTypes on List<PermissionOption> {
  List<String> get commonScopeTypes =>
      length > 1 && every((entry) => listEquals(first.scopes, entry.scopes))
      ? first.scopes
      : const [];
}

class PermissionCatalog {
  const PermissionCatalog(this.profiles, this.options, this.counts);
  final Map<String, PermissionProfile> profiles;
  final Map<String, PermissionOption> options;
  final Map<String, int> counts;
  int bound(String id) => counts[id] ?? 0;
  PermissionGroups groups(Iterable<String> codes) {
    final result = <String, List<PermissionOption>>{};
    for (final code in codes) {
      final option = options[code] ?? PermissionOption(code, false, const []);
      (result[option.group] ??= []).add(option);
    }
    return result;
  }

  PermissionCatalog saved(PermissionProfile profile) => PermissionCatalog(
    {profile.id: profile, ...Map.of(profiles)..remove(profile.id)},
    options,
    counts,
  );
  PermissionCatalog removed(String id) => PermissionCatalog(
    Map.of(profiles)..remove(id),
    options,
    Map.of(counts)..remove(id),
  );
}

class Impact {
  const Impact(this.changes, this.warnings, this.scopes, this.years);
  final List<Json> changes, warnings;
  final Map<(int, String), String> scopes;
  final Map<String, String> years;
  int count(String kind) =>
      changes.where((row) => row['change'] == kind).length;
  String year(Json row) =>
      years[row['academicYearId']] ?? row['academicYearId'];
  String scope(int index) {
    final before = scopes[(index, 'beforeScopes')];
    final after = scopes[(index, 'afterScopes')];
    return [
      if (before != null && before.isNotEmpty) before,
      if (after != null && after.isNotEmpty) after,
    ].join(' → ');
  }
}

class PermissionProfileService {
  PermissionProfileService(this.work, this.current);
  final Workspace work;
  final bool Function() current;
  SchoolClient get _client {
    if (!current()) throw StateError('Workspace changed');
    return work.client;
  }

  Future<PermissionCatalog> load() async {
    final query = {'schoolId': work.schoolId};
    final (profiles, bindings, catalog) = await (
      _client.staffPermissionProfiles.listAll(query),
      _client.staffPermissionProfileBindings.listAll(query),
      _client.requestRoute<Json>(
        'GET',
        '/core/authorization/permission-catalog',
      ),
    ).wait;
    final entries = <String, PermissionProfile>{};
    for (final row in profiles) {
      final p = PermissionProfile(row, work.schoolId);
      if (entries.containsKey(p.id)) {
        throw const FormatException('Duplicate profile');
      }
      entries[p.id] = p;
    }
    final staff = <String, Set<String>>{};
    for (final row in bindings) {
      if (row['schoolId'] != work.schoolId) {
        throw const FormatException('Unexpected assignment');
      }
      (staff[row['profileId']] ??= <String>{}).add(row['staffId']);
    }
    final options = rows(catalog['items']).map(PermissionOption.parse);
    return PermissionCatalog(entries, {
      for (final o in options) o.code: o,
    }, staff.map((id, set) => MapEntry(id, set.length)));
  }

  void _check() {
    if (!current() || !work.can('ACCESS_CONTROL_MANAGE')) {
      throw ApiError(403, null);
    }
  }

  Future<Json> _configure(Json input, bool preview) async {
    _check();
    final result = await _client.configurePermissionProfile({
      ...input,
      'schoolId': work.schoolId,
      if (preview) 'previewOnly': true,
    });
    if (result['id'] != input['id'] || result['schoolId'] != work.schoolId) {
      throw const FormatException('Unexpected profile');
    }
    return result;
  }

  Future<PermissionProfile> save(Json input) async =>
      PermissionProfile(await _configure(input, false), work.schoolId);
  Future<void> delete(String id) async {
    _check();
    await _client.staffPermissionProfiles.delete(id: id);
  }

  Future<Impact> preview(Json input) async {
    final report = (await _configure(input, true))['resolution'] as Json;
    return renderImpact(report);
  }

  Future<Impact> renderImpact(Json report) async {
    final changes = rows(report['changes']);
    final warnings = rows(
      report['warnings'],
    ).where((w) => w['reason'] != 'shadowed').toList();
    final labels = <(int, String), String>{};
    for (final year
        in changes.map((row) => row['academicYearId'] as String).toSet()) {
      final items = [
        for (final (index, row) in changes.indexed)
          if (row['academicYearId'] == year)
            for (final side in ['beforeScopes', 'afterScopes'])
              if (rows(row[side]).isNotEmpty)
                (
                  (index, side),
                  {'permission': row['permission'], 'scopes': row[side]},
                ),
      ];
      for (var offset = 0; offset < items.length; offset += 40) {
        final batch = items.skip(offset).take(40).toList();
        _check();
        try {
          final response = await _client.requestRoute<Json>(
            'POST',
            '/core/authorization/scope/render',
            body: {
              'academicYearId': year,
              'items': [for (final item in batch) item.$2],
            },
          );
          final rendered = rows(response['items']);
          for (final (i, entry) in batch.indexed) {
            labels[entry.$1] = rows(rendered[i]['scopes'])
                .where((s) => s['scope']['kind'] != 'school')
                .map((s) => s['label'] as String)
                .join(', ');
          }
        } catch (_) {
          for (final item in batch) {
            labels[item.$1] = '—';
          }
        }
      }
    }
    return Impact(changes, warnings, labels, {
      for (final y in rows(work.catalog['years'] ?? []))
        y['id'] as String: y['name'] ?? y['label'] ?? y['id'],
    });
  }
}
