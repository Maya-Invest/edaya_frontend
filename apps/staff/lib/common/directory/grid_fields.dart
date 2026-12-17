import 'package:edaya_web_design/edaya.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/router/destination.dart';

typedef Field = ({
  String name,
  DeskField role,
  String? sort,
  String Function(Json) text,
});

List<Field> fieldsFor(
  Destination kind,
  Map<String, String> classes,
  StaffLabels labels,
) {
  final t = labels.t;
  final students = kind == Destination.students;
  return <Field>[
    (name: t('Nom', 'Name'), role: DeskField.person, sort: 'name', text: name),
    (
      name: t('Identifiant', 'Identifier'),
      role: DeskField.identifier,
      sort: null,
      text: (r) => r['identifier'] ?? '—',
    ),
    if (students) ...[
      (
        name: t('Classe', 'Class'),
        role: DeskField.text,
        sort: 'class',
        text: (r) => classes[r['classId']] ?? '—',
      ),
      (
        name: t('Moyenne', 'Average'),
        role: DeskField.number,
        sort: 'average',
        text: (r) =>
            (r['average'] as num?)
                ?.toStringAsFixed(2)
                .replaceAll('.', t(',', '.')) ??
            '—',
      ),
    ] else ...[
      (
        name: t('Téléphone', 'Phone'),
        // Detailed staff rows can wrap a phone number beside a longer role.
        role: kind == Destination.staff ? DeskField.text : DeskField.identifier,
        sort: kind == Destination.guardians ? 'phone' : null,
        text: (r) => r['phone'] ?? '—',
      ),
      (
        name: t('Courriel', 'Email'),
        role: DeskField.identifier,
        sort: null,
        text: (r) => r['email'] ?? '—',
      ),
    ],
    if (kind == Destination.staff)
      (
        name: t('Fonction', 'Role'),
        role: DeskField.detail,
        sort: 'role',
        text: (r) => labels.roleName(r['profileRole']) ?? '—',
      ),
    if (kind != Destination.guardians)
      (
        name: t('Statut', 'Status'),
        role: DeskField.status,
        sort: kind == Destination.staff ? null : 'status',
        text: (r) => labels.status(lifeCycle(r)),
      ),
    (
      name: t('Actions', 'Actions'),
      role: DeskField.actions,
      sort: null,
      text: (_) => t('Voir', 'View'),
    ),
  ];
}
