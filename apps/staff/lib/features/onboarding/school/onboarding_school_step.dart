import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../data/onboarding_service.dart';
import 'onboarding_school_controller.dart';

class OnboardingSchoolStep extends LScopedView<OnboardingSchoolController> {
  const OnboardingSchoolStep({
    super.key,
    this.initial,
    this.ownerIdentifier,
    this.countryCodes = const {'CI'},
    required this.onChanged,
    required this.onContinue,
  });
  final SchoolInput? initial;
  final String? ownerIdentifier;
  final Set<String> countryCodes;
  final void Function(SchoolInput, String?) onChanged;
  final VoidCallback onContinue;

  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<OnboardingSchoolController>(
      () => OnboardingSchoolController(
        scope.find<SettingsController>(),
        onChanged,
        onContinue,
        ownerIdentifier,
        initial,
      ),
    );
  }

  @override
  Widget buildView(
    BuildContext context,
    OnboardingSchoolController controller,
  ) {
    final c = controller;
    final t = context.t;
    final d = c.draft;
    final errors = c.issues(countryCodes);
    String? error(String key) => switch (errors[key]) {
      SchoolIssue.required => t('Champ obligatoire.', 'Required.'),
      SchoolIssue.currency => t(
        'Utilisez trois lettres, par exemple XOF.',
        'Use three letters, such as XOF.',
      ),
      SchoolIssue.date => t(
        'Saisissez une date valide au format JJ/MM/AAAA.',
        'Enter a valid date as YYYY-MM-DD.',
      ),
      SchoolIssue.reversed => t(
        'La fin précède le début.',
        'End precedes start.',
      ),
      SchoolIssue.outside => t(
        'Hors de l’année scolaire.',
        'Outside the school year.',
      ),
      SchoolIssue.overlap => t(
        'Les périodes se chevauchent.',
        'Dates overlap another period.',
      ),
      SchoolIssue.repeated => t('Nom déjà utilisé.', 'Name already in use.'),
      SchoolIssue.unsupported => t(
        'Choisissez un pays disponible.',
        'Choose an available country.',
      ),
      null => null,
    };
    void submit() => c.submit(countryCodes);
    Future<DateTime?> pick(DateTime? day) => showLevitDialog<DateTime>(
      context: context,
      builder: (_) => DatePickerDialog(
        firstDate: DateTime(1900),
        lastDate: DateTime(2199, 12, 31),
        initialDate: day ?? DateTime.now(),
      ),
    );

    Widget field(
      String id,
      String label, {
      String? hint,
      bool date = false,
      bool last = false,
      int? limit,
    }) => TextField(
      key: ValueKey('school-$id'),
      controller: c.field(id),
      focusNode: c.focus(id),
      keyboardType: date ? TextInputType.datetime : TextInputType.text,
      textCapitalization: limit == 3
          ? TextCapitalization.characters
          : TextCapitalization.words,
      maxLength: limit,
      decoration: InputDecoration(
        labelText: label,
        errorText: error(id),
        errorMaxLines: 4,
        hintText: date ? t('JJ/MM/AAAA', 'YYYY-MM-DD') : hint,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        counterText: '',
        suffixIcon: date
            ? IconButton(
                tooltip: t('Choisir la date', 'Choose date'),
                onPressed: () => c.chooseDate(id, pick),
                icon: const Icon(
                  Icons.calendar_today_outlined,
                  size: Desk.icon,
                ),
              )
            : null,
      ),
      onChanged: (_) => c.edit(id),
      textInputAction: last ? TextInputAction.done : TextInputAction.next,
      onSubmitted: last ? (_) => submit() : null,
    );

    Widget choice(
      String id,
      String label,
      String value,
      Iterable<String> options,
      ValueChanged<String?> change, {
      bool country = false,
    }) => DropdownButtonFormField<String>(
      key: ValueKey((id, value)),
      initialValue: value.isEmpty ? null : value,
      focusNode: c.focus(id),
      isExpanded: true,
      menuMaxHeight: Desk.maxForm,
      decoration: InputDecoration(
        labelText: label,
        errorText: error(id),
        errorMaxLines: 4,
        floatingLabelBehavior: FloatingLabelBehavior.always,
      ),
      items: [
        for (final item in options)
          DropdownMenuItem(
            value: item,
            enabled:
                !country ||
                OnboardingSchoolController.available(item, countryCodes),
            child: Tooltip(
              message: item,
              excludeFromSemantics: true,
              child: Text(item, overflow: TextOverflow.ellipsis),
            ),
          ),
      ],
      onChanged: change,
    );

    Widget heading(String text) => Semantics(
      header: true,
      child: Text(text, style: context.type.titleMedium),
    );
    Widget line(List<Widget> cells) => LayoutBuilder(
      builder: (ctx, box) {
        final stacked =
            box.maxWidth < cells.length * (Desk.facet + Desk.group) ||
            MediaQuery.textScalerOf(ctx).scale(14) > 16;
        if (stacked) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Desk.group,
            children: cells,
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Desk.group,
          children: [for (final cell in cells) Expanded(child: cell)],
        );
      },
    );
    final start = t('Début', 'Start');
    final end = t('Fin', 'End');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Desk.group,
      children: [
        field('name', t('Nom de l’établissement', 'School name')),
        line([
          field('short', t('Nom court', 'Short name')),
          field('city', t('Ville', 'City')),
        ]),
        line([
          choice(
            'country',
            t('Pays', 'Country'),
            d.country,
            c.countries,
            (v) => c.chooseCountry(v, countryCodes),
            country: true,
          ),
          choice(
            'zone',
            t('Fuseau horaire', 'Time zone'),
            d.timeZone,
            c.zones,
            c.chooseZone,
          ),
          field(
            'currency',
            t('Devise', 'Currency'),
            hint: 'XOF, EUR, USD',
            limit: 3,
          ),
        ]),
        const Divider(),
        heading(t('Année scolaire', 'Academic year')),
        line([
          field('start', start, date: true),
          field('end', end, date: true),
        ]),
        Wrap(
          spacing: Desk.related,
          children: [
            for (final entry in [
              ('trimester', t('Trimestres', 'Trimesters')),
              ('semester', t('Semestres', 'Semesters')),
            ])
              ChoiceChip(
                selected: d.periodType == entry.$1,
                onSelected: (_) => c.chooseType(entry.$1),
                label: Text(entry.$2),
              ),
          ],
        ),
        Text(
          t(
            'La première période sera active à l’ouverture de l’établissement.',
            'The first period will be active when the school opens.',
          ),
          style: context.type.bodySmall,
        ),
        for (final i in Iterable<int>.generate(d.periods.length))
          line([
            field('label$i', t('Période', 'Period')),
            field('start$i', start, date: true),
            field('end$i', end, date: true, last: i == d.periods.length - 1),
          ]),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            key: const ValueKey('school-continue'),
            onPressed: submit,
            child: Text(t('Continuer', 'Continue')),
          ),
        ),
      ],
    );
  }
}
