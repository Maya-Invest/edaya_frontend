part of 'fees_page.dart';

class _Editor extends LScopedView<FeeEditorController> {
  const _Editor(this.target, {super.key});
  final FeeTarget target;
  @override
  List<Object?> get args => [target];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put(
      () => FeeEditorController(
        scope.find<FeesController>(),
        target,
        confirmDiscard,
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, FeeEditorController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    final action = l.action(target.action);
    final title = target.action == FeeAction.edit
        ? t('Modifier les frais', 'Edit fee')
        : action;
    final fee = target.fee;
    final issue = switch (c.issue) {
      FeeIssue.denied => t(
        'Accès refusé. Vérifiez vos autorisations.',
        'Access denied. Check your permissions.',
      ),
      FeeIssue.invalid => t(
        'Vérifiez le montant et les échéances.',
        'Check the amount and due dates.',
      ),
      FeeIssue.conflict => t(
        'Ces frais ont changé. Actualisez le catalogue.',
        'This fee has changed. Refresh the catalog.',
      ),
      FeeIssue.uncertain => t(
        'Enregistrement non confirmé. Réessayez avec les mêmes valeurs.',
        'Save unconfirmed. Retry with the same values.',
      ),
      null => null,
    };
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): c.cancel},
      child: SingleChildScrollView(
        child: DeskPage(
          title: title,
          reading: true,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.inset,
            children: [
              if (c.form)
                const _Fields()
              else if (fee != null) ...[
                Text(
                  target.action == FeeAction.archive
                      ? t(
                          'Archiver « ${fee.name} » ? Les factures existantes seront conservées.',
                          'Archive “${fee.name}”? Existing invoices will be retained.',
                        )
                      : t(
                          'Activer « ${fee.name} » pour cette année scolaire ?',
                          'Activate “${fee.name}” for this school year?',
                        ),
                ),
                if (c.hasAuto)
                  result(
                    context,
                    c,
                    (options) => Text(
                      !c.autoAllowed
                          ? t(
                              'Autorisation de facturation automatique requise.',
                              'Automatic billing permission required.',
                            )
                          : target.action == FeeAction.activate
                          ? t(
                              'Les élèves admissibles recevront les factures manquantes.',
                              'Eligible students will receive missing invoices.',
                            )
                          : t(
                              'La facturation automatique sera suspendue.',
                              'Automatic billing will stop.',
                            ),
                    ),
                  ),
              ],
              if (issue != null) _error(context, issue),
              DeskGroup([
                TextButton(
                  onPressed: c.busy ? null : c.cancel,
                  autofocus: !c.form,
                  child: Text(t('Annuler', 'Cancel')),
                ),
                FilledButton(
                  onPressed: c.ready ? c.save : null,
                  child: Text(
                    c.busy
                        ? t('Enregistrement…', 'Saving…')
                        : c.issue == FeeIssue.uncertain
                        ? t('Réessayer', 'Retry')
                        : c.form
                        ? t('Enregistrer', 'Save')
                        : action,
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

Widget _error(BuildContext context, String text) => Semantics(
  liveRegion: true,
  child: Text(
    text,
    style: context.type.bodyMedium?.copyWith(color: context.colors.error),
  ),
);

class _Fields extends LView<FeeEditorController> {
  const _Fields();
  @override
  Widget buildView(BuildContext context, FeeEditorController controller) {
    final c = controller;
    final l = context.labels;
    final t = l.t;
    final currency = c.money.currency;
    Widget input(
      String key,
      String label, {
      bool numeric = false,
      bool date = false,
      String? error,
      int lines = 1,
    }) {
      return TextField(
        key: ValueKey(key),
        controller: c.fields[key],
        autofocus: key == 'name',
        readOnly: c.locked,
        keyboardType: numeric
            ? const TextInputType.numberWithOptions(decimal: true)
            : null,
        maxLines: lines,
        decoration: InputDecoration(
          labelText: label,
          hintText: date ? t('AAAA-MM-JJ', 'YYYY-MM-DD') : null,
          errorText: !date || c.validDate(key)
              ? error
              : t(
                  'Date attendue au format AAAA-MM-JJ',
                  'Enter a valid date as YYYY-MM-DD',
                ),
          errorMaxLines: 3,
        ),
        onChanged: (v) => c.change(key, v),
      );
    }

    Widget line(Widget left, Widget right) => LayoutBuilder(
      builder: (context, box) {
        if (!Desk.showGrid(box.maxWidth, 4, MediaQuery.textScalerOf(context))) {
          return Column(spacing: Desk.inset, children: [left, right]);
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Desk.inset,
          children: [
            Expanded(child: left),
            Expanded(child: right),
          ],
        );
      },
    );
    final invalidPrice = c.value('price').isNotEmpty && !c.validAmount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.inset,
      children: [
        line(
          input('name', t('Nom des frais', 'Fee name')),
          input(
            'shortName',
            t('Nom court', 'Short name'),
            error: c.value('shortName').characters.length > 32
                ? t('32 caractères maximum', 'Up to 32 characters')
                : null,
          ),
        ),
        line(
          _Choice(
            t('Catégorie', 'Category'),
            c.value('category'),
            categories,
            c.locked ? null : (v) => c.change('category', v),
          ),
          input(
            'price',
            t('Montant ($currency)', 'Amount ($currency)'),
            numeric: true,
            error: invalidPrice
                ? t(
                    'Montant positif, ${c.money.digits} décimale(s) maximum.',
                    'Enter a positive amount with up to ${c.money.digits} decimal places.',
                  )
                : null,
          ),
        ),
        if (!c.money.supported ||
            c.money.currency != c.page.service.currency.currency)
          _error(
            context,
            t(
              'Vérifiez la devise de l’établissement.',
              'Check the school currency.',
            ),
          ),
        input(
          'description',
          t('Description facultative', 'Description (optional)'),
          lines: 2,
        ),
        const Divider(height: 1),
        Text(
          t('Échéancier', 'Payment schedule'),
          style: context.type.titleMedium,
        ),
        if (c.parts.isEmpty || c.value('dueDate').isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: SizedBox(
              width: Desk.search,
              child: input(
                'dueDate',
                t('Échéance facultative', 'Due date (optional)'),
                date: true,
              ),
            ),
          ),
        for (final (index, i) in c.parts.indexed)
          Column(
            key: ValueKey(i),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.related,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      t('Versement ${index + 1}', 'Installment ${index + 1}'),
                      style: context.type.labelLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: t('Retirer ce versement', 'Remove installment'),
                    onPressed: c.locked ? null : () => c.removePart(i),
                    icon: const Icon(
                      Icons.remove_circle_outline,
                      size: Desk.icon,
                    ),
                  ),
                ],
              ),
              input('label$i', t('Libellé', 'Label')),
              line(
                input(
                  'percentage$i',
                  t('Part (%)', 'Share (%)'),
                  numeric: true,
                  error:
                      c.value('percentage$i').isNotEmpty && c.percent(i) == null
                      ? t('De 0,01 à 100', 'From 0.01 to 100')
                      : null,
                ),
                input('dueDate$i', t('Date limite', 'Due date'), date: true),
              ),
            ],
          ),
        DeskGroup([
          OutlinedButton.icon(
            onPressed: c.locked ? null : c.addPart,
            icon: const Icon(Icons.add, size: Desk.icon),
            label: Text(t('Ajouter un versement', 'Add installment')),
          ),
          if (c.parts.isNotEmpty)
            Semantics(
              liveRegion: true,
              child: Text(
                c.balanced
                    ? t('Total de 100 %', 'Total 100%')
                    : t(
                        'Total ${c.total.toStringAsFixed(2).replaceAll('.', ',')} % sur 100 %',
                        'Total ${c.total.toStringAsFixed(2)}% of 100%',
                      ),
                style: TextStyle(
                  color: c.balanced ? null : context.colors.error,
                ),
              ),
            ),
        ]),
        const Divider(height: 1),
        result(context, c, (options) {
          if (!c.autoAllowed) {
            return Text(
              t(
                'Facturation · ${l.label(c.mode)}. Les règles automatiques nécessitent une autorisation.',
                'Billing · ${l.label(c.mode)}. Automated rules require additional permission.',
              ),
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Desk.inset,
            children: [
              SizedBox(
                width: Desk.search,
                child: _Choice(
                  t('Facturation', 'Billing'),
                  c.mode,
                  billingModes,
                  c.locked ? null : (v) => c.change('mode', v),
                ),
              ),
              if (c.mode != 'off')
                Text(
                  t(
                    'Les élèves admissibles recevront les factures manquantes. Les factures existantes restent inchangées.',
                    'Eligible students will receive missing invoices. Existing invoices remain unchanged.',
                  ),
                ),
              if (c.mode == 'matching') ...[
                _Audience(options.grades, true),
                _Audience(options.placements, false),
              ],
            ],
          );
        }),
      ],
    );
  }
}

class _Audience extends LView<FeeEditorController> {
  const _Audience(this.options, this.grade);
  final Map<String, String> options;
  final bool grade;
  @override
  Widget buildView(BuildContext context, FeeEditorController controller) {
    final c = controller;
    final t = context.t;
    final selection = c.audience(grade);
    if (options.isEmpty && selection == null) {
      return DeskGroup([
        Text(
          grade
              ? t('Aucun niveau configuré.', 'No grade levels configured.')
              : t(
                  'Aucun statut de placement configuré.',
                  'No placement statuses configured.',
                ),
        ),
        if (!grade)
          TextButton(
            onPressed: c.page.placements,
            child: Text(t('Statuts de placement', 'Placement statuses')),
          ),
      ]);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: Text(
            grade
                ? t('Tous les niveaux', 'All grade levels')
                : t('Tous les statuts de placement', 'All placement statuses'),
          ),
          value: selection == null,
          onChanged: c.locked
              ? null
              : (all) => c.select(grade, all == true ? null : <String>{}),
        ),
        if (selection != null) ...[
          for (final e in options.entries)
            CheckboxListTile(
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(e.value),
              value: selection.contains(e.key),
              onChanged: c.locked
                  ? null
                  : (v) => c.toggle(grade, e.key, v == true),
            ),
          if (!c.validSelection(grade))
            _error(
              context,
              t(
                'Sélectionnez au moins une option disponible.',
                'Select at least one available option.',
              ),
            ),
        ],
      ],
    );
  }
}
