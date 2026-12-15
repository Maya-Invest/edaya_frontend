import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/tasks.dart';
import '../../session.dart';
import '../../design/edaya.dart';
import '../../app/workspace_controller.dart';
import '../../app/feature_view.dart';
import '../../shared/widgets/components.dart';
import '../../shared/localization/labels.dart';

const settingsSections = <Json>[
  {
    "id": "invitation-delivery",
    "tab": "platform",
    "title": ["Invitation delivery", "Envoi des invitations"],
    "description": [
      "Applies across the platform to account, school creation and ownership-transfer invitations.",
      "S’applique aux invitations de compte, de création d’école et de transfert de propriété sur toute la plateforme.",
    ],
    "fields": [
      {
        "kind": "toggle",
        "key": "accountInvitationsEnabled",
        "label": [
          "Allow invitation sending",
          "Autoriser l’envoi des invitations",
        ],
        "description": [
          "Disabling pauses all invitation sending. Existing valid invitation links remain usable.",
          "La désactivation suspend tous les envois d’invitations. Les liens déjà émis et encore valides restent utilisables.",
        ],
      },
    ],
  },
  {
    "id": "school-creation",
    "tab": "platform",
    "title": ["School creation", "Création d’école"],
    "description": [
      "Platform operators invite recipients by email to create a school through the school app.",
      "Les opérateurs invitent les destinataires par courriel à créer une école dans l’application école.",
    ],
    "fields": [
      {
        "kind": "toggle",
        "key": "creationInvitationsEnabled",
        "label": [
          "Allow school creation invitations",
          "Autoriser les invitations de création d’école",
        ],
        "description": [
          "Invitation sending must also be allowed above.",
          "L’envoi des invitations doit également être autorisé ci-dessus.",
        ],
      },
      {
        "kind": "number",
        "key": "creationInvitationTtlDays",
        "min": 1,
        "max": 30,
        "label": [
          "School creation invitation validity (days)",
          "Validité des invitations de création d’école (jours)",
        ],
        "description": [
          "Applies to newly issued or resent invitations. Existing links keep their expiry.",
          "S’applique aux nouvelles invitations et aux renvois. Les liens existants conservent leur échéance.",
        ],
      },
    ],
  },
  {
    "id": "portraits",
    "tab": "schools",
    "title": ["Portraits", "Portraits"],
    "description": [
      "A platform limit for uploads in every school. Schools cannot override it.",
      "Une limite de la plateforme pour les téléversements de toutes les écoles. Les écoles ne peuvent pas la modifier.",
    ],
    "fields": [
      {
        "kind": "number",
        "key": "profilePhotoMaxBytes",
        "min": 262144,
        "max": 8388608,
        "label": [
          "Portrait size limit (bytes)",
          "Taille maximale des portraits (octets)",
        ],
        "description": [
          "256 KiB–8 MiB. Existing portraits remain valid when the limit is lowered.",
          "256 Kio–8 Mio. Les portraits existants restent valides si la limite est réduite.",
        ],
      },
    ],
  },
  {
    "id": "account-invitations",
    "tab": "schools",
    "title": ["Account invitations", "Invitations de compte"],
    "description": [
      "Controls invitations for school members. The platform invitation-delivery restriction always applies.",
      "Règles des invitations des membres des écoles. La restriction d’envoi de la plateforme s’applique toujours.",
    ],
    "fields": [
      {
        "kind": "toggle",
        "key": "automaticInvitationsDefault",
        "label": [
          "Automatic invitations by default",
          "Invitations automatiques par défaut",
        ],
        "description": [
          "Affects all schools using the platform default, including existing schools. Each school can choose its preference in the school app.",
          "Concerne toutes les écoles qui héritent de cette valeur, y compris les écoles existantes. Chaque école peut choisir sa préférence dans l’application école.",
        ],
      },
      {
        "kind": "number",
        "key": "accountInvitationTtlDays",
        "min": 1,
        "max": 30,
        "label": [
          "Account invitation validity (days)",
          "Validité des invitations de compte (jours)",
        ],
        "description": [
          "Applies to newly issued account invitation links across all schools.",
          "S’applique aux nouveaux liens d’invitation de compte de toutes les écoles.",
        ],
      },
    ],
  },
  {
    "id": "teacher-codes",
    "tab": "schools",
    "title": ["Teacher sign-in codes", "Codes de connexion enseignant"],
    "description": [
      "Set platform availability separately from the default used by schools.",
      "Définissez séparément la disponibilité sur la plateforme et la valeur par défaut des écoles.",
    ],
    "fields": [
      {
        "kind": "toggle",
        "key": "teacherCodesEnabled",
        "label": [
          "Allow teacher sign-in codes",
          "Autoriser les codes de connexion enseignant",
        ],
        "description": [
          "Disabling blocks teacher-code access in every school, regardless of its preference.",
          "La désactivation bloque l’accès par code enseignant dans toutes les écoles, quelle que soit leur préférence.",
        ],
      },
      {
        "kind": "toggle",
        "key": "teacherCodesDefault",
        "label": [
          "Teacher codes enabled by default",
          "Codes enseignant activés par défaut",
        ],
        "description": [
          "Affects schools using the platform default. A school can enable codes only while the platform allows them.",
          "Concerne les écoles qui héritent de cette valeur. Une école ne peut activer les codes que si la plateforme les autorise.",
        ],
      },
    ],
  },
  {
    "id": "notifications",
    "tab": "schools",
    "title": ["Notification channels", "Canaux de notification"],
    "description": [
      "Allow schools to use these channels for messages and alerts. The inbox, sign-in codes and invitations are unaffected.",
      "Autorisez ces canaux pour les messages et alertes des écoles. La boîte de réception, les codes de connexion et les invitations restent inchangés.",
    ],
    "fields": [
      {
        "kind": "toggle",
        "key": "notifyEmail",
        "label": ["Email", "Courriel"],
        "description": [
          "Disabling pauses this channel even for queued school messages.",
          "La désactivation bloque aussi les messages scolaires en attente.",
        ],
      },
      {
        "kind": "toggle",
        "key": "notifySms",
        "label": ["SMS", "SMS"],
        "description": [
          "Disabling pauses this channel even for queued school messages.",
          "La désactivation bloque aussi les messages scolaires en attente.",
        ],
      },
      {
        "kind": "toggle",
        "key": "notifyWhatsapp",
        "label": ["WhatsApp", "WhatsApp"],
        "description": [
          "Disabling pauses this channel even for queued school messages.",
          "La désactivation bloque aussi les messages scolaires en attente.",
        ],
      },
      {
        "kind": "toggle",
        "key": "notifyPush",
        "label": ["Push", "Push"],
        "description": [
          "Disabling pauses this channel even for queued school messages.",
          "La désactivation bloque aussi les messages scolaires en attente.",
        ],
      },
    ],
  },
  {
    "id": "ownership-transfers",
    "tab": "schools",
    "title": ["Ownership transfers", "Transferts de propriété"],
    "description": [
      "School owners initiate transfers in the school app. This validity limit applies to every school.",
      "Les propriétaires lancent les transferts dans l’application école. Cette durée de validité s’applique à toutes les écoles.",
    ],
    "fields": [
      {
        "kind": "number",
        "key": "ownershipTransferTtlDays",
        "min": 1,
        "max": 30,
        "label": [
          "Ownership transfer validity (days)",
          "Validité des transferts de propriété (jours)",
        ],
        "description": [
          "Applies to new or resent transfer invitations. Existing links keep their expiry; invitation sending must be allowed.",
          "S’applique aux nouvelles invitations de transfert et aux renvois. Les liens existants conservent leur échéance ; l’envoi des invitations doit être autorisé.",
        ],
      },
    ],
  },
];

Json mergeSettings(Json snapshot, Json draft, Json section) {
  final settings = {...snapshot}
    ..remove('revision')
    ..remove('initializedAt');
  for (final field in section['fields']) {
    final key = field['key'];
    settings[key] = draft[key] ?? snapshot[key] ?? true;
  }
  return settings;
}

class SettingsController extends FeatureController {
  SettingsController(super.workspace, super.location, this.client);
  final api.PlatformSettings client;

  @override
  Future<Json> read(LevitTaskContext task) async {
    return client.getSettings({});
  }
}

class SettingsView extends FeatureView<SettingsController> {
  api.PlatformSettings get client => controller.client;
  @override
  Future<void> showSelected(Json data, String id) async {
    if (can('SETTINGS_MANAGE')) await editSettings(data, id);
  }

  String translated(dynamic pair) => t(pair[0], pair[1]);
  Iterable<Json> get sections =>
      settingsSections.where((section) => section['tab'] == tab);
  @override
  List<Widget> content(Json data) => [
    tabs({
      'platform': t(
        'Platform administration',
        'Administration de la plateforme',
      ),
      'schools': t(
        'School defaults and limits',
        'Valeurs par défaut et limites des écoles',
      ),
    }),
    if (tab == 'schools')
      Text(
        t(
          'Limits apply to every school. School preferences are managed in the school app.',
          'Les limites s’appliquent à toutes les écoles. Chaque école gère ses préférences dans son application.',
        ),
      ),
    for (final section in sections)
      Panel(
        children: [
          Row(
            spacing: Desk.inset,
            children: [
              Expanded(child: heading(translated(section['title']))),
              if (can('SETTINGS_MANAGE'))
                action(
                  t('Edit', 'Modifier'),
                  () => go({
                    'modal': 'edit-settings',
                    'modalTarget': section['id'],
                  }),
                ),
            ],
          ),
          Text(
            translated(section['description']),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const Divider(height: 1),
          for (final field in section['fields'])
            Row(
              children: [
                Expanded(child: Text(translated(field['label']))),
                const SizedBox(width: Desk.inset),
                Text(
                  field['kind'] == 'number'
                      ? '${data[field['key']] ?? '—'}'
                      : label(s, data[field['key']] ?? true),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
        ],
      ),
    Text(
      t(
        'Spark policy changes are blocked.',
        'Les modifications des règles Spark sont bloquées.',
      ),
      style: Theme.of(context).textTheme.bodySmall,
    ),
  ];
  Future<void> editSettings(Json data, String id) async {
    final section = sections.where((e) => e['id'] == id).firstOrNull;
    if (section == null) return;
    final result = await edit(
      'settings.$id',
      translated(section['title']),
      'SETTINGS_MANAGE',
      (d) => [
        for (final f in section['fields']) ...[
          if (f['kind'] == 'toggle')
            d.check(f['key'], translated(f['label']))
          else
            d.field(
              f['key'],
              translated(f['label']),
              min: f['min'],
              max: f['max'],
            ),
          Text(translated(f['description'])),
        ],
        d.field(
          'reason',
          t('Reason for the change', 'Motif de la modification'),
        ),
      ],
      (d) => {
        'revision': data['revision'],
        'settings': mergeSettings(data, d.values, section),
        'reason': d.getString('reason'),
      },
      client.updateSettings,
      guard: true,
      initial: {
        for (final f in section['fields']) f['key']: data[f['key']] ?? true,
      },
      submit: t('Save changes', 'Enregistrer les modifications'),
    );
    if (result != null) notify(t('Settings saved.', 'Paramètres enregistrés.'));
  }
}
