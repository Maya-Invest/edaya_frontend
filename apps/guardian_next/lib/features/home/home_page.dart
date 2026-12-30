import 'dart:async';

import 'package:edaya_shared/edaya_shared.dart';
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../app/grades.dart';
import '../../app/guardian_words.dart';
import '../../app/money.dart';
import '../../app/when.dart';
import '../../live/runtime.dart';
import '../calendar/models/calendar_session.dart';
import '../context/academic_year_controller.dart';
import '../context/student_context_controller.dart';
import 'dashboard_controller.dart';
import 'home_figures_controller.dart';
import 'today_panel.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});
  @override
  Widget build(BuildContext context) => LWatch(() {
    if (!prototypeIsLive(context)) return const _Dashboard();
    final student = context.levit.find<StudentContextController>();
    final year = context.levit.find<AcademicYearController>();
    final id = student.activeStudentId;
    final yearId = year.selectedYearId.value;
    if (id == null || yearId == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          MobileNote(
            icon: Icons.person_outline,
            text: year.errorMessage.value.isNotEmpty
                ? year.errorMessage.value
                : words(
                    context,
                    'Sélectionnez un enfant pour continuer.',
                    'Select a child to continue.',
                  ),
          ),
        ],
      );
    }
    return _LiveDashboard(
      key: ValueKey((
        id,
        yearId,
        student.activeStudent.value?.schoolId,
        student.classGroupId.value,
        student.schoolTimeZone.value,
        context.levit.find<AppSessionController>().grants.value?.actorId,
        context.levit.find<AppSessionController>().user.value?.id,
      )),
      id: id,
      year: yearId,
      school: student.activeStudent.value!.schoolId,
    );
  });
}

class _LiveDashboard extends LScopedView<DashboardController> {
  const _LiveDashboard({
    super.key,
    required this.id,
    required this.year,
    required this.school,
  });
  final String id, year, school;

  @override
  void onConfigureScope(LevitScope scope) {
    final client = scope.find<SchoolClientFactory>()();
    final student = scope.find<StudentContextController>();
    scope.put<DashboardController>(
      () => DashboardController(
        client: client,
        studentId: id,
        yearId: year,
        schoolId: school,
        timeZone: student.schoolTimeZone.value,
        classGroupId: student.classGroupId.value,
      ),
    );
    scope.put<HomeFiguresController>(
      () => HomeFiguresController(
        client: client,
        studentId: id,
        yearId: year,
        timeZone: student.schoolTimeZone.value,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, DashboardController controller) =>
      _Dashboard(
        controller: controller,
        figures: context.levit.find<HomeFiguresController>(),
      );
}

class _Dashboard extends StatefulWidget {
  const _Dashboard({this.controller, this.figures});
  final DashboardController? controller;
  final HomeFiguresController? figures;
  @override
  State<_Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<_Dashboard> with WidgetsBindingObserver {
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _visibility();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visibility();
  }

  void _visibility() {
    final visible =
        ModalRoute.isCurrentOf(context) != false &&
        (WidgetsBinding.instance.lifecycleState == null ||
            WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed);
    widget.controller?.setVisible(visible);
    // Figures follow the same rule: read again each time Home comes back.
    if (visible && !_visible) unawaited(widget.figures?.load());
    _visible = visible;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _visibility();

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller?.setVisible(false);
    super.dispose();
  }

  Future<void> _refresh() async {
    await Future.wait([?widget.controller?.refresh(), ?widget.figures?.load()]);
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final c = widget.controller, figures = widget.figures;
    final data = c?.highlights.value ?? const <String, Object?>{};
    final failed = c?.errors.value ?? const <String>{};
    final now = c?.now.value ?? SchoolClock.now();
    final ahead = figures?.ahead.value ?? const <CalendarSession>[];
    final assessment = ahead.where((s) => s.assessment).firstOrNull;
    final read = c == null || c.highlightsRead.value;
    final tiles = _Tiles(data: data, failed: failed, read: read, now: now);
    return MobilePage(
      storageKey: const PageStorageKey('home'),
      onRefresh: _refresh,
      top: TodayPanel(
        sessions: c == null ? const [] : c.sessions.value,
        attendance: c?.attendance.value ?? const {},
        attendanceFailed: failed.contains('attendance'),
        failed: failed.contains('sessions'),
        now: now,
        next: ahead.firstOrNull,
        onRetry: _refresh,
      ),
      children: [
        if (c != null && failed.isNotEmpty) ...[
          MobileNote(
            icon: Icons.cloud_off_outlined,
            text: words(
              context,
              'Certaines informations sont indisponibles.',
              'Some information is unavailable.',
            ),
            action: words(context, 'Actualiser', 'Refresh'),
            onAction: _refresh,
          ),
          const SizedBox(height: 10),
        ],
        if (assessment != null) ...[
          _NextAssessment(session: assessment, now: now),
          const SizedBox(height: 10),
        ],
        tiles.fees(context, figures?.money.value),
        const SizedBox(height: 10),
        MobileTiles(
          children: [
            tiles.results(context, figures?.result.value),
            tiles.messages(context),
            tiles.attendance(context),
            tiles.progress(context),
          ],
        ),
        const SizedBox(height: 10),
        MobileRows(children: [tiles.record(context), tiles.feedback(context)]),
      ],
    );
  });
}

/// The one date a family prepares for.
class _NextAssessment extends StatelessWidget {
  const _NextAssessment({required this.session, required this.now});

  final CalendarSession session;
  final DateTime now;

  @override
  Widget build(BuildContext context) => MobileCard(
    padding: EdgeInsets.zero,
    child: MobileRow(
      icon: Icons.fact_check_outlined,
      iconColor: MobileColors.of(context).warn,
      title: words(
        context,
        'Évaluation ${distanceText(context, session.startsAt, now)} : ${session.subject}',
        'Assessment ${distanceText(context, session.startsAt, now)}: ${session.subject}',
      ),
      subtitle: [
        if (session.title != session.subject) session.title,
        '${dayText(context, session.startsAt)}, ${clockText(context, session.startsAt)}',
      ].join(' · '),
      onTap: () => context.push(
        '/session/${Uri.encodeComponent(session.id)}',
        extra: session.kind,
      ),
    ),
  );
}

/// Each tile answers its question. A failed read says so, never zero.
class _Tiles {
  const _Tiles({
    required this.data,
    required this.failed,
    required this.read,
    required this.now,
  });

  final Map<String, Object?> data;
  final Set<String> failed;
  final bool read;
  final DateTime now;

  int count(String key) => (data[key] as num?)?.toInt() ?? 0;

  String? _missing(BuildContext context, String key) => failed.contains(key)
      ? words(context, 'Indisponible', 'Unavailable')
      : read
      ? null
      : words(context, 'Chargement…', 'Loading…');

  Widget fees(BuildContext context, HomeMoney? money) {
    final missing = money == null ? _missing(context, 'fees') : null;
    final overdue = money?.overdue ?? count('overdue');
    final due = data['dueDate'];
    final owes = money == null ? count('balance') > 0 : money.outstanding > 0;
    final status = missing != null
        ? null
        : overdue > 0
        ? MobileStatus(
            tone: MobileTone.error,
            label: context.tr.overdueChargesCount(overdue),
          )
        : owes && due is DateTime
        ? MobileStatus(
            tone: daysUntil(due, now) <= 7
                ? MobileTone.warning
                : MobileTone.neutral,
            icon: Icons.event_outlined,
            label: words(
              context,
              'Échéance ${distanceText(context, due, now)}',
              'Due ${distanceText(context, due, now)}',
            ),
          )
        : null;
    final paid = money == null || money.expected <= 0
        ? null
        : (money.paid / money.expected).clamp(0.0, 1.0);
    return MobileTile(
      icon: Icons.account_balance_wallet_outlined,
      label: owes
          ? words(context, 'Frais à régler', 'Fees to pay')
          : words(context, 'Frais', 'Fees'),
      figure: money != null && owes
          ? moneyText(context, money.outstanding, money.currency)
          : missing == null && !owes
          ? words(context, 'Tout est réglé', 'All settled')
          : null,
      caption:
          missing ??
          (owes && due is DateTime
              ? daysUntil(due, now) < 0
                    ? words(
                        context,
                        'Échéance du ${dateText(context, due)} dépassée',
                        'Was due ${dateText(context, due)}',
                      )
                    : words(
                        context,
                        'Prochaine échéance le ${dateText(context, due)}',
                        'Next due ${dateText(context, due)}',
                      )
              : null),
      status: status,
      below: paid == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: [
                MobileBar(value: paid),
                Text(
                  words(
                    context,
                    '${moneyText(context, money!.paid, money.currency)} payés sur ${moneyText(context, money.expected, money.currency)}',
                    '${moneyText(context, money.paid, money.currency)} paid of ${moneyText(context, money.expected, money.currency)}',
                  ),
                  style: _detail(context),
                ),
              ],
            ),
      onTap: () => context.push('/fees'),
    );
  }

  Widget results(BuildContext context, HomeResult? result) {
    final missing = result == null ? _missing(context, 'results') : null;
    final average = result?.average;
    final grade = result == null
        ? null
        : gradeParts(context, {'average': average, 'grading': result.grading});
    return MobileTile(
      icon: Icons.assessment_outlined,
      label: words(context, 'Résultats', 'Results'),
      figure: grade == null ? null : '${grade.value} ${grade.scale}',
      caption:
          missing ??
          (average != null
              ? words(
                  context,
                  'Moyenne · ${result!.period}',
                  'Average · ${result.period}',
                )
              : count('reports') > 0
              ? words(context, 'Bulletin disponible', 'Report card available')
              : count('marks') > 0
              ? context.tr.availableMarks(count('marks'))
              : words(
                  context,
                  'Pas encore de note cette période',
                  'No marks yet this period',
                )),
      status: average == null
          ? null
          : result!.published
          ? MobileStatus(
              tone: MobileTone.success,
              label: words(context, 'Bulletin publié', 'Report published'),
            )
          : MobileStatus(
              icon: Icons.pending_outlined,
              label: words(context, 'Provisoire', 'Provisional'),
            ),
      // The page opens on the period the tile speaks of.
      onTap: () => context.push(
        Uri(
          path: '/scolarite/notes',
          queryParameters: result == null ? null : {'period': result.periodId},
        ).toString(),
      ),
    );
  }

  Widget messages(BuildContext context) {
    final missing = _missing(context, 'inbox');
    final unread = missing == null ? count('unread') : 0;
    return MobileTile(
      icon: Icons.forum_outlined,
      label: 'Messages',
      attention: unread > 0,
      figure: unread > 0 ? '$unread' : null,
      caption:
          missing ??
          (unread > 0
              ? words(
                  context,
                  unread == 1 ? 'message non lu' : 'messages non lus',
                  unread == 1 ? 'unread message' : 'unread messages',
                )
              : words(context, 'Tout est lu', 'All read')),
      onTap: () => context.push('/inbox'),
    );
  }

  Widget attendance(BuildContext context) {
    final missing = _missing(context, 'attendance');
    final absent = count('absent'), late = count('late');
    return MobileTile(
      icon: Icons.how_to_reg_outlined,
      label: words(context, 'Présences', 'Attendance'),
      figure: missing != null
          ? null
          : absent > 0
          ? '$absent'
          : late > 0
          ? '$late'
          : null,
      caption:
          missing ??
          (absent > 0
              ? [
                  words(
                    context,
                    absent == 1 ? 'absence' : 'absences',
                    absent == 1 ? 'absence' : 'absences',
                  ),
                  if (late > 0)
                    words(
                      context,
                      '$late ${late == 1 ? 'retard' : 'retards'}',
                      '$late late',
                    ),
                ].join(' · ')
              : late > 0
              ? words(context, late == 1 ? 'retard' : 'retards', 'late')
              : words(
                  context,
                  'Aucune absence signalée',
                  'No absence reported',
                )),
      onTap: () => context.push('/calendar?tab=history'),
    );
  }

  Widget progress(BuildContext context) {
    final missing = _missing(context, 'progress');
    final value = missing == null ? data['progress'] as num? : null;
    return MobileTile(
      icon: Icons.menu_book_outlined,
      label: words(context, 'Programme', 'Curriculum'),
      figure: value == null ? null : '${value.round()} %',
      caption:
          missing ??
          (value == null
              ? words(
                  context,
                  'Leçons et cahier de texte',
                  'Lessons and logbook',
                )
              : words(context, 'du programme vu', 'of the curriculum covered')),
      below: value == null ? null : MobileBar(value: value / 100),
      onTap: () => context.push('/scolarite/progress'),
    );
  }

  Widget record(BuildContext context) {
    final missing = _missing(context, 'child');
    final photo = missing == null ? data['photo'] : null;
    return MobileRow(
      icon: Icons.badge_outlined,
      title: words(context, 'Dossier de l’enfant', 'Child record'),
      subtitle:
          missing ??
          (count('documents') > 0
              ? context.tr.availableDocuments(count('documents'))
              : words(context, 'Photo et documents', 'Photo and documents')),
      trailing: switch (photo) {
        'rejected' => MobileStatus(
          tone: MobileTone.warning,
          icon: Icons.add_a_photo_outlined,
          label: words(context, 'Photo à refaire', 'New photo needed'),
        ),
        'pending' => MobileStatus(
          icon: Icons.hourglass_empty,
          label: words(context, 'Photo en validation', 'Photo in review'),
        ),
        _ => null,
      },
      onTap: () => context.push('/child'),
    );
  }

  Widget feedback(BuildContext context) {
    final missing = _missing(context, 'surveys');
    final surveys = missing == null ? count('surveys') : 0;
    return MobileRow(
      icon: Icons.rate_review_outlined,
      title: words(context, 'Votre avis', 'Your feedback'),
      subtitle:
          missing ??
          (surveys > 0
              ? context.tr.surveyCount(surveys)
              : words(
                  context,
                  'Aucun questionnaire en cours',
                  'No open questionnaire',
                )),
      unread: surveys > 0,
      onTap: () => context.push('/inbox/avis'),
    );
  }

  TextStyle? _detail(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.bodyMedium?.copyWith(
      fontSize: MobileText.detail,
      color: theme.colorScheme.onSurfaceVariant,
    );
  }
}
