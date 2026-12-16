import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/common/widgets/scoped_dialog.dart';
import 'package:edaya_shared/design.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/models/workspace.dart';
import 'package:edaya_staff/common/widgets/preferences.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/staff_session.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'support_controller.dart';

class SupportPage extends LScopedView<SupportController> {
  const SupportPage({super.key});
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<SupportController>(
      () => SupportController(
        scope.find<StaffSession>(),
        scope.find<StaffRouter>(),
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, SupportController controller) {
    final c = controller;
    final t = context.t;
    final waiting = c.signedIn && c.state is LxWaiting;
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: Desk.maxReading),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: context.inset,
                      vertical: Desk.inset,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (c.router.related != null)
                          BackButton(onPressed: c.router.backToCaller),
                        Flexible(
                          child: EdayaBrandLogo(
                            width: 120,
                            white:
                                Theme.of(context).brightness == Brightness.dark,
                          ),
                        ),
                        const Preferences(),
                      ],
                    ),
                  ),
                ),
              ),
              const Divider(height: 1),
              DeskPage(
                title: t('Assistance', 'Support'),
                reading: true,
                refresh:
                    c.signedIn &&
                        !waiting &&
                        (c.data == null || c.caseId != null)
                    ? IconButton(
                        onPressed: c.refresh,
                        tooltip: t('Actualiser', 'Refresh'),
                        icon: const Icon(Icons.refresh),
                      )
                    : null,
                body: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Desk.group,
                  children: [
                    if (!c.signedIn) ...[
                      Text(
                        t(
                          'Connectez-vous pour suivre vos dossiers ou contacter l’assistance de votre école.',
                          'Sign in to see your cases or contact support for your school.',
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton(
                          onPressed: c.signIn,
                          child: Text(t('Se connecter', 'Sign in')),
                        ),
                      ),
                    ] else ...[
                      if (c.members.length > 1)
                        DropdownButtonFormField<Membership>(
                          key: ObjectKey(c.member),
                          initialValue: c.member,
                          isExpanded: true,
                          itemHeight: null,
                          decoration: InputDecoration(
                            labelText: t('École', 'School'),
                          ),
                          items: [
                            for (final m in c.members)
                              DropdownMenuItem(value: m, child: Text(m.label)),
                          ],
                          onChanged: c.chooseSchool,
                        )
                      else if (c.member case final m?)
                        Text(m.label, style: context.type.titleMedium),
                      if (waiting)
                        const LinearProgressIndicator()
                      else if (c.state is LxError)
                        DeskEmpty(
                          t(
                            'Impossible de charger les dossiers de cette école.',
                            'Could not load this school’s cases.',
                          ),
                          action: OutlinedButton(
                            onPressed: c.refresh,
                            child: Text(t('Réessayer', 'Retry')),
                          ),
                        )
                      else if (c.data == null)
                        Text(
                          t(
                            'Aucune école associée à ce compte du personnel.',
                            'No school is linked to this staff account.',
                          ),
                        )
                      else ...[
                        if (!c.data!.active)
                          DeskStatus(
                            t(
                              'Accès à l’école suspendu. Vous pouvez toujours contacter l’assistance.',
                              'School access is suspended. You can still contact support.',
                            ),
                            tone: DeskTone.warning,
                          ),
                        const _SupportList(),
                        if (c.caseId != null)
                          StaffDialog(
                            panel: true,
                            onDismiss: c.closeCase,
                            child: const _CaseDetail(),
                          ),
                      ],
                    ],
                    const Divider(height: 1),
                    DeskGroup([
                      if (c.hasWorkspace)
                        TextButton(
                          onPressed: c.home,
                          child: Text(t('Tableau de bord', 'Dashboard')),
                        ),
                      TextButton(
                        onPressed: c.security,
                        child: Text(
                          t('Sécurité du compte', 'Account security'),
                        ),
                      ),
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _edit(
  BuildContext context,
  SupportController c,
  SupportAction action, [
  Json? target,
]) => c.edit(
  action,
  target,
  () => showStaffDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _Editor(action, target),
  ),
);

Widget _status(BuildContext context, String code) {
  final t = context.t;
  final (label, tone) = switch (code) {
    'open' => (t('Ouvert', 'Open'), DeskTone.info),
    'in-progress' => (t('En cours', 'In progress'), DeskTone.info),
    'waiting-for-school' => (
      t('En attente de l’école', 'Waiting for school'),
      DeskTone.warning,
    ),
    'resolved' => (t('Résolu', 'Resolved'), DeskTone.success),
    'closed' => (t('Fermé', 'Closed'), DeskTone.neutral),
    'requested' => (t('Demandé', 'Requested'), DeskTone.warning),
    'approved' => (t('Approuvé', 'Approved'), DeskTone.success),
    'revoked' => (t('Révoqué', 'Revoked'), DeskTone.neutral),
    'expired' => (t('Expiré', 'Expired'), DeskTone.neutral),
    _ => (code, DeskTone.neutral),
  };
  return DeskStatus(label, tone: tone);
}

class _SupportList extends LView<SupportController> {
  const _SupportList();
  @override
  Widget buildView(BuildContext context, SupportController c) {
    final t = context.t;
    final data = c.data!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        DeskCollectionToolbar(
          summary: context.labels.resultCount(data.cases.length),
          primary: FilledButton.icon(
            onPressed: () => _edit(context, c, SupportAction.create),
            icon: const Icon(Icons.add, size: Desk.icon),
            label: Text(t('Nouveau dossier', 'New case')),
          ),
          menu: DeskCollectionMenu(
            label: t('Actions du tableau', 'Table actions'),
            commands: {t('Actualiser', 'Refresh'): c.refresh},
          ),
        ),
        if (data.cases.isEmpty)
          DeskEmpty(
            t('Aucun dossier d’assistance.', 'No support cases.'),
            icon: Icons.forum_outlined,
          ),
        for (final row in data.cases) ...[
          const Divider(height: 1),
          InkWell(
            onTap: () => c.showCase(row),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Desk.related),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: Desk.micro,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          row['subject'],
                          style: context.type.titleMedium,
                        ),
                      ),
                      const Icon(Icons.chevron_right),
                    ],
                  ),
                  DeskGroup([
                    _status(context, row['status']),
                    TextButton(
                      onPressed: () =>
                          _edit(context, c, SupportAction.reply, row),
                      child: Text(t('Répondre', 'Reply')),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ],
        const Divider(height: Desk.group),
        Text(
          t('Accès temporaire de l’assistance', 'Temporary support access'),
          style: context.type.titleMedium,
        ),
        Text(
          t(
            'Seul le propriétaire peut autoriser les lectures indiquées. L’assistance ne peut ni modifier l’école ni consulter les dossiers privés.',
            'Only the owner can approve the listed reads. Support cannot edit school data or read private records.',
          ),
          style: context.type.bodySmall,
        ),
        for (final grant in data.grants) ...[
          const Divider(height: 1),
          _status(
            context,
            c.expired(grant) && grant['status'] != 'revoked'
                ? 'expired'
                : grant['status'],
          ),
          _GrantDetails(grant),
          DeskGroup([
            if (c.allows(SupportAction.approve, grant))
              FilledButton(
                onPressed: () =>
                    _edit(context, c, SupportAction.approve, grant),
                child: Text(t('Vérifier et approuver', 'Review and approve')),
              ),
            if (c.allows(SupportAction.revoke, grant))
              OutlinedButton(
                onPressed: () => _edit(context, c, SupportAction.revoke, grant),
                child: Text(t('Révoquer', 'Revoke')),
              ),
          ]),
        ],
        if (c.hasPrevious || c.hasNext)
          DeskGroup([
            if (c.hasPrevious)
              OutlinedButton(
                onPressed: c.previous,
                child: Text(t('Précédent', 'Previous')),
              ),
            if (c.hasNext)
              OutlinedButton(
                onPressed: c.next,
                child: Text(t('Suivant', 'Next')),
              ),
          ]),
      ],
    );
  }
}

String _date(BuildContext context, String value) {
  final date = DateTime.parse(value).toLocal();
  final local = MaterialLocalizations.of(context);
  return '${local.formatMediumDate(date)} ${date.year} · ${local.formatTimeOfDay(TimeOfDay.fromDateTime(date))}';
}

class _GrantDetails extends LView<SupportController> {
  const _GrantDetails(this.grant);
  final Json grant;
  @override
  Widget buildView(BuildContext context, SupportController c) {
    final t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.related,
      children: [
        Text('${t('Opérateur', 'Operator')} · ${grant['operatorId']}'),
        Text('${t('Dossier', 'Case')} · ${grant['caseId']}'),
        Text(
          '${t('Expiration', 'Expires')} · ${_date(context, grant['expiresAt'])}',
        ),
        for (final action in grant['actions'])
          Text(switch (action) {
            'school.summary' => t('Résumé de l’école', 'School summary'),
            'school.structure' => t('Totaux de structure', 'Structure counts'),
            'school.onboarding' => t(
              'Progression de la configuration',
              'Onboarding progress',
            ),
            _ => action,
          }, style: context.type.bodySmall),
      ],
    );
  }
}

class _CaseDetail extends LView<SupportController> {
  const _CaseDetail();
  @override
  Widget buildView(BuildContext context, SupportController c) {
    final t = context.t;
    return StaffScrollPage(
      child: DeskPage(
        primary: Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: c.closeCase,
            child: Text(t('Retour aux dossiers', 'Back to cases')),
          ),
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.inset,
          children: [
            if (c.detail case final row?) ...[
              Text(row['subject'], style: context.type.titleLarge),
              _status(context, row['status']),
              SelectionArea(child: Text(row['description'])),
              for (final reply in c.visibleReplies(row)) ...[
                const Divider(),
                Text(
                  _date(context, reply['createdAt']),
                  style: context.type.bodySmall,
                ),
                SelectionArea(child: Text(reply['text'])),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  onPressed: () => _edit(context, c, SupportAction.reply, row),
                  child: Text(t('Répondre', 'Reply')),
                ),
              ),
            ] else
              Text(
                t(
                  'Ce dossier est introuvable sur cette page.',
                  'Case not found on this page.',
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Editor extends LScopedView<SupportEditorController> {
  const _Editor(this.action, this.target);
  final SupportAction action;
  final Json? target;
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<SupportEditorController>(
      () => SupportEditorController(
        scope.find<SupportController>(),
        action,
        target,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, SupportEditorController controller) {
    final c = controller;
    final t = context.t;
    final (title, submit) = switch (action) {
      SupportAction.create => (
        t('Nouveau dossier', 'New case'),
        t('Envoyer', 'Send'),
      ),
      SupportAction.reply => (
        t('Répondre au dossier', 'Reply to case'),
        t('Envoyer', 'Send'),
      ),
      SupportAction.approve => (
        t('Autoriser cet accès en lecture ?', 'Allow read access?'),
        t('Approuver', 'Approve'),
      ),
      SupportAction.revoke => (
        t('Révoquer cet accès maintenant ?', 'Revoke access now?'),
        t('Révoquer', 'Revoke'),
      ),
    };
    final error = switch (c.validTarget ? c.failure : SupportFailure.changed) {
      null => null,
      SupportFailure.invalid =>
        c.creating
            ? t(
                'Renseignez au moins trois caractères par champ.',
                'Enter at least three characters in each field.',
              )
            : t('Saisissez votre réponse.', 'Enter a reply.'),
      SupportFailure.denied => t(
        'Accès refusé. Vérifiez vos droits.',
        'Access denied. Check your permissions.',
      ),
      SupportFailure.changed => t(
        'Ces informations ont changé. Fermez et actualisez.',
        'Details changed. Close and refresh.',
      ),
      SupportFailure.unavailable => t(
        'Envoi non confirmé. Réessayez.',
        'Could not confirm submission. Try again.',
      ),
    };
    return PopScope(
      canPop: !c.busy,
      child: AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.all(Desk.group),
        constraints: const BoxConstraints(maxWidth: Desk.maxForm),
        title: Text(title),
        content: SizedBox(
          width: Desk.maxForm,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              if (c.creating)
                TextField(
                  autofocus: true,
                  readOnly: c.busy,
                  onChanged: c.changeSubject,
                  maxLength: 200,
                  decoration: InputDecoration(labelText: t('Objet', 'Subject')),
                )
              else if (c.writing)
                Text(target!['subject'])
              else
                _GrantDetails(target!),
              if (c.writing)
                TextField(
                  autofocus: !c.creating,
                  readOnly: c.busy,
                  onChanged: c.changeText,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 5000,
                  decoration: InputDecoration(
                    labelText: c.creating
                        ? 'Description'
                        : t('Réponse', 'Reply'),
                    alignLabelWithHint: true,
                  ),
                ),
              if (error != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: TextStyle(color: context.colors.error),
                  ),
                ),
              if (c.busy) const LinearProgressIndicator(),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: c.busy ? null : () => Navigator.pop(context, false),
            child: Text(t('Annuler', 'Cancel')),
          ),
          FilledButton(
            onPressed: c.busy || !c.validTarget
                ? null
                : () async {
                    if (await c.save() && context.mounted) {
                      Navigator.pop(context, true);
                    }
                  },
            child: Text(submit),
          ),
        ],
      ),
    );
  }
}

/// Support for the current school, without the standalone account shell.
class SchoolSupport extends LScopedView<SupportController> {
  const SchoolSupport(this.workspace, {super.key});
  final Workspace workspace;
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => SupportController(
        scope.find<StaffSession>(),
        scope.find<StaffRouter>(),
        workspace: workspace,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, SupportController controller) {
    final c = controller;
    final t = context.t;
    if (c.state is LxWaiting) return const LinearProgressIndicator();
    if (c.data == null) {
      return DeskEmpty(
        t('Dossiers indisponibles.', 'Cases unavailable.'),
        action: OutlinedButton(
          onPressed: c.refresh,
          child: Text(t('Réessayer', 'Retry')),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        if (!c.data!.active)
          Text(
            t(
              'École suspendue. L’assistance reste accessible.',
              'School suspended. Support is still available.',
            ),
          ),
        const _SupportList(),
        if (c.caseId != null)
          StaffDialog(
            panel: true,
            onDismiss: c.closeCase,
            child: const _CaseDetail(),
          ),
      ],
    );
  }
}
