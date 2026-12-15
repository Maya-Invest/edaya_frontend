import 'package:edaya_api_client/edaya_api_client.dart';
import 'package:edaya_staff/common/controllers/read_controller.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/uuid.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:flutter/widgets.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../profile/student_profile_controller.dart';

class AnnualReportController extends ReadController<List<Json>> {
  AnnualReportController(this.profile) : super(profile.session, profile.work);
  final StudentProfileController profile;
  final _target = LxVar<String?>(null, isSensitive: true);
  final _sources = LxVar(<String>{}, isSensitive: true);
  final _busy = LxVar(false), _failed = LxVar(false);
  final _weights = LxVar(<String, num>{}, isSensitive: true);
  final _requests = <String, String>{};
  late final fields = {
    for (final p in periods)
      p['id'] as String: own(TextEditingController(text: '1')),
  };
  bool get busy => _busy.value;
  bool get failed => _failed.value;
  String? get target => _target.value;
  Set<String> get sources => _sources.value;
  List<Json> get periods =>
      work.periods
          .where((p) => p['schoolId'] == null || p['schoolId'] == work.schoolId)
          .toList()
        ..sort((a, b) => a['startDate'].compareTo(b['startDate']));
  @override
  bool get canLoad =>
      profile.active &&
      work.yearId != null &&
      profile.action == 'annual-report-card' &&
      (profile.can('REPORT_CARD_EXPORT') ||
          profile.can('REPORT_CARD_GENERATE') ||
          profile.can('REPORT_CARD_PUBLISH'));
  bool get active => current && canLoad;
  List<Json> get candidates =>
      data?.where((r) => r['periodId'] == target).toList() ?? [];
  Json? get review {
    final reports = candidates;
    if (reports.length != 1 ||
        reports.single['aggregation']?['source'] != 'report_cards') {
      return null;
    }
    final result = reports.single;
    final Json draft = result['revisedDraft'] ?? result;
    return draft['studentId'] == profile.id && draft['periodId'] == target
        ? draft
        : null;
  }

  bool get published => review?['status'] == 'published';
  bool get conflict =>
      target != null && candidates.isNotEmpty && review == null;
  bool get dirty => target != null && !matches;
  @override
  void onInit() {
    super.onInit();
    final router = profile.directory.shell.router;
    own(
      router.guardExit((next) async {
        if (!active || next == router.address) return true;
        if (busy) return false;
        if (!dirty) return true;
        final context = router
            .router
            .routerDelegate
            .navigatorKey
            .currentState
            ?.overlay
            ?.context;
        return context != null &&
            await confirmDiscard(context) &&
            active &&
            !busy;
      }),
    );
  }

  @override
  Future<List<Json>> read(LevitTaskContext task) async {
    final ids = periods.map((p) => p['id']).toSet();
    if (ids.isEmpty) return [];
    final result = profile.checked(
      await work.client.results.listAll({
        'studentId': profile.id,
        'periodId': {r'$in': ids.toList()},
      }),
    );
    return result.where((r) => ids.contains(r['periodId'])).toList();
  }

  @override
  void publish(List<Json> value) {
    super.publish(value);
    final requested =
        profile.directory.shell.router.address.queryParameters['modalTarget'];
    if (target == null && requested != null) select(requested);
  }

  void select(String? id) {
    if (!active || busy || !periods.any((p) => p['id'] == id)) return;
    _target.value = id;
    final agg = review?['aggregation'];
    _sources.value = (agg?['sourcePeriodIds'] as List? ?? [])
        .cast<String>()
        .toSet();
    _weights.value = {
      for (final key in sources)
        key: agg?['periodWeightsByPeriodId']?[key] ?? 1,
    };
    for (final field in fields.entries) {
      field.value.text = '${weight(field.key)}';
    }
  }

  void toggle(String id, bool? enabled) {
    if (!active ||
        busy ||
        published ||
        target == null ||
        target == id ||
        !fields.containsKey(id)) {
      return;
    }
    _sources.value = enabled == true
        ? {...sources, id}
        : ({...sources}..remove(id));
  }

  num weight(String id) => _weights.value[id] ?? 1;
  void change(String id, String value) {
    if (active && !busy && !published && sources.contains(id)) {
      _weights.value = {
        ..._weights.value,
        id: num.tryParse(value.replaceAll(',', '.')) ?? 0,
      };
    }
  }

  bool fresh(Json r) =>
      r['calculationStale'] != true &&
      (r['pendingAssessmentIds'] as List? ?? []).isEmpty &&
      (r['pendingCorrectionIds'] as List? ?? []).isEmpty;
  Json? period(String? id) => periods.where((p) => p['id'] == id).firstOrNull;
  bool _publishedPeriod(Json? row) =>
      row?['isPublished'] ?? (row?['status'] == 'published');

  Json? eligible(String id) {
    final p = period(id), t = period(target);
    if (p == null ||
        t == null ||
        id == target ||
        !_publishedPeriod(p) ||
        p['startDate'].compareTo(t['startDate']) < 0 ||
        p['endDate'].compareTo(t['endDate']) > 0) {
      return null;
    }
    for (final other in periods.where(
      (v) => v['id'] != id && sources.contains(v['id']),
    )) {
      if (p['startDate'].compareTo(other['endDate']) <= 0 &&
          other['startDate'].compareTo(p['endDate']) <= 0) {
        return null;
      }
    }
    final results = data!.where(
      (r) => r['periodId'] == id && r['status'] == 'published',
    );
    if (results.length != 1 ||
        results.single['aggregation'] != null ||
        results.single['revisedDraft'] != null ||
        !fresh(results.single)) {
      return null;
    }
    return results.single;
  }

  bool get valid =>
      active &&
      !busy &&
      data != null &&
      target != null &&
      !conflict &&
      sources.isNotEmpty &&
      sources.every(
        (id) => weight(id).isFinite && weight(id) > 0 && eligible(id) != null,
      );
  bool get matches {
    final agg = review?['aggregation'];
    final ids = agg?['sourcePeriodIds'] as List?;
    return ids != null &&
        ids.length == sources.length &&
        sources.every(
          (id) =>
              ids.contains(id) &&
              (agg['periodWeightsByPeriodId']?[id] ?? 1) == weight(id),
        );
  }

  bool get ready {
    if (!valid ||
        !matches ||
        !fresh(review!) ||
        !_publishedPeriod(period(target))) {
      return false;
    }
    final versions = rows(review!['aggregation']['sourceReportVersions'] ?? []);
    return sources.every((id) {
      final result = eligible(id)!;
      return versions.any(
        (v) =>
            v['periodId'] == id &&
            v['resultId'] == result['id'] &&
            v['version'] == result['version'],
      );
    });
  }

  bool get canCompute =>
      valid &&
      profile.can('REPORT_CARD_GENERATE') &&
      (candidates.firstOrNull?['status'] != 'published' ||
          profile.can('REPORT_CARD_PUBLISH'));
  bool get canPublish =>
      !published && ready && profile.can('REPORT_CARD_PUBLISH');
  bool get canIssue => published && ready && profile.can('REPORT_CARD_EXPORT');
  Iterable<Json> subjects(Json review) sync* {
    Iterable<Json> flatten(List<Json> items) sync* {
      for (final row in items) {
        if (row['sectionKind'] == 'subject') yield row;
        yield* flatten(rows(row['subResults'] ?? []));
      }
    }

    yield* flatten(rows(review['sectionResults'] ?? []));
  }

  String grade(Json row) {
    final Json? grading = row['grading'];
    if (grading == null) {
      return (row['average'] ?? row['overallAverage'] ?? '—').toString();
    }
    return "${(grading['reportedValue'] as num).toStringAsFixed(grading['decimalPlaces'])} / ${grading['maximum']} · ${grading['mention']['code']}";
  }

  void close() {
    if (!busy) profile.open(null);
  }

  Future<void> submit(String mode, String language) async {
    if (!switch (mode) {
      'generate' => canCompute,
      'publish' => canPublish,
      'issue' => canIssue,
      _ => false,
    }) {
      return;
    }
    final card = review;
    final now = DateTime.now().toUtc().toIso8601String();
    final requestKey = '$mode-$target-$sources-${_weights.value}-$language';
    final request = _requests.putIfAbsent(requestKey, newUuid);
    _busy.value = true;
    _failed.value = false;
    try {
      final api = work.client;
      switch (mode) {
        case 'generate':
          await api.generateReportCardResult({
            'id': candidates.firstOrNull?['id'] ?? request,
            'studentId': profile.id,
            'periodId': target,
            'generatedAt': now,
            'aggregation': {
              'source': 'report_cards',
              'sourcePeriodIds': sources.toList(),
              'periodWeightsByPeriodId': {
                for (final id in sources) id: weight(id),
              },
            },
          });
        case 'publish':
          await api.publishReportCardResult({
            'id': card!['id'],
            'studentId': profile.id,
            'periodId': target,
            'publishedAt': now,
            'reviewedDraftVersion': card['version'],
            'reviewedGradingRevision': card['gradingPolicyRevision'],
            'reviewedReportConfigurationRevision':
                card['reportConfigurationRevision'],
          });
        case 'issue':
          final result = await api.requestDocumentIssuance({
            'requestId': request,
            'templateKey': 'annual-report-card.v1',
            'sourceId': card!['id'],
            'studentId': profile.id,
            'classGroupId': card['classGroupId'],
            'academicYearId': work.yearId,
            'locale': language,
          });
          if (result['status'] == 'failed') {
            throw const FormatException('Issuance failed');
          }
      }
      if (!active) return;
      _requests.remove(requestKey);
      if (mode == 'issue') {
        _busy.value = false;
        profile.open(null);
      } else {
        await refresh();
      }
    } catch (_) {
      if (active) _failed.value = true;
    } finally {
      if (current) _busy.value = false;
    }
  }
}
