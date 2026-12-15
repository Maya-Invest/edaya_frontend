part of 'design_specimens_page.dart';

class _Controls extends LView<DesignSpecimensController> {
  const _Controls();
  @override
  Widget buildView(BuildContext context, DesignSpecimensController controller) {
    final c = controller;
    final t = context.t;
    final busy = c.busy;
    final mode = c.table;
    final groups = {'6e A': '6e A', '6e B': '6e B'};
    final classes = t('Classe', 'Class');
    final invalid = t('Champ obligatoire.', 'Required.');
    final fields = [
      DeskSearchField(
        field: c.search,
        label: t('Rechercher', 'Search'),
        submit: c.commitSearch,
      ),
      _menu(classes, c.filter, {
        'all': t('Toutes', 'All'),
        ...groups,
      }, c.changeFilter),
      for (final (i, label) in ['Date', t('Du', 'From'), t('Au', 'To')].indexed)
        TextField(
          controller: c.dates[i],
          keyboardType: TextInputType.datetime,
          decoration: InputDecoration(
            labelText: label,
            hintText: 'YYYY-MM-DD',
            suffixIcon: IconButton(
              tooltip: label,
              onPressed: () => c.date(
                i,
                (date) => showLevitDialog<DateTime>(
                  context: context,
                  builder: (_) => DatePickerDialog(
                    firstDate: DateTime(0),
                    lastDate: DateTime(9999, 12, 31),
                    initialDate: date ?? DateTime.now(),
                  ),
                ),
              ),
              icon: const Icon(Icons.calendar_today_outlined, size: Desk.icon),
            ),
          ),
        ),
      TextField(
        controller: c.email,
        decoration: InputDecoration(labelText: t('Courriel', 'Email')),
      ),
      TextField(
        controller: c.name,
        onChanged: c.checkName,
        decoration: InputDecoration(
          labelText: t('Nom', 'Name'),
          errorText: c.invalid ? invalid : null,
        ),
      ),
      TextField(
        controller: c.notes,
        maxLines: 3,
        decoration: InputDecoration(labelText: t('Motif', 'Reason')),
      ),
    ];
    return _column([
      _heading(context, t('Boutons', 'Buttons')),
      DeskGroup([
        FilledButton(
          onPressed: busy ? null : c.toggleBusy,
          child: Text(t('Enregistrer', 'Save')),
        ),
        OutlinedButton(
          onPressed: c.toggleBusy,
          child: Text(
            busy
                ? t('Annuler', 'Cancel')
                : t('Simuler l’attente', 'Simulate wait'),
          ),
        ),
        TextButton(
          onPressed: () => c.changeSection('confirmations'),
          style: TextButton.styleFrom(foregroundColor: context.colors.error),
          child: Text(t('Supprimer', 'Delete')),
        ),
        OutlinedButton(
          onPressed: null,
          child: Text(t('Indisponible', 'Unavailable')),
        ),
        PopupMenuButton<bool>(
          tooltip: t('Affichage', 'View'),
          onSelected: c.changeView,
          icon: Icon(
            mode ? Icons.table_rows_outlined : Icons.view_list_outlined,
          ),
          itemBuilder: (_) => [
            for (final entry in [
              (true, t('Tableau', 'Table')),
              (false, t('Liste', 'List')),
            ])
              CheckedPopupMenuItem(
                value: entry.$1,
                checked: mode == entry.$1,
                child: Text(entry.$2),
              ),
          ],
        ),
      ]),
      if (busy) ...[
        const LinearProgressIndicator(),
        Text(t('Enregistrement…', 'Saving…')),
      ],
      Text(
        t(
          'L’action indisponible nécessiterait une autorisation.',
          'The unavailable action would require permission.',
        ),
        style: context.type.bodySmall,
      ),
      const Divider(),
      _heading(context, t('Champs et filtres', 'Fields and filters')),
      LayoutBuilder(
        builder: (ctx, box) {
          final n = MediaQuery.textScalerOf(ctx).scale(14) > 16
              ? 1
              : (box.maxWidth / 300).floor().clamp(1, 3);
          return Wrap(
            spacing: Desk.group,
            runSpacing: Desk.group,
            children: [
              for (final item in fields)
                SizedBox(
                  width: (box.maxWidth - Desk.group * (n - 1)) / n,
                  child: item,
                ),
            ],
          );
        },
      ),
      DeskGroup([
        _menu(classes, c.group, groups, c.changeGroup),
        _menu(
          t('Choix obligatoire', 'Required choice'),
          c.requiredGroup,
          {'': t('Choisir', 'Choose'), ...groups},
          c.chooseRequired,
        ),
        if (c.requiredGroup.isEmpty)
          Text(invalid, style: TextStyle(color: context.colors.error)),
        Tooltip(
          message: t('Exemple indisponible', 'Unavailable sample'),
          child: OutlinedButton.icon(
            onPressed: null,
            icon: const Icon(Icons.lock_outline),
            label: Text(t('Classe verrouillée', 'Locked class')),
          ),
        ),
      ]),
    ]);
  }
}

class _Confirmations extends LView<DesignSpecimensController> {
  const _Confirmations();
  @override
  Widget buildView(BuildContext context, DesignSpecimensController controller) {
    final t = context.t;
    final result = controller.deleted;
    void show(bool destructive) {
      controller.clearResult();
      showLevitDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => Localizations.override(
          context: context,
          locale: Locale(controller.language),
          child: _Confirmation(destructive),
        ),
      );
    }

    return _column([
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: controller.simulateFailure,
        onChanged: controller.simulate,
        title: Text(t('Simuler un échec', 'Simulate failure')),
      ),
      DeskGroup([
        FilledButton(
          onPressed: () => show(false),
          child: Text(t('Enregistrer', 'Save')),
        ),
        OutlinedButton(
          onPressed: () => show(true),
          child: Text(t('Supprimer', 'Delete')),
        ),
      ]),
      if (result != null)
        Semantics(
          liveRegion: true,
          child: Text(
            result
                ? t('Suppression simulée.', 'Simulated deletion.')
                : t('Enregistrement simulé.', 'Simulated save.'),
          ),
        ),
    ]);
  }
}

class _Confirmation extends LScopedView<SpecimenConfirmationController> {
  const _Confirmation(this.destructive);
  final bool destructive;
  @override
  void onConfigureScope(LevitScope scope) => scope
      .put<SpecimenConfirmationController>(SpecimenConfirmationController.new);

  @override
  Widget buildView(
    BuildContext context,
    SpecimenConfirmationController controller,
  ) {
    final t = context.t;
    final parent = context.levit.find<DesignSpecimensController>();
    final pending = controller.waiting;
    void confirm() => controller.confirm(parent.simulateFailure, () {
      parent.confirmed(destructive);
      if (context.mounted) Navigator.pop(context);
    });
    return PopScope(
      canPop: !pending,
      child: AlertDialog(
        scrollable: true,
        constraints: const BoxConstraints(maxWidth: Desk.maxForm),
        insetPadding: const EdgeInsets.all(Desk.group),
        title: Text(
          destructive
              ? t('Supprimer cet exemple ?', 'Delete this sample?')
              : t('Enregistrer cet exemple ?', 'Save this sample?'),
        ),
        content: _column([
          const Text('Aminata Mariam Koné-Diabaté'),
          if (destructive)
            TextField(
              controller: controller.reason,
              decoration: InputDecoration(
                labelText: t('Motif facultatif', 'Optional reason'),
              ),
            ),
          if (pending) const LinearProgressIndicator(),
          if (controller.failed)
            Semantics(
              liveRegion: true,
              child: Text(
                t(
                  'Échec simulé. Annulez pour modifier le scénario.',
                  'Simulated failure. Cancel to change the scenario.',
                ),
                style: TextStyle(color: context.colors.error),
              ),
            ),
        ]),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: pending ? null : () => Navigator.pop(context),
            child: Text(t('Annuler', 'Cancel')),
          ),
          FilledButton(
            onPressed: pending ? null : confirm,
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: context.colors.error,
                    foregroundColor: context.colors.onError,
                  )
                : null,
            child: Text(
              controller.failed
                  ? t('Réessayer', 'Retry')
                  : t('Confirmer', 'Confirm'),
            ),
          ),
        ],
      ),
    );
  }
}
