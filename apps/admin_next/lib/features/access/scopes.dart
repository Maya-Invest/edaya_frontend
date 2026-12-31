import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/widgets.dart';

typedef _Copy = (String, String);

const _verbs = <String, _Copy>{
  'READ': ('read', 'consulter'),
  'MANAGE': ('manage', 'gérer'),
  'CREATE': ('create', 'créer'),
  'CONFIGURE': ('configure', 'configurer'),
  'VALIDATE': ('validate', 'valider'),
  'RECORD': ('record', 'saisir'),
  'GENERATE': ('generate', 'générer'),
  'PUBLISH': ('publish', 'publier'),
  'EXPORT': ('export', 'exporter'),
  'COMMENT': ('comment', 'commenter'),
  'ALLOCATE': ('allocate', 'affecter'),
  'CANCEL': ('cancel', 'annuler'),
  'REVERSE': ('reverse', 'contre-passer'),
  'VOID': ('void', 'annuler'),
  'SEND': ('send', 'envoyer'),
  'SEND_BROADCAST': ('send to everyone', 'envoyer à tous'),
};

const _school = ('School', 'École'),
    _people = ('People', 'Personnes'),
    _academics = ('Academics', 'Scolarité'),
    _grades = ('Assessment and grades', 'Évaluations et notes'),
    _life = ('School life', 'Vie scolaire'),
    _finance = ('Finance', 'Finances'),
    _communication = ('Communication', 'Communication'),
    _files = ('Resources and files', 'Ressources et fichiers'),
    _other = ('Other', 'Autres');

const _subjects = <String, (_Copy, _Copy)>{
  'SCHOOL': (_school, ('School', 'École')),
  'SCHOOL_STRUCTURE': (_school, ('School structure', 'Structure de l’école')),
  'SCHOOL_LIFECYCLE': (_school, ('School lifecycle', 'Cycle de vie de l’école')),
  'STAFF': (_people, ('Staff', 'Personnel')),
  'STUDENT': (_people, ('Students', 'Élèves')),
  'STUDENT_NOTE': (_people, ('Student notes', 'Notes sur les élèves')),
  'PARENT': (_people, ('Parents', 'Parents')),
  'ENROLLMENT': (_people, ('Enrollments', 'Inscriptions')),
  'ACADEMIC_PROGRAM': (_academics, ('Programs', 'Programmes')),
  'ACADEMIC_CATALOG': (_academics, ('Subject catalog', 'Catalogue des matières')),
  'CLASS': (_academics, ('Classes', 'Classes')),
  'TIMETABLE': (_academics, ('Timetables', 'Emplois du temps')),
  'CLASS_LOGBOOK': (_academics, ('Class logbook', 'Cahier de textes')),
  'ASSESSMENT': (_grades, ('Assessments', 'Évaluations')),
  'GRADE': (_grades, ('Grades', 'Notes')),
  'GRADE_SCALE': (_grades, ('Grading scales', 'Barèmes')),
  'REPORT_CARD': (_grades, ('Report cards', 'Bulletins')),
  'ATTENDANCE': (_life, ('Attendance', 'Présences')),
  'DISCIPLINE': (_life, ('Discipline', 'Discipline')),
  'PAYMENT': (_finance, ('Payments', 'Paiements')),
  'FINANCIAL_CONFIG': (_finance, ('Financial setup', 'Configuration financière')),
  'FINANCIAL_CATALOG': (_finance, ('Fee catalog', 'Catalogue des frais')),
  'FINANCIAL_REPORT': (_finance, ('Financial reports', 'Rapports financiers')),
  'OVERDUE_BALANCE': (_finance, ('Overdue balances', 'Soldes en retard')),
  'DOCUMENT': (_finance, ('Issued documents', 'Documents émis')),
  'COMMUNICATION': (_communication, ('Messages', 'Messages')),
  'COMMUNICATION_DRAFT': (_communication, ('Message drafts', 'Brouillons de messages')),
  'FAMILY_FEEDBACK_CAMPAIGN': (_communication, ('Family surveys', 'Enquêtes auprès des familles')),
  'RESOURCE': (_files, ('Resources', 'Ressources')),
  'RESOURCE_ASSIGNMENT': (_files, ('Resource assignments', 'Attributions de ressources')),
  'ATTACHMENT': (_files, ('Attachments', 'Pièces jointes')),
};

(_Copy?, _Copy?, _Copy?) _parse(String code) {
  // The longest verb wins, so SEND_BROADCAST is not read as BROADCAST.
  final verb =
      (_verbs.keys.where((v) => code.endsWith('_$v')).toList()..sort((a, b) => b.length - a.length))
          .firstOrNull;
  if (verb == null) return (null, null, null);
  final subject = _subjects[code.substring(0, code.length - verb.length - 1)];
  return (subject?.$1, subject?.$2, _verbs[verb]);
}

/// What an integration may do, in words. The API sends codes only, so a code
/// added later shows as itself until it is named here.
String scopeLabel(BuildContext context, String code) => switch (_parse(code)) {
  (_, final subject?, final verb?) =>
    '${context.t(subject.$1, subject.$2)}${context.t(': ', ' : ')}${context.t(verb.$1, verb.$2)}',
  _ => code,
};

String scopeGroup(BuildContext context, String code) {
  final (en, fr) = _parse(code).$1 ?? _other;
  return context.t(en, fr);
}
