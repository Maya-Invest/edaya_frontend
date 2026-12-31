import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/clock.dart';
import '../../core/scope.dart';
import '../../core/session.dart';
import '../shared/list_bench.dart';
import 'entry_frame.dart';

const _root = '/core/school-administration/support/';
const _limit = 25;

typedef _Desk = ({
  List<Membership> members,
  Membership? member,
  SchoolClient? client,
  bool owner,
  bool active,
  List<Json> cases,
  List<Json> grants,
});

/// Help from EDAYA. It works even when the school itself cannot be opened.
class SupportPage extends StatelessWidget {
  const SupportPage({super.key});

  Future<_Desk> _load(BuildContext context, String? school, int offset) async {
    final session = context.session;
    final members = (await session.client().authorizationProfiles())
        .where((p) => p['kind'] == 'staff')
        .map(Membership.new)
        .toList();
    final member =
        members.where((m) => m.school == school).firstOrNull ??
        members.where((m) => m.school == session.work?.schoolId).firstOrNull ??
        members.firstOrNull;
    if (member == null) {
      return (
        members: members,
        member: null,
        client: null,
        owner: false,
        active: false,
        cases: const <Json>[],
        grants: const <Json>[],
      );
    }
    final client = session.client(member);
    Future<Json> read(String path, Json body) =>
        client.requestRoute<Json>('POST', '$_root$path', body: body);
    final page = {'limit': _limit, 'offset': offset};
    final (state, cases, grants) = await (
      read('context', {}),
      read('list', page),
      read('grants', page),
    ).wait;
    if (state['schoolId'] != member.school) throw ApiError(403, null);
    return (
      members: members,
      member: member,
      client: client,
      owner: state.on('isOwner'),
      active: state.on('active'),
      cases: cases.list('items'),
      grants: grants.list('items'),
    );
  }

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final session = context.session;
    final query = context.nav.location.queryParameters;
    final offset = int.tryParse(query['offset'] ?? '') ?? 0;
    final signedIn = session.account != null;
    return EntryFrame(
      width: 620,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(t('Help', 'Assistance'), style: context.type.headlineMedium),
                ),
              ),
              TextButton(
                onPressed: () => context.nav.open(signedIn ? '/dashboard' : '/login'),
                child: Text(
                  signedIn
                      ? t('Back to my school', 'Retour à mon école')
                      : t('Sign in', 'Se connecter'),
                ),
              ),
            ],
          ),
          const SizedBox(height: Gap.lg),
          if (!signedIn && session.admission.value != Admission.loading)
            Notice(
              t(
                'Sign in to write to us and read our answers. If you cannot, ask the person who manages access at your school.',
                'Connectez-vous pour nous écrire et lire nos réponses. En cas d’impossibilité, contactez la personne qui gère les accès de votre école.',
              ),
            )
          else if (!signedIn)
            const SizedBox(height: 120, child: LoadingState())
          else
            Reads<_Desk>(
              key: ValueKey((query['schoolId'], offset)),
              topics: const ['support'],
              load: () => _load(context, query['schoolId'], offset),
              builder: (context, desk) => desk.member == null
                  ? Notice(
                      t(
                        'Your account is not linked to a school yet.',
                        'Votre compte n’est encore rattaché à aucune école.',
                      ),
                      tone: Tone.warn,
                    )
                  : _SupportDesk(desk, offset),
            ),
        ],
      ),
    );
  });
}

class _SupportDesk extends StatelessWidget {
  const _SupportDesk(this.desk, this.offset);
  final _Desk desk;
  final int offset;

  @override
  Widget build(BuildContext context) => LWatch(() {
    final t = context.t;
    final nav = context.nav;
    final query = nav.location.queryParameters;
    final open = desk.cases.where((row) => row.id == query['case']).firstOrNull;
    if (query['do'] == 'new') return _Write(desk, null);
    if (open != null) return _Case(desk, open);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (desk.members.length > 1) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: ChoiceFilter<String>(
              label: t('School', 'École'),
              value: desk.member!.school,
              options: {for (final m in desk.members) m.school: m.label},
              onChanged: (value) => nav.open('/support', {'schoolId': value}),
            ),
          ),
          const SizedBox(height: Gap.lg),
        ],
        FilledButton.icon(
          onPressed: () => nav.set({'do': 'new'}),
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: Text(t('Write to EDAYA', 'Écrire à EDAYA')),
        ),
        SectionTitle(t('My requests', 'Mes demandes')),
        if (desk.cases.isEmpty)
          Text(
            t('You have not written to us yet.', 'Vous ne nous avez pas encore écrit.'),
            style: context.type.bodySmall,
          ),
        for (final row in desk.cases)
          PanelLink(
            icon: Icons.forum_outlined,
            label: row.s('subject'),
            detail:
                '${caseStatus(context, row.s('status'))} · ${context.lang.ago(row.s('updatedAt'))}',
            onTap: () => nav.set({'case': row.id}),
          ),
        if (desk.grants.isNotEmpty) ...[
          SectionTitle(t('Access given to EDAYA', 'Accès donné à EDAYA')),
          Text(
            t(
              'An EDAYA operator can only look at your school after the owner agrees, and only for a limited time.',
              'Un opérateur EDAYA ne consulte votre école qu’avec l’accord du propriétaire et pour une durée limitée.',
            ),
            style: context.type.bodySmall,
          ),
          const SizedBox(height: Gap.sm),
          for (final grant in desk.grants) _Grant(desk, grant),
        ],
        if (offset > 0 || desk.cases.length >= _limit || desk.grants.length >= _limit)
          Pager(
            offset: offset,
            count: desk.cases.length,
            onPrevious: offset == 0 ? null : () => nav.set({'offset': '${offset - _limit}'}),
            onNext: desk.cases.length < _limit && desk.grants.length < _limit
                ? null
                : () => nav.set({'offset': '${offset + _limit}'}),
          ),
      ],
    );
  });
}

String caseStatus(BuildContext context, String status) => switch (status) {
  'open' => context.t('Received', 'Reçue'),
  'in-progress' => context.t('Being handled', 'En cours'),
  'waiting-for-school' => context.t('Waiting for your answer', 'En attente de votre réponse'),
  'resolved' => context.t('Solved', 'Résolue'),
  'closed' => context.t('Closed', 'Fermée'),
  _ => status,
};

class _Case extends StatelessWidget {
  const _Case(this.desk, this.row);
  final _Desk desk;
  final Json row;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final replies = row.list('replies').where((r) => r['internal'] == false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => context.nav.set({'case': null}),
            icon: const Icon(Icons.arrow_back, size: 18),
            label: Text(t('My requests', 'Mes demandes')),
          ),
        ),
        Text(row.s('subject'), style: context.type.titleLarge),
        Text(
          '${caseStatus(context, row.s('status'))} · ${context.lang.dateTime(row.s('createdAt'))}',
          style: context.type.bodySmall,
        ),
        const SizedBox(height: Gap.md),
        Surface(child: SelectableText(row.s('description'))),
        for (final reply in replies) ...[
          const SizedBox(height: Gap.md),
          Surface(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${reply['authorId'] == row['createdBy'] ? t('School', 'École') : 'EDAYA'} · ${context.lang.dateTime(reply.s('createdAt'))}',
                  style: context.type.labelSmall,
                ),
                const SizedBox(height: 4),
                SelectableText(reply.s('text')),
              ],
            ),
          ),
        ],
        const SizedBox(height: Gap.lg),
        _Write(desk, row),
      ],
    );
  }
}

class _Write extends StatelessWidget {
  const _Write(this.desk, this.row);
  final _Desk desk;
  final Json? row;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final reply = row;
    final session = context.session;
    final messenger = ScaffoldMessenger.of(context);
    void close() => context.nav.set({'do': null});
    return SizedBox(
      height: reply == null ? 420 : 300,
      child: PanelForm(
        key: ValueKey((reply?.id, reply?['revision'])),
        draft: 'support-${desk.member!.school}-${reply?.id ?? 'new'}',
        submit: t('Send', 'Envoyer'),
        items: [
          if (reply == null)
            TextItem('subject', t('Subject', 'Objet'), required: true, min: 3, max: 200),
          TextItem(
            'text',
            reply == null
                ? t('What is happening?', 'Que se passe-t-il ?')
                : t('Your answer', 'Votre réponse'),
            required: true,
            min: reply == null ? 3 : 1,
            max: 5000,
            lines: 5,
          ),
        ],
        onCancel: close,
        onDone: () {
          showToast(messenger, t('Sent. We answer here.', 'Envoyé. Nous répondons ici.'));
          session.touch(const ['support']);
          if (reply == null) close();
        },
        onSubmit: (values) => context.attempt(
          () => desk.client!.requestRoute<Json>(
            'POST',
            '$_root${reply == null ? 'create' : 'reply'}',
            body: {
              'requestId': values[PanelForm.identity],
              if (reply == null) ...{
                'subject': values['subject'],
                'description': values['text'],
              } else ...{
                'id': reply.id,
                'revision': reply['revision'],
                'text': values['text'],
              },
            },
          ),
        ),
      ),
    );
  }
}

class _Grant extends StatelessWidget {
  const _Grant(this.desk, this.grant);
  final _Desk desk;
  final Json grant;

  @override
  Widget build(BuildContext context) {
    final t = context.t;
    final ends = DateTime.tryParse(grant.s('expiresAt'));
    final over = ends == null || !ends.isAfter(now());
    final status = grant.s('status');
    const known = {'school.summary', 'school.structure', 'school.onboarding'};
    final actions = grant.strings('actions');
    final decidable = desk.owner && desk.active && !over && status == 'requested';
    Future<void> decide(String decision) async {
      final messenger = ScaffoldMessenger.of(context);
      final session = context.session;
      final sure = await confirm(
        context,
        title: decision == 'approve'
            ? t('Let EDAYA look at your school?', 'Autoriser EDAYA à consulter votre école ?')
            : t('End this access now?', 'Mettre fin à cet accès ?'),
        detail: decision == 'approve'
            ? t(
                'Until ${context.lang.dateTime(grant.s('expiresAt'))}. You can end it at any time.',
                'Jusqu’au ${context.lang.dateTime(grant.s('expiresAt'))}. Vous pouvez y mettre fin à tout moment.',
              )
            : t(
                'The operator loses access immediately.',
                'L’opérateur perd l’accès immédiatement.',
              ),
        action: decision == 'approve' ? t('Allow', 'Autoriser') : t('End access', 'Mettre fin'),
        danger: decision != 'approve',
      );
      if (!sure || !context.mounted) return;
      final error = await context.attempt(
        () => desk.client!.requestRoute<Json>(
          'POST',
          '${_root}decide-access',
          body: {
            'requestId': 'grant-${grant.id}-${grant['revision']}-$decision',
            'id': grant.id,
            'revision': grant['revision'],
            'decision': decision,
          },
        ),
      );
      if (error != null) showToast(messenger, error, tone: Tone.danger);
      session.touch(const ['support']);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: Surface(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    [
                      for (final action in actions)
                        switch (action) {
                          'school.summary' => t('School overview', 'Aperçu de l’école'),
                          'school.structure' => t('Classes and subjects', 'Classes et matières'),
                          'school.onboarding' => t('First set-up', 'Première configuration'),
                          _ => action,
                        },
                    ].join(' · '),
                    style: context.type.titleSmall,
                  ),
                ),
                StatusPill(
                  over
                      ? t('Ended', 'Terminé')
                      : switch (status) {
                          'approved' => t('Allowed', 'Autorisé'),
                          'revoked' => t('Ended', 'Terminé'),
                          _ => t('Waiting for you', 'En attente'),
                        },
                  tone: over || status == 'revoked'
                      ? Tone.neutral
                      : status == 'approved'
                      ? Tone.ok
                      : Tone.warn,
                ),
              ],
            ),
            Text(
              t(
                'Until ${context.lang.dateTime(grant.s('expiresAt'))}',
                'Jusqu’au ${context.lang.dateTime(grant.s('expiresAt'))}',
              ),
              style: context.type.bodySmall,
            ),
            if (desk.owner && status != 'revoked' && !over)
              Padding(
                padding: const EdgeInsets.only(top: Gap.sm),
                child: Wrap(
                  spacing: Gap.sm,
                  children: [
                    if (decidable && actions.isNotEmpty && actions.every(known.contains))
                      FilledButton(
                        onPressed: () => decide('approve'),
                        child: Text(t('Allow', 'Autoriser')),
                      ),
                    OutlinedButton(
                      onPressed: () => decide('revoke'),
                      child: Text(
                        status == 'approved'
                            ? t('End access', 'Mettre fin')
                            : t('Refuse', 'Refuser'),
                      ),
                    ),
                  ],
                ),
              )
            else if (!desk.owner && status == 'requested' && !over)
              Text(
                t('Only the owner can decide.', 'Seul le propriétaire peut décider.'),
                style: context.type.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}
