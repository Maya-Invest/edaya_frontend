import '../../design/edaya.dart';
import 'package:edaya_api_client/edaya_api_client.dart' as api;
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:levit_flutter/tasks.dart';
import '../../session.dart';
import '../../app/workspace_controller.dart';
import '../../app/feature_view.dart';
import '../../shared/widgets/components.dart';
import '../../shared/localization/labels.dart';
import 'dart:math' as math;

class TenantsController extends FeatureController {
  TenantsController(super.workspace, super.location, this.client);
  final api.PlatformDirectory client;
  api.PlatformInvitations get invitations => workspace.session.client;
  @override
  Future<Json> read(LevitTaskContext task) async {
    if (tab == 'invitations') {
      return invitations.listCreationInvitations(paging);
    }
    final allowed = can('ORGANIZATION_READ');
    final query = {
      ...paging,
      if (q.containsKey('organization'))
        'organizationId': q['organization'] == '' ? null : q['organization'],
      if (['active', 'suspended'].contains(q['access']))
        'active': q['access'] == 'active',
    };
    final orgQuery = q['orgQuery'],
        orgOffset = math.max(0, int.tryParse(q['orgOffset'] ?? '') ?? 0);
    final result = can('SCHOOL_READ')
        ? await (allowed
              ? client.listSchoolsWithOrganizations(query)
              : client.listSchools(query))
        : <String, dynamic>{'items': <Json>[]};
    if (allowed && current && !task.isCancelled) {
      final organizations = (await client.listOrganizations({
        'limit': 26,
        'offset': orgOffset,
        'search': ?orgQuery,
      })).items;
      return {...result, "organizations": organizations};
    }
    return result;
  }
}

class TenantsView extends FeatureView<TenantsController> {
  api.PlatformDirectory get client => controller.client;
  @override
  Widget? get primaryAction => can('INVITATION_MANAGE')
      ? createButton(t('Invite by email', 'Inviter par courriel'), invite)
      : null;
  @override
  List<Widget> content(Json data) {
    final orgs = (data['organizations'] as List? ?? []).cast<Json>();
    final orgId = q['organization'];
    final scope = orgId == null
        ? t('All schools', 'Toutes les écoles')
        : orgId.isEmpty
        ? t('Unassigned', 'Sans organisation')
        : orgs.where((r) => r['id'] == orgId).firstOrNull?['name'] as String? ??
              orgId;
    final skip = math.max(0, int.tryParse(q['orgOffset'] ?? '') ?? 0);
    return [
      tabs({
        if (can('SCHOOL_READ') || can('ORGANIZATION_READ'))
          'schools': t('Schools', 'Écoles'),
        if (can('INVITATION_READ'))
          'invitations': t('Creation invitations', 'Invitations de création'),
      }),
      if (tab == 'invitations') ...[
        table(
          data,
          [
            (t('Recipient', 'Destinataire'), DeskField.identity),
            (t('Status', 'État'), DeskField.status),
            (t('Delivery', 'Livraison'), DeskField.status),
            (t('Expires', 'Expiration'), DeskField.timestamp),
            (t('Actions', 'Actions'), DeskField.actions),
          ],
          (r) => [
            Text(r['email']),
            badge(r['expired'] == true ? 'expired' : r['status']),
            badge(r['delivery']),
            Text(timestamp(r['expiresAt'], stacked: true)),
            recordActions(r, [
              if (r['status'] == 'pending' && can('INVITATION_MANAGE'))
                for (final a in ['resend', 'revoke'])
                  (
                    a == 'resend'
                        ? t('Resend', 'Renvoyer')
                        : t('Revoke', 'Révoquer'),
                    () => changeInvitation(r, a),
                  ),
            ]),
          ],
          tools: search(
            label: t('Search invitations', 'Chercher une invitation'),
          ),
          sortValues: (r) => [
            r['email'],
            r['expired'] == true ? 'expired' : r['status'],
            r['delivery'],
            r['expiresAt'],
          ],
        ),
      ] else ...[
        if (can('ORGANIZATION_READ'))
          DeskDisclosure(
            key: PageStorageKey(('organizations', q['orgQuery'], skip)),
            title: t('Organizations', 'Organisations'),
            summary: scope,
            expanded: !can('SCHOOL_READ') || q['orgQuery'] != null || skip > 0,
            children: [
              LayoutBuilder(
                builder: (context, box) => row([
                  SizedBox(
                    width:
                        Desk.stackFilters(
                          box.maxWidth,
                          MediaQuery.textScalerOf(context),
                        )
                        ? box.maxWidth
                        : Desk.search,
                    child: TextFormField(
                      key: const PageStorageKey('organization-search'),
                      initialValue: q['orgQuery'],
                      decoration: InputDecoration(
                        isDense: false,
                        prefixIcon: const Icon(Icons.search, size: Desk.icon),
                        labelText: t(
                          'Find organization',
                          'Rechercher une organisation',
                        ),
                      ),
                      onFieldSubmitted: (v) => go({
                        'orgQuery': v.isEmpty ? null : v,
                        'orgOffset': null,
                      }),
                    ),
                  ),
                  if (skip > 0)
                    action(
                      t('Previous', 'Précédent'),
                      () => go({'orgOffset': '${math.max(0, skip - 25)}'}),
                    ),
                  if (orgs.length > 25)
                    action(
                      t('Next', 'Suivant'),
                      () => go({'orgOffset': '${skip + 25}'}),
                    ),
                  if (can('ORGANIZATION_MANAGE'))
                    TextButton.icon(
                      icon: const Icon(Icons.add, size: Desk.icon),
                      label: Text(
                        t('Add organization', 'Ajouter une organisation'),
                      ),
                      onPressed: () => organization(),
                    ),
                ]),
              ),
              const SizedBox(height: Desk.related),
              row([
                for (final org in <Json>[
                  {'name': t('All schools', 'Toutes les écoles')},
                  {'id': '', 'name': t('Unassigned', 'Sans organisation')},
                  ...orgs.take(25),
                ])
                  InputChip(
                    label: Text(
                      '${org['name']}${org['archived'] == true ? ' · ${t("Archived", "Archivée")}' : ''}',
                    ),
                    selected: q['organization'] == org['id'],
                    onPressed: () =>
                        go({'organization': org['id'], 'offset': null}),
                    deleteIcon: const Icon(Icons.edit_outlined),
                    deleteButtonTooltipMessage: t('Edit', 'Modifier'),
                    onDeleted:
                        org['revision'] != null && can('ORGANIZATION_MANAGE')
                        ? () => organization(org)
                        : null,
                  ),
              ]),
            ],
          ),
        if (can('SCHOOL_READ')) ...[
          table(
            data,
            [
              (t('School', 'École'), DeskField.detail),
              (t('Access', 'Accès'), DeskField.status),
              (t('Onboarding', 'Configuration'), DeskField.status),
              (t('Actions', 'Actions'), DeskField.actions),
            ],
            (r) => [
              recordIdentity(
                r['name'],
                [
                  r['city'],
                  r['country'],
                  r['organization']?['name'],
                ].whereType<String>().join(' · '),
              ),
              badge(r['policy']['active'] == true ? 'active' : 'suspended'),
              badge(
                r['onboardingCompleted'] == true ? 'completed' : 'in-progress',
              ),
              recordActions(r, [
                if (can('SCHOOL_MANAGE'))
                  (t('Manage access', 'Gérer l’accès'), () => school(r, orgs)),
              ]),
            ],
            tools: search(
              label: t('Search schools', 'Rechercher une école'),
              caption: t('School name', 'Nom de l’école'),
              extra: [
                SizedBox(
                  width: Desk.facet,
                  child: choice(
                    t('School access', 'Accès à l’école'),
                    q['access'] ?? '',
                    {
                      '': t('All', 'Tous'),
                      'active': label(s, 'active'),
                      'suspended': label(s, 'suspended'),
                    },
                    (v) => go({'access': v == '' ? null : v, 'offset': null}),
                  ),
                ),
              ],
            ),
            sortValues: (r) => [
              r['name'],
              r['policy']['active'] == true ? 'active' : 'suspended',
              r['onboardingCompleted'] == true ? 'completed' : 'in-progress',
            ],
          ),
        ],
      ],
    ];
  }

  Future<void> organization([Json? r]) async {
    final id = r?['id'] ?? uuid();
    await edit(
      'organization',
      t('Organization', 'Organisation'),
      'ORGANIZATION_MANAGE',
      (d) => [
        d.field('name', t('Name', 'Nom')),
        d.field('email', t('Email', 'Courriel'), optional: true),
        d.field('phone', t('Phone', 'Téléphone'), optional: true),
        d.field('address', t('Address', 'Adresse'), optional: true),
        d.check(
          'archived',
          t('Archive this organization', 'Archiver cette organisation'),
        ),
      ],
      (d) => {
        'id': id,
        'revision': r?['revision'] ?? 0,
        'organization': {
          'name': d.getString('name'),
          'archived': d.values['archived'] ?? false,
          for (final key in ['email', 'phone', 'address'])
            key: d.getString(key).isEmpty ? null : d.getString(key),
        },
      },
      client.saveOrganization,
      initial: r ?? {},
      submit: t('Save', 'Enregistrer'),
    );
  }

  Future<void> school(Json r, List<Json> orgs) async {
    final policy = r['policy'];
    await edit(
      'school.update',
      r['name'],
      'SCHOOL_MANAGE',
      (d) => [
        d.check('active', t('School access active', 'Accès à l’école actif')),
        if (can('ORGANIZATION_READ'))
          d.select('organizationId', t('Organization', 'Organisation'), {
            '': t('No organization', 'Aucune organisation'),
            if (policy['organizationId'] != null)
              policy['organizationId']:
                  r['organization']?['name'] ?? policy['organizationId'],
            for (final o in orgs.take(25))
              if (o['archived'] != true) o['id']: o['name'],
          }),
        d.field('reason', t('Reason', 'Motif')),
      ],
      (d) => {
        'schoolId': r['id'],
        'revision': r['revision'],
        'active': d.values['active'],
        'organizationId': d.getString('organizationId').isEmpty
            ? null
            : d.getString('organizationId'),
        'reason': d.getString('reason'),
      },
      client.updateSchool,
      initial: {
        'active': policy['active'],
        'organizationId': policy['organizationId'],
      },
    );
  }

  Future<void> invite() async {
    final result = await edit(
      'invitation.issue',
      t('Invite by email', 'Inviter par courriel'),
      'INVITATION_MANAGE',
      (d) => [
        d.field('email', t('Recipient email', 'Courriel du destinataire')),
        d.select('locale', t('Language', 'Langue'), {
          'fr': 'Français',
          'en': 'English',
        }),
      ],
      (d) => d.values,
      controller.invitations.issueCreationInvitation,
      initial: {'locale': s.locale},
      submit: t('Send email', 'Envoyer le courriel'),
    );
    if (result != null && can('INVITATION_READ')) {
      go({'tab': 'invitations'}, clear: true);
    }
  }

  Future<void> changeInvitation(Json r, String a) async {
    await edit(
      'invitation.$a',
      a == 'resend'
          ? t('Resend invitation', 'Renvoyer l’invitation')
          : t('Revoke invitation', 'Révoquer l’invitation'),
      'INVITATION_MANAGE',
      (d) => [Text(r['email'])],
      (d) => {'id': r['id'], 'revision': r['revision'], 'action': a},
      controller.invitations.actCreationInvitation,
    );
  }
}
