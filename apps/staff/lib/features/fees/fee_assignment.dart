import 'package:edaya_staff/common/widgets/staff_layers.dart';
import 'package:edaya_staff/app_shell/app_shell_controller.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/common/models/record.dart';
import 'package:edaya_staff/common/widgets/discard_changes.dart';
import 'package:edaya_staff/common/widgets/read_result.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'fee.dart';
import 'fee_assignment_controller.dart';

class FeeAssignment extends LScopedView<FeeAssignmentController> {
  const FeeAssignment(
    this.fees, {
    required this.cancel,
    required this.done,
    this.fixedId,
    super.key,
  });
  final List<Fee> fees;
  final String? fixedId;
  final VoidCallback cancel;
  final AssignmentDone done;
  @override
  List<Object?> get args => [fixedId];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => FeeAssignmentController(
        scope.find<AppShellController>(),
        fees,
        fixedId,
        cancel,
        done,
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, FeeAssignmentController controller) {
    final c = controller;
    final t = context.t;
    final l = context.labels;
    final fee = c.fee;
    final issue = switch (c.issue) {
      AssignmentIssue.denied => t(
        'Cette attribution n’est pas autorisée.',
        'You cannot assign this fee.',
      ),
      AssignmentIssue.invalid => t(
        'Vérifiez le montant et la date.',
        'Check the amount and due date.',
      ),
      AssignmentIssue.duplicate => t(
        'Attribution en conflit. Vérifiez les factures existantes.',
        'Assignment conflict. Check existing invoices.',
      ),
      AssignmentIssue.uncertain => t(
        'Attribution non confirmée. Réessayez avec la même sélection.',
        'Assignment unconfirmed. Retry with the same selection.',
      ),
      null => null,
    };
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): cancel},
      child: StaffScrollPage(
        child: DeskPage(
          reading: true,
          title: t('Attribuer les frais', 'Assign fee'),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              if (fee == null)
                Text(t('Aucun frais actif.', 'No active fees.'))
              else ...[
                if (fixedId == null)
                  DropdownButtonFormField<String>(
                    decoration: InputDecoration(labelText: t('Frais', 'Fee')),
                    initialValue: fee.id,
                    isExpanded: true,
                    items: [
                      for (final item in c.fees)
                        DropdownMenuItem(
                          value: item.id,
                          child: Text(
                            item.name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: c.locked ? null : c.chooseFee,
                  ),
                DeskGroup([
                  if (fixedId != null)
                    Text(fee.name, style: context.type.titleMedium),
                  Text(
                    fee.currency.format(fee.price, l.language),
                    style: context.type.titleMedium,
                  ),
                ]),
                DeskGroup([
                  SizedBox(
                    width: Desk.search,
                    child: TextField(
                      controller: c.amount,
                      readOnly: c.locked,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: c.changePrice,
                      decoration: InputDecoration(
                        labelText: t(
                          'Autre montant (${fee.currency.currency})',
                          'Override (${fee.currency.currency})',
                        ),
                        errorMaxLines: 3,
                        errorText: c.validAmount
                            ? null
                            : t(
                                'Montant positif requis.',
                                'Enter a positive amount.',
                              ),
                      ),
                    ),
                  ),
                  SizedBox(
                    width: Desk.search,
                    child: TextField(
                      controller: c.due,
                      readOnly: c.locked,
                      onChanged: c.changeDate,
                      decoration: InputDecoration(
                        labelText: t(
                          'Échéance facultative',
                          'Due date (optional)',
                        ),
                        hintText: t('AAAA-MM-JJ', 'YYYY-MM-DD'),
                        errorText: c.validDate
                            ? null
                            : t('Date invalide', 'Invalid date'),
                      ),
                    ),
                  ),
                ]),
                Text(
                  t(
                    'Laissez les champs vides pour conserver le tarif et les échéances du catalogue.',
                    'Leave blank to use the catalog price and due dates.',
                  ),
                  style: context.type.bodySmall,
                ),
                const Divider(height: 1),
                result(context, c, (_) => const _Chooser()),
              ],
              if (issue != null)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    issue,
                    style: TextStyle(color: context.colors.error),
                  ),
                ),
              DeskGroup([
                TextButton(
                  onPressed: c.busy ? null : cancel,
                  child: Text(t('Annuler', 'Cancel')),
                ),
                if (fee != null)
                  FilledButton(
                    onPressed: c.ready ? c.submit : null,
                    child: Text(
                      c.busy
                          ? t('Attribution…', 'Assigning…')
                          : c.issue == AssignmentIssue.uncertain
                          ? t('Réessayer', 'Retry')
                          : c.batch
                          ? t(
                              'Attribuer à ${c.count} élèves',
                              'Assign to ${c.count} students',
                            )
                          : t('Créer la facture', 'Create invoice'),
                    ),
                  ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _Chooser extends LView<FeeAssignmentController> {
  const _Chooser();
  @override
  Widget buildView(BuildContext context, FeeAssignmentController controller) {
    final c = controller;
    final t = context.t;
    final classes = c.classes;
    final matches = c.matched;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Desk.related,
      children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: c.batch,
          title: Text(t('Plusieurs élèves', 'Multiple students')),
          onChanged: c.locked ? null : (v) => c.setBatch(v == true),
        ),
        DeskCollectionToolbar(
          search: DeskSearchField(
            field: c.search,
            label: t('Rechercher un élève', 'Search students'),
            onChanged: c.type,
            submit: c.type,
          ),
          summary: c.batch
              ? t('${c.count} sur 100 élèves', '${c.count} of 100 students')
              : context.labels.resultCount(matches.length),
          filter: classes.isEmpty
              ? null
              : SizedBox(
                  width: Desk.facet,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    key: ValueKey(c.classId),
                    initialValue: c.classId ?? '',
                    decoration: InputDecoration(
                      labelText: t('Classe', 'Class'),
                    ),
                    items: [
                      DropdownMenuItem(
                        value: '',
                        child: Text(t('Toutes', 'All')),
                      ),
                      for (final e in classes.entries)
                        DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => c.filterClass(v == '' ? null : v),
                  ),
                ),
          resetLabel: t('Réinitialiser les filtres', 'Reset filters'),
          reset: c.classId != null ? () => c.filterClass(null) : null,
        ),
        if (c.hiddenSelection.isNotEmpty)
          DeskGroup([
            for (final s in c.hiddenSelection)
              InputChip(
                label: Text(name(s)),
                onDeleted: c.locked ? null : () => c.toggle(s),
              ),
          ]),
        if (matches.isEmpty)
          Text(t('Aucun élève admissible.', 'No eligible students.')),
        for (final s in matches.take(c.limit))
          ListTile(
            contentPadding: EdgeInsets.zero,
            onTap: c.locked ? null : () => c.toggle(s),
            selected: c.checked(s),
            leading: Icon(
              c.checked(s)
                  ? Icons.check_circle_outlined
                  : Icons.circle_outlined,
              size: Desk.icon,
            ),
            title: Text(name(s)),
            subtitle: Text(
              [?classes[s['classId']], ?s['identifier']].join(' · '),
            ),
          ),
        if (matches.length > c.limit)
          TextButton(
            onPressed: c.more,
            child: Text(t('Afficher la suite', 'Show more')),
          ),
      ],
    );
  }
}
