import '../../core/labels.dart';

enum SettingKind { toggle, days, size }

class Setting {
  const Setting(this.key, this.kind, this.label, this.help);
  final String key;
  final SettingKind kind;
  final Copy label, help;
}

class SettingsSection {
  const SettingsSection(this.id, this.group, this.title, this.description, this.settings);
  final String id;

  /// `platform` or `schools`.
  final String group;
  final Copy title, description;
  final List<Setting> settings;
}

/// Copy carried over from the Svelte admin, where it was reviewed.
const settingsSections = <SettingsSection>[
  SettingsSection(
    'invitation-delivery',
    'platform',
    ('Invitation delivery', 'Envoi des invitations'),
    (
      'Applies across the platform to account, school creation and ownership-transfer invitations.',
      'S’applique aux invitations de compte, de création d’école et de transfert de propriété sur toute la plateforme.',
    ),
    [
      Setting(
        'accountInvitationsEnabled',
        SettingKind.toggle,
        ('Allow invitation sending', 'Autoriser l’envoi des invitations'),
        (
          'Disabling pauses all invitation sending. Existing valid invitation links remain usable.',
          'La désactivation suspend tous les envois d’invitations. Les liens déjà émis et encore valides restent utilisables.',
        ),
      ),
    ],
  ),
  SettingsSection(
    'school-creation',
    'platform',
    ('School creation', 'Création d’école'),
    (
      'Platform operators invite recipients by email to create a school through the school app.',
      'Les opérateurs invitent les destinataires par courriel à créer une école dans l’application école.',
    ),
    [
      Setting(
        'creationInvitationsEnabled',
        SettingKind.toggle,
        ('Allow school creation invitations', 'Autoriser les invitations de création d’école'),
        (
          'Invitation sending must also be allowed above.',
          'L’envoi des invitations doit également être autorisé ci-dessus.',
        ),
      ),
      Setting(
        'creationInvitationTtlDays',
        SettingKind.days,
        (
          'School creation invitation validity (days)',
          'Validité des invitations de création d’école (jours)',
        ),
        (
          'Applies to newly issued or resent invitations. Existing links keep their expiry.',
          'S’applique aux nouvelles invitations et aux renvois. Les liens existants conservent leur échéance.',
        ),
      ),
    ],
  ),
  SettingsSection(
    'portraits',
    'schools',
    ('Portraits', 'Portraits'),
    (
      'A platform limit for uploads in every school. Schools cannot override it.',
      'Une limite de la plateforme pour les téléversements de toutes les écoles. Les écoles ne peuvent pas la modifier.',
    ),
    [
      Setting(
        'profilePhotoMaxBytes',
        SettingKind.size,
        ('Portrait size limit', 'Taille maximale des portraits'),
        (
          'From 256 KB to 8 MB. Existing portraits remain valid when the limit is lowered.',
          'De 256 Ko à 8 Mo. Les portraits existants restent valides si la limite est réduite.',
        ),
      ),
    ],
  ),
  SettingsSection(
    'account-invitations',
    'schools',
    ('Account invitations', 'Invitations de compte'),
    (
      'Controls invitations for school members. The platform invitation-delivery restriction always applies.',
      'Règles des invitations des membres des écoles. La restriction d’envoi de la plateforme s’applique toujours.',
    ),
    [
      Setting(
        'automaticInvitationsDefault',
        SettingKind.toggle,
        ('Automatic invitations by default', 'Invitations automatiques par défaut'),
        (
          'Affects all schools using the platform default, including existing schools. Each school can choose its preference in the school app.',
          'Concerne toutes les écoles qui héritent de cette valeur, y compris les écoles existantes. Chaque école peut choisir sa préférence dans l’application école.',
        ),
      ),
      Setting(
        'accountInvitationTtlDays',
        SettingKind.days,
        ('Account invitation validity (days)', 'Validité des invitations de compte (jours)'),
        (
          'Applies to newly issued account invitation links across all schools.',
          'S’applique aux nouveaux liens d’invitation de compte de toutes les écoles.',
        ),
      ),
    ],
  ),
  SettingsSection(
    'teacher-codes',
    'schools',
    ('Teacher sign-in codes', 'Codes de connexion enseignant'),
    (
      'Set platform availability separately from the default used by schools.',
      'Définissez séparément la disponibilité sur la plateforme et la valeur par défaut des écoles.',
    ),
    [
      Setting(
        'teacherCodesEnabled',
        SettingKind.toggle,
        ('Allow teacher sign-in codes', 'Autoriser les codes de connexion enseignant'),
        (
          'Disabling blocks teacher-code access in every school, regardless of its preference.',
          'La désactivation bloque l’accès par code enseignant dans toutes les écoles, quelle que soit leur préférence.',
        ),
      ),
      Setting(
        'teacherCodesDefault',
        SettingKind.toggle,
        ('Teacher codes enabled by default', 'Codes enseignant activés par défaut'),
        (
          'Affects schools using the platform default. A school can enable codes only while the platform allows them.',
          'Concerne les écoles qui héritent de cette valeur. Une école ne peut activer les codes que si la plateforme les autorise.',
        ),
      ),
    ],
  ),
  SettingsSection(
    'notifications',
    'schools',
    ('Notification channels', 'Canaux de notification'),
    (
      'Allow schools to use these channels for messages and alerts. The inbox, sign-in codes and invitations are unaffected.',
      'Autorisez ces canaux pour les messages et alertes des écoles. La boîte de réception, les codes de connexion et les invitations restent inchangés.',
    ),
    [
      Setting(
        'notifyEmail',
        SettingKind.toggle,
        ('Email', 'Courriel'),
        (
          'Disabling pauses this channel even for queued school messages.',
          'La désactivation bloque aussi les messages scolaires en attente.',
        ),
      ),
      Setting(
        'notifyWhatsapp',
        SettingKind.toggle,
        ('WhatsApp', 'WhatsApp'),
        (
          'Disabling pauses this channel even for queued school messages.',
          'La désactivation bloque aussi les messages scolaires en attente.',
        ),
      ),
      Setting(
        'notifyPush',
        SettingKind.toggle,
        ('Push', 'Push'),
        (
          'Disabling pauses this channel even for queued school messages.',
          'La désactivation bloque aussi les messages scolaires en attente.',
        ),
      ),
    ],
  ),
  SettingsSection(
    'ownership-transfers',
    'schools',
    ('Ownership transfers', 'Transferts de propriété'),
    (
      'School owners initiate transfers in the school app. This validity limit applies to every school.',
      'Les propriétaires lancent les transferts dans l’application école. Cette durée de validité s’applique à toutes les écoles.',
    ),
    [
      Setting(
        'ownershipTransferTtlDays',
        SettingKind.days,
        ('Ownership transfer validity (days)', 'Validité des transferts de propriété (jours)'),
        (
          'Applies to new or resent transfer invitations. Existing links keep their expiry; invitation sending must be allowed.',
          'S’applique aux nouvelles invitations de transfert et aux renvois. Les liens existants conservent leur échéance ; l’envoi des invitations doit être autorisé.',
        ),
      ),
    ],
  ),
];
