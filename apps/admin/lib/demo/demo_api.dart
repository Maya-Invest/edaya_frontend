import 'dart:convert';
import 'dart:math';

import 'package:edaya_api_client/edaya_api_client.dart';

typedef DemoRow = Map<String, dynamic>;

/// The platform API over invented records, held in memory.
///
/// It keeps the server's rules that shape the interface: revisions, request
/// ids, permissions, and which records can still change. Reloading resets it.
class DemoApi implements Transport {
  DemoApi({Set<String>? permissions, this.latency = const Duration(milliseconds: 220)})
    : permissions = permissions ?? allPermissions {
    _seed();
  }

  Set<String> permissions;
  final Duration latency;

  /// Fails the next request to a path, for tests and for looking at refusals.
  final Map<String, ApiError> failures = {};
  final List<String> calls = [];

  static const me = 'operator-amina';

  /// The server signs records with the account, not the operator.
  static String account(String operator) => operator.replaceFirst('operator', 'subject');
  static const allPermissions = {
    'PLATFORM_USER_READ', 'PLATFORM_USER_MANAGE', 'PLATFORM_SCHOOL_READ', //
    'PLATFORM_SCHOOL_MANAGE', 'PLATFORM_SETTINGS_READ', 'PLATFORM_SETTINGS_MANAGE',
    'PLATFORM_ORGANIZATION_READ', 'PLATFORM_ORGANIZATION_MANAGE', 'PLATFORM_INVITATION_READ',
    'PLATFORM_INVITATION_MANAGE', 'PLATFORM_SUPPORT_READ', 'PLATFORM_SUPPORT_MANAGE',
    'PLATFORM_SUPPORT_ACCESS', 'PLATFORM_ACCOUNT_READ', 'PLATFORM_ACCOUNT_SESSIONS_REVOKE',
    'PLATFORM_AUDIT_READ', 'PLATFORM_OPERATIONS_READ', 'PLATFORM_OPERATIONS_RETRY',
    'PLATFORM_ANALYTICS_READ', 'PLATFORM_NOTIFICATION_LOG_READ', 'S2S_CLIENT_READ',
    'S2S_CLIENT_MANAGE',
  };

  final _random = Random(7);
  final _now = DateTime.now().toUtc();
  final _answered = <String, Object?>{};
  int _ids = 0;

  late final List<DemoRow> schools,
      organizations,
      invitations,
      operators,
      cases,
      grants,
      integrations,
      jobs,
      deliveries,
      activity;
  late DemoRow settings;

  String _id(String kind) => '$kind-${(++_ids).toString().padLeft(4, '0')}';
  String _ago({int days = 0, int hours = 0, int minutes = 0}) =>
      _now.subtract(Duration(days: days, hours: hours, minutes: minutes)).toIso8601String();
  T _pick<T>(List<T> from) => from[_random.nextInt(from.length)];
  String get _today => DateTime.now().toUtc().toIso8601String();

  void _seed() {
    settings = {
      'profilePhotoMaxBytes': 5242880,
      'accountInvitationsEnabled': true,
      'automaticInvitationsDefault': true,
      'teacherCodesEnabled': true,
      'teacherCodesDefault': false,
      'creationInvitationsEnabled': true,
      'accountInvitationTtlDays': 7,
      'creationInvitationTtlDays': 14,
      'ownershipTransferTtlDays': 7,
      'sparkEnabled': false,
      'sparkDefault': false,
      'notifyEmail': true,
      'notifySms': false,
      'notifyWhatsapp': true,
      'notifyPush': true,
      'revision': 12,
      'initializedAt': _ago(days: 400),
    };
    organizations = [
      for (final (i, (name, archived)) in const [
        ('Réseau Horizon', false),
        ('Fondation Baobab', false),
        ('Groupe scolaire du Fleuve', false),
        ('Écoles Lumière', false),
        ('Collectif Atlantique', true),
      ].indexed)
        {
          'id': 'organization-$i',
          'name': name,
          'email': i == 4 ? null : 'contact$i@organisation.test',
          'phone': i.isEven ? '+224 600 00 0$i 00' : null,
          'address': i == 0 ? 'Avenue de l’Exemple, Conakry' : null,
          'archived': archived,
          'revision': 1 + i,
          'createdAt': _ago(days: 300 - i * 40),
        },
    ];
    const names = [
      ('Lycée Horizon', 'LHZ', 'Conakry', 'Guinée'),
      ('Collège Les Palmiers', 'CLP', 'Kindia', 'Guinée'),
      ('École primaire du Baobab', 'EPB', 'Thiès', 'Sénégal'),
      ('Institut Mandela', 'IMA', 'Abidjan', 'Côte d’Ivoire'),
      ('Groupe scolaire Étoile', 'GSE', 'Labé', 'Guinée'),
      ('Lycée du Fleuve', 'LDF', 'Kankan', 'Guinée'),
      ('École Les Hirondelles', 'ELH', 'Dakar', 'Sénégal'),
      ('Collège Saint-Exemple', 'CSE', 'Bouaké', 'Côte d’Ivoire'),
      ('Complexe scolaire Avenir', 'CSA', 'Conakry', 'Guinée'),
      ('Lycée Lumière', 'LLU', 'Mamou', 'Guinée'),
      ('École Le Petit Prince', 'EPP', 'Saint-Louis', 'Sénégal'),
      ('Académie du Littoral', 'ADL', 'Boké', 'Guinée'),
      ('Collège des Rivières', 'CDR', 'Faranah', 'Guinée'),
      ('École Nouvelle Vague', 'ENV', 'Dakar', 'Sénégal'),
      ('Institut Kora', 'IKO', 'Abidjan', 'Côte d’Ivoire'),
      ('Lycée Teranga', 'LTE', 'Ziguinchor', 'Sénégal'),
      ('École Les Manguiers', 'ELM', 'Kindia', 'Guinée'),
      ('Collège Moderne Azur', 'CMA', 'San-Pédro', 'Côte d’Ivoire'),
      ('Groupe scolaire Sankofa', 'GSS', 'Yamoussoukro', 'Côte d’Ivoire'),
      ('École du Rond-Point', 'ERP', 'Conakry', 'Guinée'),
      ('Lycée Les Cèdres', 'LLC', 'Nzérékoré', 'Guinée'),
      ('École Arc-en-ciel', 'EAC', 'Kaolack', 'Sénégal'),
      ('Collège Harmonie', 'CHA', 'Conakry', 'Guinée'),
      ('Institut Baraka', 'IBA', 'Siguiri', 'Guinée'),
      ('École La Colombe', 'ELC', 'Coyah', 'Guinée'),
      ('Lycée Technique Forge', 'LTF', 'Korhogo', 'Côte d’Ivoire'),
      ('École Les Tisserins', 'ELT', 'Dubréka', 'Guinée'),
      ('Collège Ubuntu', 'CUB', 'Abidjan', 'Côte d’Ivoire'),
      ('Groupe scolaire Ndiaga', 'GSN', 'Rufisque', 'Sénégal'),
      ('École Soleil Levant', 'ESL', 'Conakry', 'Guinée'),
      ('Lycée Les Flamboyants', 'LFL', 'Mbour', 'Sénégal'),
    ];
    schools = [
      for (final (i, (name, short, city, country)) in names.indexed)
        {
          'id': 'school-${i.toString().padLeft(3, '0')}',
          'name': name,
          'shortName': short,
          'city': city,
          'country': country,
          'ownerSubjectId': 'subject-owner-$i',
          'createdAt': _ago(days: 6 + i * 11),
          'revision': 1 + i % 4,
          'policy': {
            'automaticInvitations': i % 5 == 0 ? false : null,
            'teacherCodes': i % 4 == 0 ? true : null,
            'active': i != 7 && i != 19,
            'reason': i == 7
                ? 'Suspension demandée par le propriétaire pendant les travaux.'
                : i == 19
                ? 'Compte propriétaire compromis, vérification en cours.'
                : '',
            'spark': null,
            // Most schools never touch their channels, so the platform decides.
            if (i == 3)
              'notifications': {
                'enabled': ['whatsapp', 'email'],
                'preferred': 'whatsapp',
              },
            'organizationId': i % 3 == 0 ? 'organization-${i % 4}' : null,
          },
          'onboardingCompleted': i > 4,
          'onboardingStep': i > 4 ? 4 : const [2, 3, 1, 4, 2][i],
        },
    ];
    operators = [
      for (final (id, email, active, codes) in [
        (me, 'amina@demo.edaya.test', true, permissions),
        ('operator-ibrahim', 'ibrahim@demo.edaya.test', true, allPermissions),
        (
          'operator-claire',
          'claire@demo.edaya.test',
          true,
          {
            'PLATFORM_SUPPORT_READ', 'PLATFORM_SUPPORT_MANAGE', 'PLATFORM_SUPPORT_ACCESS', //
            'PLATFORM_SCHOOL_READ', 'PLATFORM_ACCOUNT_READ',
          },
        ),
        (
          'operator-moussa',
          'moussa@demo.edaya.test',
          true,
          {
            'PLATFORM_OPERATIONS_READ', 'PLATFORM_OPERATIONS_RETRY', //
            'PLATFORM_NOTIFICATION_LOG_READ', 'PLATFORM_AUDIT_READ',
          },
        ),
        ('operator-fanta', 'fanta@demo.edaya.test', false, {'PLATFORM_SCHOOL_READ'}),
      ])
        {
          'id': id,
          'subjectId': account(id),
          'email': email,
          'permissions': codes.toList(),
          'isActive': active,
          'revision': 3,
          'createdBySubjectId': 'subject-ibrahim',
          'createdAt': _ago(days: 200),
          'updatedAt': _ago(days: 14),
        },
    ];
    invitations = [
      for (final (i, (email, status, delivery, failure)) in const [
        ('directrice@lycee-savane.test', 'pending', 'sent', null),
        ('contact@ecole-rosier.test', 'pending', 'failed', 'mailbox_unavailable'),
        ('secretariat@college-delta.test', 'pending', 'pending', null),
        ('proviseur@lycee-horizon.test', 'consumed', 'sent', null),
        ('direction@palmiers.test', 'consumed', 'sent', null),
        ('bureau@institut-nord.test', 'revoked', 'sent', null),
        ('accueil@ecole-cascade.test', 'pending', 'uncertain', null),
      ].indexed)
        {
          'id': 'invitation-$i',
          'email': email,
          'locale': i == 6 ? 'en' : 'fr',
          'status': status,
          'delivery': delivery,
          'deliveryFailure': failure,
          'expiresAt': i == 2 ? _ago(days: 1) : _ago(days: -9 + i),
          'expired': i == 2,
          'createdBy': account(i.isEven ? me : 'operator-ibrahim'),
          'createdAt': _ago(days: 1 + i * 3, hours: i),
          'schoolId': status == 'consumed' ? 'school-00${i - 3}' : null,
          'consumedBy': status == 'consumed' ? 'subject-owner-${i - 3}' : null,
          'onboardingCompleted': false,
          'revision': 1,
        },
    ];
    DemoRow reply(String author, String text, bool internal, int hours) => {
      'id': _id('reply'),
      'authorId': account(author),
      'createdAt': _ago(hours: hours),
      'text': text,
      'internal': internal,
    };
    cases = [
      for (final (i, (school, subject, text, priority, status, assignee, replies)) in [
        (
          3,
          'Les parents ne reçoivent plus les bulletins',
          'Depuis lundi, aucun parent de 3e n’a reçu le bulletin du premier trimestre. Les annonces arrivent normalement.',
          'urgent',
          'in-progress',
          me,
          [
            reply(
              me,
              'Nous avons retrouvé les envois. Ils ont échoué sur WhatsApp, et nous vérifions le modèle de message.',
              false,
              20,
            ),
            reply(
              'operator-moussa',
              'Les tâches report-card.delivery de cette école sont en échec avec template_rejected. Ne pas relancer avant la correction du modèle.',
              true,
              6,
            ),
          ],
        ),
        (
          1,
          'Impossible de terminer la configuration du personnel',
          'L’étape du personnel affiche une erreur quand nous importons la liste des enseignants.',
          'high',
          'open',
          null,
          <DemoRow>[],
        ),
        (
          8,
          'Changer le propriétaire de l’école',
          'L’ancienne directrice a quitté l’établissement. Son compte est toujours propriétaire.',
          'high',
          'waiting-for-school',
          'operator-claire',
          [
            reply(
              'operator-claire',
              'Le transfert se fait dans l’application école. Pouvez-vous nous confirmer l’adresse de la nouvelle direction ?',
              false,
              44,
            ),
          ],
        ),
        (
          12,
          'Question sur les codes enseignant',
          'Nos enseignants n’ont pas tous un courriel. Pouvons-nous utiliser les codes ?',
          'normal',
          'open',
          null,
          <DemoRow>[],
        ),
        (
          7,
          'Réactivation après les travaux',
          'Les travaux seront terminés le mois prochain. Que devons-nous faire pour rouvrir l’accès ?',
          'normal',
          'waiting-for-school',
          'operator-claire',
          <DemoRow>[],
        ),
        (
          15,
          'Doublon d’élève après import',
          'Deux fiches ont été créées pour le même élève.',
          'normal',
          'resolved',
          me,
          [reply(me, 'La fiche en double a été archivée par votre administrateur.', false, 200)],
        ),
        (
          22,
          'Logo flou sur les bulletins',
          'Le logo imprimé est de mauvaise qualité.',
          'normal',
          'closed',
          'operator-claire',
          <DemoRow>[],
        ),
      ].indexed)
        {
          'id': 'case-$i',
          'schoolId': 'school-${school.toString().padLeft(3, '0')}',
          'subject': subject,
          'description': text,
          'assigneeId': assignee,
          'priority': priority,
          'status': status,
          'createdBy': i.isEven ? 'subject-owner' : account(me),
          'replies': replies,
          'revision': 1 + replies.length,
          'createdAt': _ago(days: 1 + i * 2, hours: 3),
          'updatedAt': replies.isEmpty ? _ago(days: 1 + i * 2) : replies.last['createdAt'],
        },
    ];
    grants = [
      for (final (i, (caseId, school, operator, status, minutes)) in const [
        ('case-0', 'school-003', me, 'approved', 41),
        ('case-2', 'school-008', 'operator-claire', 'requested', 12),
        ('case-5', 'school-015', me, 'approved', -2880),
      ].indexed)
        {
          'id': 'grant-$i',
          'schoolId': school,
          'caseId': caseId,
          'operatorId': operator,
          'actions': ['school.summary', 'school.structure', if (i != 1) 'school.onboarding'],
          'status': status,
          'expiresAt': _ago(minutes: -minutes),
          'ownerSubjectId': 'subject-owner',
          'approvedAt': status == 'approved' ? _ago(minutes: 60 - minutes) : null,
          'revision': 1,
          'createdAt': _ago(minutes: 65 - minutes),
        },
    ];
    integrations = [
      for (final (i, (client, school, access, state, requests, failures, spark)) in const [
        ('payroll-sync', 0, 'read', 'active', 18420, 12, false),
        ('library-catalog', 5, 'write', 'active', 2310, 0, false),
        ('spark-connector', 9, 'read', 'active', 640, 3, true),
        ('transport-planner', 11, 'read', 'expired', 96, 41, false),
        ('legacy-export', 14, 'read', 'revoked', 7, 7, false),
      ].indexed)
        {
          'id': 'integration-$i',
          'schoolId': 'school-${school.toString().padLeft(3, '0')}',
          'clientId': client,
          'accessClass': access,
          'actionScopes': [
            'STUDENT_READ',
            'SCHOOL_STRUCTURE_READ',
            if (access == 'write') 'ACADEMIC_CATALOG_MANAGE',
          ],
          'keyPrefix': 'demo_${client.substring(0, 4)}',
          'createdBySubjectId': 'subject-ibrahim',
          'createdAt': _ago(days: 120 - i * 14),
          'expiresAt': state == 'expired' ? _ago(days: 3) : (i == 0 ? _ago(days: -200) : null),
          'revokedAt': state == 'revoked' ? _ago(days: 30) : null,
          'lastUsedAt': i == 4 ? null : _ago(hours: 1 + i * 9),
          'lastFailureAt': failures == 0 ? null : _ago(days: 1 + i),
          'requestCount': requests,
          'failureCount': failures,
          'isActive': state == 'active',
          'sparkManaged': spark,
          'revision': 2,
        },
    ];
    jobs = [
      for (final (i, (kind, school, status, tries, failure, retryable)) in const [
        ('report-card.delivery', 3, 'dead', 8, 'template_rejected', true),
        ('report-card.delivery', 3, 'dead', 8, 'template_rejected', true),
        ('student-import.apply', 1, 'failed', 3, 'worker_timeout', true),
        ('announcement.fanout', 10, 'uncertain', 1, 'provider_timeout', false),
        ('media.thumbnail', 16, 'failed', 5, 'unsupported_format', false),
        ('invitation.delivery', null, 'pending', 0, null, false),
      ].indexed)
        {
          'id': 'job-$i',
          'schoolId': school == null ? null : 'school-${school.toString().padLeft(3, '0')}',
          'kind': kind,
          'status': status,
          'attempts': tries,
          'failureCode': failure,
          'updatedAt': _ago(hours: 2 + i * 5),
          'retryable': retryable,
        },
    ];
    const messages = [
      ('Bulletin du premier trimestre disponible', 'report_card.published'),
      ('Absence enregistrée ce matin', 'attendance.recorded'),
      ('Réunion parents-professeurs vendredi', 'announcement.published'),
      ('Nouvelle note en mathématiques', 'assessment.result_recorded'),
      ('Évaluation de français demain', 'assessment.due_soon'),
      ('Paiement reçu', 'payment.recorded'),
      ('Rentrée du second trimestre', 'calendar.event_reminder'),
    ];
    // Busier on weekdays, as schools are.
    final ages = <int>[];
    for (var age = 20; ages.length < 2400;) {
      ages.add(age);
      final weekend = _now.subtract(Duration(minutes: age)).weekday > 5;
      age += weekend ? 50 + _random.nextInt(40) : 6 + _random.nextInt(22);
    }
    deliveries = [
      for (var i = 0; i < 2400; i++)
        () {
          final (title, event) = messages[i % messages.length];
          final roll = _random.nextInt(100);
          final outcome = i < 6 || roll < (i ~/ 240 == 1 ? 9 : 2)
              ? 'failed'
              : roll < 5
              ? 'uncertain'
              : roll < 35
              ? 'accepted_only'
              : roll < 80
              ? 'confirmed_delivered'
              : 'read';
          final summary = i % 97 == 96 || i > 2200;
          final first = _pick(const ['whatsapp', 'email', 'push']);
          return {
            'id': 'delivery-${i.toString().padLeft(4, '0')}',
            'schoolId': i < 6
                ? 'school-003'
                : 'school-${_random.nextInt(schools.length).toString().padLeft(3, '0')}',
            'eventKey': event,
            'recipientKind': _pick(const ['guardian', 'guardian', 'student', 'teacher']),
            'recipientId': 'recipient-$i',
            'title': title,
            'status': outcome == 'failed'
                ? 'failed'
                : outcome == 'read'
                ? 'read'
                : 'sent',
            'failureReason': outcome == 'failed' ? 'template_rejected' : null,
            'createdAt': _ago(minutes: ages[i]),
            'updatedAt': _ago(minutes: ages[i] - 2),
            'detail': summary ? 'summary_only' : 'full',
            'channels': summary
                ? <DemoRow>[]
                : [
                    {
                      'channel': i < 6 ? 'whatsapp' : first,
                      'confirmation': outcome,
                      if (outcome == 'failed') 'failureCode': 'template_rejected',
                    },
                    if (i.isOdd)
                      {
                        'channel': first == 'push' ? 'email' : 'push',
                        'confirmation': 'confirmed_delivered',
                      },
                  ],
          };
        }(),
    ];
    activity = [
      for (final (i, (actor, school, action, type, reason, outcome)) in const [
        (me, 'school-003', 'support.access.read', 'support-grant', null, 'succeeded'),
        (
          'operator-moussa',
          null,
          'platform.settings.update',
          'settings',
          'Validité portée à 14 jours pour les zones rurales.',
          'succeeded',
        ),
        (
          'operator-ibrahim',
          'school-019',
          'platform.school.update',
          'school',
          'Compte propriétaire compromis, vérification en cours.',
          'succeeded',
        ),
        (
          'operator-claire',
          'school-008',
          'support.access.request',
          'support-grant',
          null,
          'succeeded',
        ),
        (
          'subject-owner',
          'school-005',
          'onboarding.school_registered',
          'school',
          null,
          'succeeded',
        ),
        (me, null, 'platform.creation-invitation.issue', 'invitation', null, 'succeeded'),
        (
          'operator-moussa',
          'school-001',
          'platform.operation.retry',
          'job',
          'Service rétabli.',
          'failed',
        ),
        (
          'operator-ibrahim',
          null,
          'platform.operator.update',
          'operator',
          'Départ de l’équipe.',
          'succeeded',
        ),
        ('operator-claire', null, 'platform.account.inspect', 'account', null, 'succeeded'),
        (me, 'school-005', 'platform.integration.create', 'integration', null, 'succeeded'),
        ('operator-claire', 'school-007', 'support.case.reply', 'support-case', null, 'succeeded'),
        ('operator-fanta', 'school-002', 'platform.school.update', 'school', null, 'denied'),
        (
          'operator-ibrahim',
          'school-007',
          'platform.school.update',
          'school',
          'Suspension demandée par le propriétaire pendant les travaux.',
          'succeeded',
        ),
      ].indexed)
        {
          'id': 'activity-$i',
          'actorId': account(actor),
          'schoolId': school,
          'action': action,
          'resourceType': type,
          'resourceId': '$type-$i',
          'reason': reason,
          'outcome': outcome,
          'createdAt': _ago(hours: 1 + i * 7),
        },
    ];
  }

  void _endAccess(String key, Object? value) {
    for (final grant in grants.where((g) => g[key] == value && g['status'] != 'revoked')) {
      _change(grant, {'status': 'revoked'});
    }
  }

  void _audit(String action, String type, String id, {String? school, String? reason}) =>
      activity.insert(0, {
        'id': _id('activity'),
        'actorId': account(me),
        'schoolId': school,
        'action': action,
        'resourceType': type,
        'resourceId': id,
        'reason': reason,
        'outcome': 'succeeded',
        'createdAt': _today,
      });

  @override
  Future<T> request<T>(String method, String path, {TransportRequestOptions? options}) async {
    calls.add('$method $path');
    await Future<void>.delayed(latency);
    final failure = failures.remove(path);
    if (failure != null) throw failure;
    final body = (options?.body as Map?)?.cast<String, dynamic>() ?? const <String, dynamic>{};
    final requestId = body['requestId'] as String?;
    Object? result;
    if (requestId != null && _answered.containsKey(requestId)) {
      result = _answered[requestId];
    } else {
      result = _answer(method, path, body);
      if (requestId != null) _answered[requestId] = result;
    }
    // A copy, as over the wire, so no screen can hold live server state.
    final copy = jsonDecode(jsonEncode(result));
    if (copy is List) return copy.cast<DemoRow>().toList() as T;
    return copy as T;
  }

  Never _refuse(int status, String code) => throw ApiError(status, {'code': code});

  void _need(String permission) {
    if (!permissions.contains(permission)) _refuse(403, 'FORBIDDEN');
  }

  DemoRow _find(List<DemoRow> rows, Object? id, [int? revision]) {
    final row = rows.where((r) => r['id'] == id).firstOrNull ?? _refuse(404, 'NOT_FOUND');
    if (revision != null && row['revision'] != revision) _refuse(409, 'ADMIN_REVISION_CONFLICT');
    return row;
  }

  void _change(DemoRow row, DemoRow values) {
    row.addAll(values);
    row['revision'] = (row['revision'] as int) + 1;
    if (row.containsKey('updatedAt')) row['updatedAt'] = _today;
  }

  bool _within(DemoRow row, String key, DemoRow q) {
    final at = DateTime.parse(row[key] as String);
    final from = q['from'] as String?, to = q['to'] as String?;
    return (from == null || !at.isBefore(DateTime.parse(from))) &&
        (to == null || !at.isAfter(DateTime.parse(to)));
  }

  List<DemoRow> _page(Iterable<DemoRow> rows, DemoRow q) => rows
      .skip((q['offset'] as num?)?.toInt() ?? 0)
      .take((q['limit'] as num?)?.toInt() ?? 25)
      .toList();

  bool _match(DemoRow q, List<Object?> texts) {
    final search = '${q['search'] ?? ''}'.toLowerCase();
    return search.isEmpty || texts.any((t) => '${t ?? ''}'.toLowerCase().contains(search));
  }

  DemoRow _school(DemoRow row) {
    final policy = row['policy'] as DemoRow;
    final organization = organizations
        .where((o) => o['id'] == policy['organizationId'])
        .firstOrNull;
    return {
      ...row,
      'effective': {
        'schoolId': row['id'],
        'revision': row['revision'],
        'systemRevision': settings['revision'],
        'allowedChannels': [
          if (settings['notifyEmail'] == true) 'email',
          if (settings['notifyWhatsapp'] == true) 'whatsapp',
          if (settings['notifyPush'] == true) 'push',
        ],
        'notifications': policy['notifications'],
        'active': policy['active'],
        'profilePhotoMaxBytes': settings['profilePhotoMaxBytes'],
        'accountInvitationsEnabled': settings['accountInvitationsEnabled'],
        'automaticInvitations':
            policy['automaticInvitations'] ?? settings['automaticInvitationsDefault'],
        'teacherCodes': policy['teacherCodes'] ?? settings['teacherCodesDefault'],
        'accountInvitationTtlDays': settings['accountInvitationTtlDays'],
        'spark': false,
        'sparkEnforcement': 'blocked',
      },
      'organization': organization,
    };
  }

  Object? _answer(String method, String path, DemoRow q) {
    final route = path.replaceFirst('/core/', '');
    switch (route) {
      case 'platform/me':
        return {
          'kind': 'platform',
          'actorId': me,
          'subjectId': 'subject-amina',
          'email': 'amina@demo.edaya.test',
          'permissions': permissions.toList(),
          'assuranceLevel': 'strong',
        };
      case 'platform-users' when method == 'GET':
        _need('PLATFORM_USER_READ');
        return operators;
      case 'platform-users':
        _need('PLATFORM_USER_MANAGE');
        if (operators.any((o) => o['email'] == q['email'])) {
          _refuse(409, 'PLATFORM_USER_EMAIL_CONFLICT');
        }
        if ('${q['email']}'.startsWith('unknown')) _refuse(404, 'PLATFORM_IDENTITY_REQUIRED');
        final row = {
          'id': _id('operator'),
          'subjectId': _id('subject'),
          'email': q['email'],
          'permissions': q['permissions'],
          'isActive': true,
          'revision': 1,
          'createdBySubjectId': 'subject-amina',
          'createdAt': _today,
          'updatedAt': _today,
        };
        operators.add(row);
        _audit('platform.operator.create', 'operator', row['id']! as String);
        return row;
      case 'platform/operators/update':
        if (q['id'] == me) _refuse(409, 'PLATFORM_USER_SELF_EDIT');
        final row = _find(operators, q['id'], q['revision'] as int);
        _change(row, {'permissions': q['permissions'], 'isActive': q['active']});
        if (q['active'] != true ||
            !(q['permissions'] as List).contains('PLATFORM_SUPPORT_ACCESS')) {
          _endAccess('operatorId', q['id']);
        }
        _audit('platform.operator.update', 'operator', '${q['id']}', reason: '${q['reason']}');
        return row;
      case 'authorization/permission-catalog':
        return {
          'items': [
            for (final (code, access) in const [
              ('SCHOOL_STRUCTURE_READ', 'read'),
              ('SCHOOL_CONFIGURE', 'write'),
              ('SCHOOL_LIFECYCLE_MANAGE', 'write'),
              ('STAFF_READ', 'read'),
              ('STAFF_MANAGE', 'write'),
              ('ACADEMIC_PROGRAM_READ', 'read'),
              ('ACADEMIC_PROGRAM_MANAGE', 'write'),
              ('ACADEMIC_CATALOG_MANAGE', 'write'),
              ('ACADEMIC_CATALOG_READ', 'read'),
              ('STUDENT_READ', 'read'),
              ('STUDENT_CREATE', 'write'),
              ('STUDENT_MANAGE', 'write'),
              ('STUDENT_NOTE_MANAGE', 'write'),
              ('STUDENT_NOTE_READ', 'read'),
              ('PARENT_READ', 'read'),
              ('PARENT_MANAGE', 'write'),
              ('ENROLLMENT_READ', 'read'),
              ('ENROLLMENT_MANAGE', 'write'),
              ('DISCIPLINE_READ', 'read'),
              ('DISCIPLINE_CREATE', 'write'),
              ('DISCIPLINE_MANAGE', 'write'),
              ('DISCIPLINE_VALIDATE', 'write'),
              ('ATTENDANCE_READ', 'read'),
              ('ATTENDANCE_RECORD', 'write'),
              ('ATTENDANCE_MANAGE', 'write'),
              ('ATTENDANCE_VALIDATE', 'write'),
              ('ASSESSMENT_READ', 'read'),
              ('ASSESSMENT_MANAGE', 'write'),
              ('GRADE_SCALE_CONFIGURE', 'write'),
              ('GRADE_READ', 'read'),
              ('GRADE_MANAGE', 'write'),
              ('GRADE_VALIDATE', 'write'),
              ('REPORT_CARD_READ', 'read'),
              ('REPORT_CARD_CONFIGURE', 'write'),
              ('REPORT_CARD_GENERATE', 'write'),
              ('REPORT_CARD_PUBLISH', 'write'),
              ('REPORT_CARD_EXPORT', 'write'),
              ('REPORT_CARD_COMMENT', 'write'),
              ('CLASS_LOGBOOK_READ', 'read'),
              ('CLASS_LOGBOOK_MANAGE', 'write'),
              ('CLASS_LOGBOOK_VALIDATE', 'write'),
              ('TIMETABLE_READ', 'read'),
              ('TIMETABLE_MANAGE', 'write'),
              ('FINANCIAL_CONFIG_READ', 'read'),
              ('FINANCIAL_CATALOG_MANAGE', 'write'),
              ('PAYMENT_READ', 'read'),
              ('PAYMENT_RECORD', 'write'),
              ('PAYMENT_ALLOCATE', 'write'),
              ('PAYMENT_CANCEL', 'write'),
              ('PAYMENT_REVERSE', 'write'),
              ('FINANCIAL_REPORT_READ', 'read'),
              ('DOCUMENT_VOID', 'write'),
              ('FAMILY_FEEDBACK_CAMPAIGN_READ', 'read'),
              ('COMMUNICATION_READ', 'read'),
              ('COMMUNICATION_DRAFT_MANAGE', 'write'),
              ('COMMUNICATION_SEND', 'write'),
              ('COMMUNICATION_SEND_BROADCAST', 'write'),
              ('RESOURCE_READ', 'read'),
              ('RESOURCE_CONFIGURE', 'write'),
              ('ATTACHMENT_READ', 'read'),
              ('ATTACHMENT_CONFIGURE', 'write'),
              ('RESOURCE_ASSIGNMENT_MANAGE', 'write'),
              ('RESOURCE_ASSIGNMENT_READ', 'read'),
              ('CLASS_READ', 'read'),
              ('OVERDUE_BALANCE_READ', 'read'),
            ])
              {'permission': code, 's2sAccess': access},
          ],
        };
      case 'platform/schools/lookup':
        final rows = schools.where(
          (s) => (q['id'] == null || s['id'] == q['id']) && _match(q, [s['name'], s['city']]),
        );
        return {
          'items': [
            for (final s in _page(rows, q))
              {
                for (final key in const ['id', 'name', 'shortName', 'city', 'country']) key: s[key],
              },
          ],
          'total': rows.length,
          'offset': q['offset'] ?? 0,
        };
      case 'platform/schools/list' || 'platform/schools/with-organizations':
        _need('PLATFORM_SCHOOL_READ');
        final rows = schools.where((s) {
          final policy = s['policy'] as DemoRow;
          return _match(q, [s['name'], s['city'], s['shortName']]) &&
              (q['active'] == null || policy['active'] == q['active']) &&
              (!q.containsKey('organizationId') || policy['organizationId'] == q['organizationId']);
        });
        return {
          'items': [
            for (final s in _page(rows, q))
              path.endsWith('list') ? (_school(s)..remove('organization')) : _school(s),
          ],
          'total': rows.length,
          'offset': q['offset'] ?? 0,
        };
      case 'platform/schools/update':
        _need('PLATFORM_SCHOOL_MANAGE');
        final row = _find(schools, q['schoolId'], q['revision'] as int);
        _change(row, {
          'policy': {
            ...row['policy'] as DemoRow,
            'active': q['active'],
            'organizationId': q['organizationId'],
            'reason': q['reason'],
          },
        });
        if (q['active'] != true) _endAccess('schoolId', q['schoolId']);
        _audit(
          'platform.school.update',
          'school',
          '${row['id']}',
          school: '${row['id']}',
          reason: '${q['reason']}',
        );
        return _school(row);
      case 'platform/organizations/list':
        _need('PLATFORM_ORGANIZATION_READ');
        return {
          'items': _page(
            organizations.where(
              (o) =>
                  _match(q, [o['name']]) &&
                  (q['ids'] == null || (q['ids'] as List).contains(o['id'])),
            ),
            q,
          ),
          'offset': q['offset'] ?? 0,
        };
      case 'platform/organizations/save':
        final values = (q['organization'] as Map).cast<String, dynamic>();
        if (q['revision'] == 0) {
          final row = {...values, 'id': q['id'], 'revision': 1, 'createdAt': _today};
          organizations.insert(0, row);
          _audit('platform.organization.save', 'organization', '${q['id']}');
          return row;
        }
        final row = _find(organizations, q['id'], q['revision'] as int);
        if (values['archived'] == true &&
            schools.any((s) => (s['policy'] as DemoRow)['organizationId'] == q['id'])) {
          _refuse(409, 'ORGANIZATION_NOT_EMPTY');
        }
        _change(row, values);
        _audit('platform.organization.save', 'organization', '${q['id']}');
        return row;
      case 'platform/creation-invitations/list':
        _need('PLATFORM_INVITATION_READ');
        return {
          'items': _page(invitations.where((i) => _match(q, [i['email']])), q),
        };
      case 'platform/creation-invitations/issue':
        if (settings['accountInvitationsEnabled'] == false ||
            settings['creationInvitationsEnabled'] == false) {
          _refuse(409, 'INVITATION_SENDING_PAUSED');
        }
        final row = {
          'id': _id('invitation'),
          'email': q['email'],
          'locale': q['locale'],
          'status': 'pending',
          'delivery': 'pending',
          'deliveryFailure': null,
          'expiresAt': _ago(days: -(settings['creationInvitationTtlDays'] as int)),
          'expired': false,
          'createdBy': account(me),
          'createdAt': _today,
          'schoolId': null,
          'onboardingCompleted': false,
          'revision': 1,
        };
        invitations.insert(0, row);
        _audit('platform.creation-invitation.issue', 'invitation', '${row['id']}');
        return row;
      case 'platform/creation-invitations/act':
        final row = _find(invitations, q['id'], q['revision'] as int);
        if (row['status'] != 'pending') _refuse(409, 'INVITATION_STALE_TRANSITION');
        _change(
          row,
          q['action'] == 'revoke'
              ? {'status': 'revoked'}
              : {
                  'delivery': 'sent',
                  'deliveryFailure': null,
                  'expired': false,
                  'expiresAt': _ago(days: -(settings['creationInvitationTtlDays'] as int)),
                },
        );
        _audit('platform.creation-invitation.${q['action']}', 'invitation', '${q['id']}');
        return row;
      case 'platform/settings/get':
        return settings;
      case 'platform/settings/update':
        if (q['revision'] != settings['revision']) _refuse(409, 'ADMIN_REVISION_CONFLICT');
        settings = {
          ...settings,
          ...(q['settings'] as Map).cast<String, dynamic>(),
          'revision': (settings['revision'] as int) + 1,
        };
        _audit('platform.settings.update', 'settings', 'settings', reason: '${q['reason']}');
        return settings;
      case 'platform/support/list':
        _need('PLATFORM_SUPPORT_READ');
        return {
          'items': _page(
            cases.where(
              (c) =>
                  _match(q, [c['subject'], c['description']]) &&
                  (q['unresolved'] != true || !const ['resolved', 'closed'].contains(c['status'])),
            ),
            q,
          ),
        };
      case 'platform/support/create':
        final row = {
          'id': _id('case'),
          'schoolId': q['schoolId'],
          'subject': q['subject'],
          'description': q['description'],
          'assigneeId': null,
          'priority': 'normal',
          'status': 'open',
          'createdBy': account(me),
          'replies': <DemoRow>[],
          'revision': 1,
          'createdAt': _today,
          'updatedAt': _today,
        };
        cases.insert(0, row);
        _audit('support.case.create', 'support-case', '${row['id']}', school: '${q['schoolId']}');
        return row;
      case 'platform/support/update':
        final row = _find(cases, q['id'], q['revision'] as int);
        _change(row, {
          for (final key in const ['assigneeId', 'priority', 'status']) key: q[key],
        });
        if (const ['resolved', 'closed'].contains(q['status'])) _endAccess('caseId', q['id']);
        _audit('support.case.update', 'support-case', '${q['id']}', school: '${row['schoolId']}');
        return row;
      case 'platform/support/reply':
        final row = _find(cases, q['id'], q['revision'] as int);
        _change(row, {
          'replies': [
            ...row['replies'] as List,
            {
              'id': _id('reply'),
              'authorId': account(me),
              'createdAt': _today,
              'text': q['text'],
              'internal': q['internal'],
            },
          ],
        });
        _audit('support.case.reply', 'support-case', '${q['id']}', school: '${row['schoolId']}');
        return row;
      case 'platform/support/grants':
        return {'items': _page(grants, q)};
      case 'platform/support/request-access':
        final source = _find(cases, q['caseId']);
        final row = {
          'id': _id('grant'),
          'schoolId': source['schoolId'],
          'caseId': source['id'],
          'operatorId': me,
          'actions': q['actions'],
          'status': 'requested',
          'expiresAt': _ago(minutes: -(q['minutes'] as int)),
          'ownerSubjectId': 'subject-owner',
          'approvedAt': null,
          'revision': 1,
          'createdAt': _today,
        };
        grants.insert(0, row);
        _audit(
          'support.access.request',
          'support-grant',
          '${row['id']}',
          school: '${source['schoolId']}',
        );
        return row;
      case 'platform/support/decide-access':
        final row = _find(grants, q['id'], q['revision'] as int);
        _change(row, {'status': 'revoked'});
        return row;
      case 'platform/support/read':
        final grant = _find(grants, q['grantId']);
        final school = _find(schools, grant['schoolId']);
        _audit('support.access.read', 'support-grant', '${grant['id']}', school: '${school['id']}');
        return {
          'schoolId': school['id'],
          'action': q['action'],
          if (q['action'] == 'school.summary')
            'summary': {
              for (final key in const ['name', 'city', 'country']) key: school[key],
            },
          if (q['action'] == 'school.structure')
            'structure': {'academicYears': 2, 'gradeLevels': 7, 'classGroups': 24},
          if (q['action'] == 'school.onboarding')
            'onboarding': {
              'completed': school['onboardingCompleted'],
              'step': school['onboardingStep'],
            },
        };
      case 'platform/metrics/attention':
        return {
          'jobs': jobs.where((j) => j['retryable'] == true).length,
          'schools': schools.where((s) => (s['policy'] as DemoRow)['active'] == false).length,
          'support': cases.where((c) => !const ['resolved', 'closed'].contains(c['status'])).length,
        };
      case 'platform/metrics/get':
        _need('PLATFORM_ANALYTICS_READ');
        return {
          'asOf': _today,
          'timeZone': 'UTC',
          'coverageStart': _ago(days: 90).substring(0, 10),
          'humanActive7': 22,
          'humanActive30': 27,
          'machineRequests30': 21473,
          'schools': schools.length,
          'invitationCohort': {
            'from': _ago(days: 30),
            'to': _today,
            'issued': 12,
            'converted': 7,
            'onboardingCompleted': 4,
          },
        };
      case 'platform/metrics/deliveries':
        _need('PLATFORM_NOTIFICATION_LOG_READ');
        final days = q['days'] as int;
        final start = DateTime.utc(_now.year, _now.month, _now.day - days + 1);
        return {
          'from': start.toIso8601String(),
          'to': _now.toIso8601String(),
          'daily': [
            for (var i = 0; i < days; i++)
              () {
                final date = start.add(Duration(days: i)).toIso8601String().substring(0, 10);
                final rows = deliveries.where((d) => '${d['createdAt']}'.startsWith(date));
                int count(String outcome) => rows
                    .where((d) => (d['channels'] as List).any((c) => c['confirmation'] == outcome))
                    .length;
                return {
                  'date': date,
                  'total': rows.length,
                  'failed': count('failed'),
                  'uncertain': count('uncertain'),
                  'summaryOnly': rows.where((d) => d['detail'] == 'summary_only').length,
                };
              }(),
          ],
        };
      case 'platform/activity/list':
        _need('PLATFORM_AUDIT_READ');
        return {
          'items': _page(
            activity.where(
              (a) =>
                  const [
                    'schoolId',
                    'actorId',
                    'action',
                    'outcome',
                  ].every((key) => q[key] == null || a[key] == q[key]) &&
                  _within(a, 'createdAt', q),
            ),
            q,
          ),
        };
      case 'platform/operations/list':
        _need('PLATFORM_OPERATIONS_READ');
        return {
          'items': _page(
            jobs.where(
              (j) =>
                  const [
                    'schoolId',
                    'kind',
                    'status',
                    'failureCode',
                    'retryable',
                  ].every((key) => q[key] == null || j[key] == q[key]) &&
                  _within(j, 'updatedAt', q),
            ),
            q,
          ),
        };
      case 'platform/operations/retry':
        final row = _find(jobs, q['id']);
        jobs.remove(row);
        _audit(
          'platform.operation.retry',
          'job',
          '${q['id']}',
          school: '${q['schoolId']}',
          reason: '${q['reason']}',
        );
        return {'accepted': true};
      case 'platform/accounts/inspect':
        _need('PLATFORM_ACCOUNT_READ');
        final email = '${q['email']}';
        _audit('platform.account.inspect', 'account', 'account');
        if (email.startsWith('unknown')) return null;
        return {
          'subjectId': 'subject-found',
          'email': email,
          'status': 'active',
          'identifiers': [
            {'kind': 'email', 'value': email},
            {'kind': 'phone', 'value': '+224 600 00 00 00'},
          ],
          'totpEnabled': false,
          'activeSessions': 3,
          'linkedSchoolIds': ['school-000', 'school-008'],
        };
      case 'platform/accounts/revoke-sessions':
        _audit('platform.account.sessions-revoked', 'account', 'account', reason: '${q['reason']}');
        return {'eventId': _id('event'), 'auditProjectionPending': false};
      case 'platform/notification-deliveries/list':
        _need('PLATFORM_NOTIFICATION_LOG_READ');
        final rows = deliveries.where(
          (d) =>
              const [
                'schoolId',
                'eventKey',
                'recipientKind',
                'recipientId',
              ].every((key) => q[key] == null || d[key] == q[key]) &&
              (q['channel'] == null && q['outcome'] == null ||
                  (d['channels'] as List).any(
                    (c) =>
                        (q['channel'] == null || c['channel'] == q['channel']) &&
                        (q['outcome'] == null || c['confirmation'] == q['outcome']),
                  )) &&
              _within(d, 'createdAt', q),
        );
        final offset = (q['offset'] as num?)?.toInt() ?? 0;
        final limit = (q['limit'] as num?)?.toInt() ?? 25;
        return {
          'items': _page(rows, q),
          if (offset + limit < rows.length) 'nextOffset': offset + limit,
        };
      case 'platform/notification-deliveries/inspect':
        return _inspection(_find(deliveries, q['deliveryId']));
      case 'platform/integrations/list':
        _need('S2S_CLIENT_READ');
        return {
          'items': _page(
            integrations.where((i) => q['schoolId'] == null || i['schoolId'] == q['schoolId']),
            q,
          ),
          'offset': q['offset'] ?? 0,
        };
      case 'platform/integrations/create':
        final row = {
          'id': _id('integration'),
          for (final key in const ['schoolId', 'clientId', 'accessClass', 'actionScopes'])
            key: q[key],
          'expiresAt': q['expiresAt'],
          'keyPrefix': 'demo_new1',
          'createdBySubjectId': 'subject-amina',
          'createdAt': _today,
          'revokedAt': null,
          'lastUsedAt': null,
          'lastFailureAt': null,
          'requestCount': 0,
          'failureCount': 0,
          'isActive': true,
          'sparkManaged': false,
          'revision': 1,
        };
        integrations.insert(0, row);
        _audit(
          'platform.integration.create',
          'integration',
          '${row['id']}',
          school: '${q['schoolId']}',
        );
        return {...row, 'apiKey': 'demo-key-not-a-secret'};
      case 'platform/integrations/update':
        final row = _find(integrations, q['id'], q['revision'] as int);
        _change(row, {
          for (final key in const ['accessClass', 'actionScopes', 'expiresAt']) key: q[key],
          'isActive': true,
        });
        return row;
      case 'platform/integrations/rotate':
        final row = _find(integrations, q['id'], q['revision'] as int);
        _change(row, {'keyPrefix': 'demo_next'});
        return {...row, 'apiKey': 'demo-key-not-a-secret-either'};
      case 'platform/integrations/revoke':
        final row = _find(integrations, q['id'], q['revision'] as int);
        _change(row, {'isActive': false, 'revokedAt': _today});
        return row;
    }
    throw UnsupportedError('The demo has no answer for $method $path');
  }

  DemoRow _inspection(DemoRow row) {
    final at = DateTime.parse(row['createdAt'] as String);
    String later(int seconds) => at.add(Duration(seconds: seconds)).toIso8601String();
    return {
      'delivery': {...row}
        ..remove('channels')
        ..remove('detail'),
      'detail': row['detail'],
      'contactsMasked': true,
      'job': {
        'status': row['status'] == 'failed' ? 'failed' : 'completed',
        'createdAt': row['createdAt'],
        'updatedAt': row['updatedAt'],
      },
      if (row['detail'] == 'full')
        'snapshot': {
          'language': 'fr',
          'content': {
            'push': {'title': row['title'], 'body': 'Ouvrez EDAYA pour en savoir plus.'},
            'email': {
              'subject': row['title'],
              'body': 'Bonjour, une nouvelle information vous attend dans EDAYA.',
            },
            'sms': {'body': '${row['title']}. Ouvrez EDAYA.'},
          },
          'whatsapp': {'parameters': <String, dynamic>{}},
        },
      'channels': [
        for (final channel in (row['channels'] as List).cast<DemoRow>())
          {
            ...channel,
            'adapterChannel': channel['channel'],
            'status': channel['confirmation'] == 'failed' ? 'failed' : 'sent',
            'destination': channel['channel'] == 'email'
                ? 'p•••••@exemple.test'
                : channel['channel'] == 'push'
                ? '2 appareils'
                : '+224 6•• •• •• 41',
            'uncertain': channel['confirmation'] == 'uncertain',
            'attempts': [
              if (channel['confirmation'] == 'failed')
                {
                  'attemptId': 'a0',
                  'method': channel['channel'],
                  'status': 'failed',
                  'accepted': false,
                  'uncertain': false,
                  'failureCode': 'provider_timeout',
                  'createdAt': later(2),
                  'updatedAt': later(12),
                  'receipts': <DemoRow>[],
                },
              {
                'attemptId': 'a1',
                'method': channel['channel'],
                'status': channel['confirmation'] == 'failed' ? 'failed' : 'sent',
                'accepted': channel['confirmation'] != 'failed',
                'uncertain': channel['confirmation'] == 'uncertain',
                'failureCode': channel['failureCode'],
                'createdAt': later(64),
                'updatedAt': later(66),
                'receipts': [
                  if (const ['confirmed_delivered', 'read'].contains(channel['confirmation']))
                    {'status': 'delivered', 'providerMessageId': 'demo', 'occurredAt': later(69)},
                  if (channel['confirmation'] == 'read')
                    {'status': 'read', 'providerMessageId': 'demo', 'occurredAt': later(340)},
                ],
              },
            ],
          },
      ],
    };
  }
}
