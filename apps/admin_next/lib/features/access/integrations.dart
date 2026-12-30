import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/errors.dart';
import '../../core/labels.dart';
import '../../core/listing.dart';
import '../../core/models.dart';
import '../../core/scope.dart';
import '../../core/session.dart';
import '../../ui/controls.dart';
import '../../ui/form.dart';
import '../../ui/lang.dart';
import '../../ui/records.dart';
import '../../ui/theme.dart';
import '../../ui/workbench.dart';
import '../shared/date_field.dart';
import '../shared/listing_bench.dart';
import '../shared/people.dart';
import 'scopes.dart';

class IntegrationsController extends ListingController<Integration> {
  IntegrationsController(super.session, super.nav) : super(path: '/integrations');

  /// Shown once, held in memory only, and dropped when access is lost.
  late final _secret = own(LxVar<String?>(null, isSensitive: true));
  String? get secret => session.can('S2S_CLIENT_MANAGE') ? _secret() : null;
  void clearSecret() => _secret.value = null;

  late final _manage = lxComputed(() => session.can('S2S_CLIENT_MANAGE'));

  @override
  void onInit() {
    super.onInit();
    own(
      LxWorker(_manage, (allowed) {
        if (!allowed) clearSecret();
      }),
    );
  }

  /// Actions an external client may hold, with the access each one needs.
  late final catalog = lxAsyncComputed<Map<String, String>>(() async {
    final result = await session.api.permissionCatalog();
    return {
      for (final Json item in result.items)
        if (item['s2sAccess'] != 'none') item['permission'] as String: item['s2sAccess'] as String,
    };
  });

  @override
  String idOf(Integration item) => item.id;

  @override
  String? get action => secret != null ? 'secret' : super.action;

  @override
  Future<ListPage<Integration>> load(Map<String, String> query, int offset) async {
    final result = await session.api.listIntegrations({
      'offset': offset,
      'limit': pageSize + 1,
      'schoolId': ?query['schoolId'],
    });
    return probe([for (final row in result.items) Integration(row)], offset);
  }

  Json _policy(FormValues v) => {
    'accessClass': v['class'],
    'actionScopes': (v['scopes']! as Set).cast<String>().toList(),
    'expiresAt': (v['expires'] as DateTime?)?.toUtc().toIso8601String(),
  };

  Future<void> save(Integration? row, FormValues v) async {
    if (row != null) {
      await session.change('integration.update', {
        ..._policy(v),
        'id': row.id,
        'revision': row.revision,
        'reason': v['reason'],
      }, session.api.updateIntegration);
      return;
    }
    final Json result = await session.change('integration.create', {
      ..._policy(v),
      'schoolId': v['school'],
      'clientId': v['client'],
    }, session.api.createIntegration);
    if (!isClosed) _secret.value = result['apiKey'] as String;
  }

  Future<void> rotate(Integration row, String reason) async {
    final Json result = await session.change('integration.rotate', {
      'id': row.id,
      'revision': row.revision,
      'reason': reason,
    }, session.api.rotateIntegration);
    if (!isClosed) _secret.value = result['apiKey'] as String;
  }

  Future<void> revoke(Integration row, String reason) => session.change('integration.revoke', {
    'id': row.id,
    'revision': row.revision,
    'reason': reason,
  }, session.api.revokeIntegration);
}

class IntegrationsPage extends StatelessWidget {
  const IntegrationsPage({super.key});

  @override
  Widget build(BuildContext context) => LScopedView<IntegrationsController>.put(
    () => IntegrationsController(context.session, context.nav),
    autoWatch: false,
    builder: (context, c) => ListingBench<Integration>(
      controller: c,
      title: context.t('Integrations', 'Intégrations'),
      description: context.t(
        'API keys that let other systems work with one school.',
        'Clés API qui permettent à d’autres systèmes de travailler avec une école.',
      ),
      actions: (context, _) => [
        if (context.session.can('S2S_CLIENT_MANAGE'))
          FilledButton.icon(
            onPressed: c.create,
            icon: const Icon(Icons.add, size: 18),
            label: Text(context.t('Create integration', 'Créer une intégration')),
          ),
      ],
      filters: (context) => [
        // The server accepts a search text here but ignores it.
        SchoolFilter(
          value: c.filterOrNull('schoolId'),
          onChanged: (value) => c.setFilter({'schoolId': value}),
        ),
      ],
      emptyTitle: context.t('No integrations yet', 'Aucune intégration'),
      emptyIcon: Icons.key_outlined,
      leading: (_, row) => SchoolCrest(row.schoolId),
      labelOf: (row) => '${row.clientId}, ${context.word(row.state)}',
      columns: [
        Col(
          label: context.t('Client', 'Client'),
          flex: 4,
          cell: (context, row) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                row.clientId,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.titleSmall,
              ),
              SchoolName(row.schoolId, style: context.type.bodySmall),
            ],
          ),
        ),
        Col(
          label: context.t('Access', 'Accès'),
          width: 140,
          from: 640,
          cell: (context, row) => Cell(accessLabel(context, row.accessClass)),
        ),
        Col(
          label: context.t('Requests', 'Requêtes'),
          width: 104,
          from: 720,
          end: true,
          cell: (context, row) => Cell(context.lang.number(row.requests)),
        ),
        Col(
          label: context.t('Failures', 'Échecs'),
          width: 90,
          from: 820,
          end: true,
          cell: (context, row) => Cell(context.lang.number(row.failures)),
        ),
        Col(
          label: context.t('Last used', 'Utilisée'),
          width: 116,
          from: 560,
          cell: (context, row) => Cell(
            row.lastUsedAt == null
                ? context.t('Never', 'Jamais')
                : context.lang.ago(row.lastUsedAt!),
          ),
        ),
        Col(
          label: context.t('Status', 'État'),
          width: 112,
          cell: (context, row) => context.status(row.state),
        ),
      ],
      panel: (context, row, action) {
        if (action == 'secret') return _SecretPanel(c);
        if (action == 'create') return _IntegrationEditor(c, null);
        if (row == null) return null;
        return switch (action) {
          'edit' => _IntegrationEditor(c, row),
          'rotate' || 'revoke' => _CredentialForm(c, row, rotate: action == 'rotate'),
          _ => _IntegrationProfile(c, row),
        };
      },
    ),
  );
}

String accessLabel(BuildContext context, String access) => access == 'write'
    ? context.t('Read and write', 'Lecture et écriture')
    : context.t('Read only', 'Lecture seule');

class _IntegrationProfile extends StatelessWidget {
  const _IntegrationProfile(this.c, this.row);
  final IntegrationsController c;
  final Integration row;

  @override
  Widget build(BuildContext context) {
    final editable =
        context.session.can('S2S_CLIENT_MANAGE') && row.revokedAt == null && !row.spark;
    final scopes = row.scopes.toList()..sort();
    return Inspector(
      key: ValueKey(row.id),
      title: row.clientId,
      subtitle: SchoolLink(row.schoolId),
      status: [context.status(row.state)],
      onClose: c.close,
      actions: [
        if (editable) ...[
          OutlinedButton(
            onPressed: () => c.act('edit'),
            child: Text(context.t('Edit access', 'Modifier l’accès')),
          ),
          if (row.active)
            OutlinedButton(
              onPressed: () => c.act('rotate'),
              child: Text(context.t('Rotate key', 'Renouveler la clé')),
            ),
          TextButton(
            onPressed: () => c.act('revoke'),
            child: Text(context.t('Revoke', 'Révoquer')),
          ),
        ],
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (row.spark)
            Notice(
              context.t(
                'Spark hands over its own key. Key and access changes stay blocked until the Spark vault handoff and enforcement are qualified.',
                'Spark transmet sa propre clé. Les changements de clé et d’accès restent bloqués jusqu’à la validation du coffre et de l’application des règles par Spark.',
              ),
              tone: Tone.warn,
            ),
          Facts([
            (context.t('Key starts with', 'Début de la clé'), CopyableId(row.keyPrefix)),
            (context.t('Access', 'Accès'), accessLabel(context, row.accessClass)),
            (
              context.t('Expires', 'Expiration'),
              row.expiresAt == null
                  ? context.t('Never', 'Jamais')
                  : context.lang.dateTime(row.expiresAt),
            ),
            (context.t('Requests', 'Requêtes'), context.lang.number(row.requests)),
            (context.t('Failures', 'Échecs'), context.lang.number(row.failures)),
            (context.t('Last used', 'Dernière utilisation'), context.lang.dateTime(row.lastUsedAt)),
            (context.t('Last failure', 'Dernier échec'), context.lang.dateTime(row.lastFailureAt)),
            (context.t('Created', 'Création'), context.lang.dateTime(row.createdAt)),
            if (row.revokedAt != null)
              (context.t('Revoked', 'Révocation'), context.lang.dateTime(row.revokedAt)),
          ]),
          SectionTitle(
            context.t('Allowed actions', 'Actions autorisées'),
            trailing: Text('${scopes.length}', style: context.type.labelSmall),
          ),
          for (final scope in scopes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Tooltip(
                message: scope,
                child: Text(scopeLabel(context, scope), style: context.type.bodyMedium),
              ),
            ),
        ],
      ),
    );
  }
}

class _IntegrationEditor extends StatelessWidget {
  const _IntegrationEditor(this.c, this.row);
  final IntegrationsController c;
  final Integration? row;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final status = c.catalog();
    final catalog = status.lastValue;
    final title = row == null
        ? context.t('Create integration', 'Créer une intégration')
        : context.t('Edit access', 'Modifier l’accès');
    Future<void> leave() async {
      if (await context.drafts.confirmLeave(context)) c.endAction();
    }

    if (catalog == null) {
      return Inspector(
        title: title,
        onClose: c.endAction,
        child: status is LxError
            ? FailedState(
                message: describeError((status as LxError).error, context.t),
                retry: c.catalog.refresh,
              )
            : const LoadingState(),
      );
    }
    return Inspector(
      title: title,
      subtitle: row == null ? null : Text(row!.clientId, style: context.type.bodySmall),
      onClose: leave,
      scroll: false,
      child: PanelForm(
        submit: row == null
            ? context.t('Create and show key', 'Créer et afficher la clé')
            : context.t('Save access', 'Enregistrer l’accès'),
        items: [
          if (row == null) ...[
            CustomItem(
              'school',
              context.t('School', 'École'),
              initial: c.presetSchool.isEmpty ? c.filter('schoolId') : c.presetSchool,
              builder: (_, value, onChanged, _) =>
                  SchoolField(value: value! as String, onChanged: onChanged),
              check: (value) => (value! as String).isEmpty
                  ? context.t('Choose the school it works with.', 'Choisissez l’école concernée.')
                  : null,
            ),
            TextItem(
              'client',
              context.t('Client name', 'Nom du client'),
              max: 64,
              hint: 'payroll-sync',
              help: context.t(
                'Identifies the system in logs. Lowercase letters, digits, dots and hyphens.',
                'Identifie le système dans les journaux. Minuscules, chiffres, points et tirets.',
              ),
              check: (value) => RegExp(r'^[a-z0-9][a-z0-9_.-]{0,63}$').hasMatch(value)
                  ? null
                  : context.t(
                      'Start with a lowercase letter or digit, and use no spaces.',
                      'Commencez par une minuscule ou un chiffre, sans espace.',
                    ),
            ),
          ],
          ChoiceItem(
            'class',
            context.t('Access', 'Accès'),
            initial: row?.accessClass ?? 'read',
            options: {
              'read': context.t('Read only', 'Lecture seule'),
              'write': context.t('Read and write', 'Lecture et écriture'),
            },
          ),
          CustomItem(
            'expires',
            context.t('Expires (local time)', 'Expiration (heure locale)'),
            initial: row?.expiresAt == null ? null : DateTime.parse(row!.expiresAt!).toLocal(),
            builder: (context, value, onChanged, _) => MomentField(
              value: value as DateTime?,
              onChanged: onChanged,
              empty: context.t('Never', 'Jamais'),
            ),
          ),
          if (row != null) TextItem.reason(context.t('Reason', 'Motif')),
          CustomItem(
            'scopes',
            context.t('Allowed actions', 'Actions autorisées'),
            initial: row?.scopes ?? const <String>{},
            builder: (context, value, onChanged, values) {
              final write = values['class'] == 'write';
              final open = [
                for (final e in catalog.entries)
                  if (write || e.value == 'read') e.key,
              ]..sort();
              return Checklist(
                options: {for (final code in open) code: scopeLabel(context, code)},
                groupOf: (code) => scopeGroup(context, code),
                value: (value! as Set<String>).intersection(open.toSet()),
                onChanged: onChanged,
              );
            },
            check: (value) => (value! as Set).isEmpty
                ? context.t('Allow at least one action.', 'Autorisez au moins une action.')
                : null,
          ),
        ],
        onSubmit: (v) {
          // Read-only access drops the write actions chosen before the switch.
          final scopes = (v['scopes']! as Set<String>)
              .where((s) => v['class'] == 'write' || catalog[s] == 'read')
              .toSet();
          if (scopes.isEmpty) {
            return Future.value(
              context.t('Allow at least one read action.', 'Autorisez au moins une lecture.'),
            );
          }
          return c.attempt(context.t, () => c.save(row, {...v, 'scopes': scopes}));
        },
        onCancel: c.endAction,
        onDone: () {
          c.endAction();
          if (row != null) {
            showToast(ScaffoldMessenger.of(context), context.t('Access saved', 'Accès enregistré'));
          }
        },
      ),
    );
  });
}

class _CredentialForm extends StatelessWidget {
  const _CredentialForm(this.c, this.row, {required this.rotate});
  final IntegrationsController c;
  final Integration row;
  final bool rotate;

  @override
  Widget build(BuildContext context) => Inspector(
    title: rotate
        ? context.t('Rotate key', 'Renouveler la clé')
        : context.t('Revoke integration', 'Révoquer l’intégration'),
    subtitle: Text(row.clientId, style: context.type.bodySmall),
    onClose: () async {
      if (await context.drafts.confirmLeave(context)) c.endAction();
    },
    scroll: false,
    child: PanelForm(
      danger: !rotate,
      submit: rotate
          ? context.t('Rotate and show key', 'Renouveler et afficher la clé')
          : context.t('Revoke integration', 'Révoquer l’intégration'),
      items: [
        NoteItem(
          rotate
              ? context.t(
                  'The current key stops working immediately. Have the other system ready for the new one.',
                  'La clé actuelle cesse immédiatement de fonctionner. Préparez l’autre système à recevoir la nouvelle.',
                )
              : context.t(
                  'This is permanent. The other system loses access immediately.',
                  'Cette action est définitive. L’autre système perd immédiatement son accès.',
                ),
          tone: Tone.warn,
        ),
        TextItem.reason(context.t('Reason', 'Motif')),
      ],
      onSubmit: (v) => c.attempt(
        context.t,
        () =>
            rotate ? c.rotate(row, v['reason']! as String) : c.revoke(row, v['reason']! as String),
      ),
      onCancel: c.endAction,
      onDone: () {
        c.endAction();
        if (!rotate) {
          showToast(
            ScaffoldMessenger.of(context),
            context.t('Integration revoked', 'Intégration révoquée'),
          );
        }
      },
    ),
  );
}

class _SecretPanel extends StatefulWidget {
  const _SecretPanel(this.c);
  final IntegrationsController c;

  @override
  State<_SecretPanel> createState() => _SecretPanelState();
}

class _SecretPanelState extends State<_SecretPanel> with LevitStateMixin {
  late final _copied = own(false.lx);

  // Leaving loses the key for good, so navigation asks first.
  late final Drafts _drafts = context.drafts;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _drafts.mark(this, true);
  }

  @override
  void dispose() {
    _drafts.mark(this, false);
    super.dispose();
  }

  void _done() {
    _drafts.mark(this, false);
    widget.c.clearSecret();
  }

  @override
  Widget build(BuildContext context) => Inspector(
    title: context.t('Save this API key', 'Conservez cette clé API'),
    onClose: () async {
      if (await _drafts.confirmLeave(context)) _done();
    },
    actions: [
      FilledButton(
        onPressed: _done,
        child: Text(context.t('I saved the key', 'J’ai conservé la clé')),
      ),
    ],
    child: LWatch(() {
      final secret = widget.c.secret ?? '';
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Notice(
            context.t(
              'EDAYA shows this key only now. Store it somewhere safe before you close this panel.',
              'EDAYA n’affiche cette clé que maintenant. Conservez-la en lieu sûr avant de fermer ce volet.',
            ),
            tone: Tone.warn,
          ),
          const SizedBox(height: Gap.lg),
          Container(
            padding: const EdgeInsets.all(Gap.lg),
            decoration: BoxDecoration(
              color: context.ed.wash,
              borderRadius: BorderRadius.circular(Corner.control),
              border: Border.all(color: context.ed.line),
            ),
            child: SelectableText(
              secret,
              style: context.type.bodyLarge!.copyWith(fontFeatures: tabular),
            ),
          ),
          const SizedBox(height: Gap.md),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: secret));
                if (mounted) _copied.value = true;
              },
              icon: Icon(_copied() ? Icons.check : Icons.copy, size: 18),
              label: Text(
                _copied() ? context.t('Copied', 'Copiée') : context.t('Copy key', 'Copier la clé'),
              ),
            ),
          ),
        ],
      );
    }),
  );
}
