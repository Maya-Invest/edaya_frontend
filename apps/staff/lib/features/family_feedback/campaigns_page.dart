import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/app_shell/shell_data_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/message_date.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'campaigns_controller.dart';
import 'campaign_detail_controller.dart';
import 'campaign_review_controller.dart';
import 'campaign_editor_controller.dart';
part 'campaign_editor.dart';
part 'campaign_detail.dart';
part 'campaign_review.dart';

extension CampaignWords on StaffLabels {
  String feedback(String key) => switch (key) {
    'all' => t('Tous les statuts', 'All statuses'),
    'draft' => t('Brouillon', 'Draft'),
    'scheduled' => t('Planifiée', 'Scheduled'),
    'open' => t('Ouverte', 'Open'),
    'closed' => t('Clôturée', 'Closed'),
    'published' => t('Publiée', 'Published'),
    'cancelled' => t('Annulée', 'Cancelled'),
    'archived' => t('Archivée', 'Archived'),
    'setup' => t('Paramétrage', 'Setup'),
    'audience' => 'Audience',
    'results' => t('Résultats', 'Results'),
    'moderation' => t('Modération', 'Moderation'),
    'edit' => t('Modifier', 'Edit'),
    'schedule' => t('Planifier', 'Schedule'),
    'activate' => t('Ouvrir', 'Open campaign'),
    'close' => t('Clôturer', 'Close campaign'),
    'cancel' => t('Annuler la campagne', 'Cancel campaign'),
    'archive' => t('Archiver', 'Archive'),
    'theme' => t('Rédiger une synthèse', 'Edit themes'),
    'publish' => t('Publier', 'Publish'),
    'create' => t('Créer une campagne', 'Create campaign'),
    'privacy' => t(
      'Les réponses sont confidentielles et regroupées. Seuls les modérateurs autorisés voient les commentaires bruts, jamais l’enseignant évalué. Ces résultats ne sont pas des notes scolaires.',
      'Responses are confidential and reported in aggregate. Only authorized moderators can read individual comments. Teachers being reviewed cannot see them. These results are separate from grades.',
    ),
    'denied' => t('Accès refusé', 'Access denied'),
    'save' => t(
      'Échec de l’enregistrement. Réessayez.',
      'Could not save. Try again.',
    ),
    'dates' => t(
      'La planification nécessite les deux dates.',
      'Scheduling requires both dates.',
    ),
    'format' => t(
      'Saisissez une date et une heure valides.',
      'Enter a valid date and time.',
    ),
    'opensAt' => t('Ouverture prévue', 'Scheduled opening'),
    'closesAt' => t('Clôture prévue', 'Scheduled closing'),
    'openedAt' => t('Ouverture réelle', 'Opened'),
    'closedAt' => t('Clôture réelle', 'Closed on'),
    'publishedAt' => t('Date de publication', 'Published on'),
    'archivedAt' => t('Date d’archivage', 'Archived on'),
    'cancelledAt' => t('Date d’annulation', 'Cancelled on'),
    'invalid' => t(
      'La clôture doit suivre l’ouverture.',
      'Closing must follow opening.',
    ),
    'elapsed' => t(
      'La date de clôture est passée.',
      'The closing date has passed.',
    ),
    'classes' => t(
      'Choisissez au moins une classe.',
      'Choose at least one class.',
    ),
    'disabled' => t(
      'Les commentaires sont désactivés.',
      'Comments are disabled.',
    ),
    'purged' => t(
      'Les réponses ont été supprimées.',
      'Responses have been purged.',
    ),
    'lifecycle' => t(
      'Cette action n’est plus disponible.',
      'This action is no longer available.',
    ),
    _ => key,
  };
  String action(String key) => feedback(key == 'open' ? 'activate' : key);
  String comments(Json item) => item['allowComment'] == true
      ? t('Avec commentaires', 'Comments enabled')
      : t('Sans commentaires', 'Comments disabled');
  String get wholeYear => t('Année complète', 'Whole year');
}

Widget campaignBadge(BuildContext context, String status) => DeskStatus(
  context.labels.feedback(status),
  tone: switch (status) {
    'published' || 'open' => DeskTone.success,
    'scheduled' => DeskTone.info,
    _ => DeskTone.neutral,
  },
);

class CampaignsPage extends LScopedView<CampaignsController> {
  const CampaignsPage({super.key});
  @override
  void onConfigureScope(LevitScope scope) => scope.put<CampaignsController>(
    () => CampaignsController(
      scope.find<AppShellController>(),
      scope.find<SettingsController>(),
    ),
  );
  @override
  Widget buildView(BuildContext context, CampaignsController controller) {
    final c = controller, t = context.t, l = context.labels;
    if (!c.canLoad) {
      return Center(
        child: Text(
          t('Sélectionnez une année scolaire.', 'Select a school year.'),
        ),
      );
    }
    final id = c.selected;
    return StaffLayers(
      panel: id == null ? null : _Detail(id, key: ValueKey(id)),
      onClose: () => c.open(),
      dialog: c.modal == 'create' && c.manage ? const _Editor() : null,
      onCancel: () => c.open(),
      child: SingleChildScrollView(
        key: const PageStorageKey('feedback-list'),
        child: DeskPage(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              DeskCollectionToolbar(
                search: DeskSearchField(
                  field: c.search,
                  label: t('Rechercher une campagne', 'Search campaigns'),
                  onChanged: c.type,
                  submit: (_) => c.apply(),
                ),
                resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
                reset: (c.status == 'all' ? 0 : 1) > 0
                    ? () => c.apply(state: 'all')
                    : null,
                filter: DeskFilterMenu(
                  label: t('Filtrer', 'Filter'),
                  active: c.status == 'all' ? 0 : 1,
                  children: [
                    for (final key in feedbackStates)
                      MenuItemButton(
                        onPressed: () => c.apply(state: key),
                        leadingIcon: Icon(key == c.status ? Icons.check : null),
                        child: Text(l.feedback(key)),
                      ),
                  ],
                ),
                summary: c.data == null
                    ? null
                    : context.labels.resultCount(c.data!.total),
                primary: c.manage
                    ? FilledButton.icon(
                        icon: const Icon(Icons.add),
                        onPressed: () => c.action('create'),
                        label: Text(l.feedback('create')),
                      )
                    : null,
                menu: DeskCollectionMenu(
                  label: t('Actions du tableau', 'Table actions'),
                  commands: {
                    t('Actualiser', 'Refresh'): c.refresh,
                    t('Exporter en CSV', 'Export CSV'): c.exporting
                        ? null
                        : c.export,
                  },
                ),
              ),
              if (c.issue != null)
                Text(
                  c.issue == 'export'
                      ? t('Échec de l’export.', 'Could not export.')
                      : t('Échec du chargement.', 'Could not load more.'),
                  style: TextStyle(color: context.colors.error),
                ),
              result(context, c, (page) {
                if (page.items.isEmpty) {
                  return Text(
                    c.filtered
                        ? t(
                            'Aucun résultat pour ces critères.',
                            'No matching campaigns.',
                          )
                        : t(
                            'Aucune campagne pour cette année.',
                            'No campaigns this year.',
                          ),
                  );
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final row in page.items) ...[
                      const Divider(height: 1),
                      InkWell(
                        onTap: () => c.open(id: row['id']),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: Desk.inset,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: Desk.related,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      row['title'],
                                      style: context.type.titleMedium,
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right),
                                ],
                              ),
                              DeskGroup([
                                campaignBadge(context, row['status']),
                                if (row['templateTitle'] != row['title'])
                                  Text(row['templateTitle']),
                                Text(l.comments(row)),
                              ]),
                              DeskGroup([
                                Text(
                                  row['classCount'] == 1
                                      ? t('1 classe', '1 class')
                                      : t(
                                          "${row['classCount']} classes",
                                          "${row['classCount']} classes",
                                        ),
                                ),
                                if (row['eligibleSlotCount'] != 0)
                                  Text(
                                    t(
                                      '${progress(row)} réponses',
                                      '${progress(row)} responses',
                                    ),
                                  ),
                                if (row['closesAt'] != null)
                                  Text(
                                    '${l.feedback("closesAt")} · ${l.timestamp(row["closesAt"])}',
                                  ),
                              ]),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (page.cursor != null)
                      TextButton(
                        onPressed: c.more ? null : c.next,
                        child: Text(t('Charger la suite', 'Load more')),
                      ),
                  ],
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
