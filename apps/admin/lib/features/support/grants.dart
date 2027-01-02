import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../../core/labels.dart';
import '../../core/listing.dart';
import '../../core/models.dart';
import '../../core/scope.dart';
import '../shared/listing_bench.dart';
import '../shared/people.dart';
import 'expiry.dart';
import 'reader.dart';

class GrantsController extends ListingController<Grant> {
  GrantsController(super.session, super.nav) : super(path: '/support/access');

  @override
  String idOf(Grant item) => item.id;

  /// Case subjects for the ids grants carry. The list works without them.
  late final subjects = lxAsyncComputed<Map<String, String>>(() async {
    final result = await session.api.listSupportCases({'limit': 100, 'offset': 0});
    return {for (final row in result.items) SupportCase(row).id: SupportCase(row).subject};
  }, isSensitive: true);

  @override
  Future<ListPage<Grant>> load(Map<String, String> query, int offset) async {
    final result = await session.api.listSupportGrants({'offset': offset, 'limit': pageSize + 1});
    return probe([for (final row in result.items) Grant(row)], offset);
  }

  Future<void> revoke(Grant grant) => session.change('support.revoke', {
    'id': grant.id,
    'revision': grant.revision,
    'decision': 'revoke',
  }, session.api.decideSupportGrant);
}

class GrantsPage extends StatelessWidget {
  const GrantsPage({super.key});

  @override
  Widget build(BuildContext context) => LScopedView<GrantsController>.put(
    () => GrantsController(context.session, context.nav),
    autoWatch: false,
    builder: (context, c) => LWatch(
      () => GrantExpiry(
        grants: c.rows().lastValue?.items ?? const <Grant>[],
        builder: (context) => _listing(context, c),
      ),
    ),
  );

  Widget _listing(BuildContext context, GrantsController c) {
    return ListingBench<Grant>(
      controller: c,
      title: context.t('Temporary access', 'Accès temporaires'),
      description: context.t(
        'Read access to one school for one case, for up to an hour, once its owner agrees. Request it from a case.',
        'Lecture d’une école pour un dossier, une heure au plus, avec l’accord du propriétaire. La demande se fait depuis un dossier.',
      ),
      emptyTitle: context.t('No access requested yet', 'Aucun accès demandé'),
      emptyDetail: context.t(
        'Open a case and choose “Request access”.',
        'Ouvrez un dossier et choisissez « Demander un accès ».',
      ),
      emptyIcon: Icons.lock_clock_outlined,
      leading: (_, row) => SchoolCrest(row.schoolId),
      labelOf: (row) =>
          '${context.directory.schoolName(row.schoolId) ?? row.schoolId}, ${context.word(row.state)}',
      columns: [
        Col(
          label: context.t('School and case', 'École et dossier'),
          flex: 5,
          cell: (context, row) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              SchoolName(row.schoolId, style: context.type.titleSmall),
              LWatch(
                () => Text(
                  c.subjects().lastValue?[row.caseId] ?? row.caseId,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.bodySmall,
                ),
              ),
            ],
          ),
        ),
        Col(
          label: context.t('Operator', 'Opérateur'),
          flex: 3,
          from: 720,
          cell: (_, row) => OperatorName(row.operatorId),
        ),
        Col(
          label: context.t('Expires', 'Expiration'),
          width: 150,
          from: 560,
          cell: (context, row) => Cell(context.lang.dateTime(row.expiresAt)),
        ),
        Col(
          label: context.t('Status', 'État'),
          width: 176,
          cell: (context, row) => context.status(row.state),
        ),
      ],
      panel: (context, row, action) {
        if (row == null) return null;
        final mine =
            row.operatorId == context.session.operator?.id && context.session.can('SUPPORT_ACCESS');
        if (action == 'revoke') {
          return Inspector(
            title: context.t('End this access', 'Mettre fin à cet accès'),
            onClose: c.endAction,
            scroll: false,
            child: PanelForm(
              danger: true,
              submit: context.t('End access', 'Mettre fin à l’accès'),
              items: [
                NoteItem(
                  context.t(
                    'The access stops immediately. A new request needs the owner’s agreement again.',
                    'L’accès cesse immédiatement. Une nouvelle demande nécessitera à nouveau l’accord du propriétaire.',
                  ),
                  tone: Tone.warn,
                ),
              ],
              onSubmit: (_) => c.attempt(context.t, () => c.revoke(row)),
              onCancel: c.endAction,
              onDone: () {
                c.endAction();
                showToast(
                  ScaffoldMessenger.of(context),
                  context.t('Access ended', 'Accès terminé'),
                );
              },
            ),
          );
        }
        return Inspector(
          key: ValueKey(row.id),
          leading: SchoolCrest(row.schoolId, size: 44),
          title: context.directory.schoolName(row.schoolId) ?? row.schoolId,
          status: [context.status(row.state)],
          onClose: c.close,
          actions: [
            if (mine && row.status != 'revoked' && !row.past)
              OutlinedButton(
                onPressed: () => c.act('revoke'),
                child: Text(context.t('End this access', 'Mettre fin à cet accès')),
              ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (mine && row.readable) ...[
                SectionTitle(context.t('Read school data', 'Lire les données de l’école')),
                ConsentedReads(row),
                const SizedBox(height: Gap.lg),
              ],
              Facts([
                (context.t('School', 'École'), SchoolLink(row.schoolId)),
                (
                  context.t('Case', 'Dossier'),
                  Semantics(
                    link: true,
                    child: InkWell(
                      onTap: () => context.nav.open('/support', {'view': 'all', 'id': row.caseId}),
                      child: Text(
                        c.subjects().lastValue?[row.caseId] ?? row.caseId,
                        style: context.type.bodyMedium!.copyWith(
                          color: context.ed.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                (context.t('Operator', 'Opérateur'), OperatorName(row.operatorId)),
                (context.t('Can read', 'Lecture'), row.actions.map(context.word).join(', ')),
                (context.t('Requested', 'Demande'), context.lang.dateTime(row.createdAt)),
                (context.t('Approved', 'Accord'), context.lang.dateTime(row.approvedAt)),
                (context.t('Expires', 'Expiration'), context.lang.dateTime(row.expiresAt)),
              ]),
            ],
          ),
        );
      },
    );
  }
}
