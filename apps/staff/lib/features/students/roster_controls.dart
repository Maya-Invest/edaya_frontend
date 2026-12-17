import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'roster_documents_controller.dart';

class RosterControls extends LView<RosterDocumentsController> {
  const RosterControls({super.key});
  @override
  Widget buildView(BuildContext context, RosterDocumentsController controller) {
    final c = controller, d = c.directory, t = context.t;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.related,
      children: [
        if (d.periods.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: DropdownButtonFormField<String>(
              decoration: InputDecoration(
                labelText: t('Période d’évaluation', 'Assessment period'),
              ),
              key: ValueKey(d.periodId),
              initialValue: d.periodId,
              isExpanded: true,
              items: [
                for (final period in d.periods)
                  DropdownMenuItem(
                    value: period['id'],
                    child: Text(
                      period['name'],
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) => d.choosePeriod(value!),
            ),
          ),
        if (c.busy) const LinearProgressIndicator(),
        if (c.failed || c.remaining != null)
          Semantics(
            liveRegion: true,
            child: Text(
              c.failed
                  ? t(
                      'Demande impossible. Réessayez.',
                      'Could not request documents. Try again.',
                    )
                  : c.remaining == 0
                  ? t(
                      'Création des documents demandée.',
                      'Document generation requested.',
                    )
                  : t(
                      '${c.remaining} cartes en échec. Relancez pour réessayer.',
                      '${c.remaining} cards failed. Request again to retry.',
                    ),
            ),
          ),
      ],
    );
  }
}
