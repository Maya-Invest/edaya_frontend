import 'package:edaya_shared/design.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_staff/router/staff_router.dart';
import 'package:edaya_staff/services/settings_controller.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'design_specimens_controller.dart';
import 'sample_collection.dart';
import 'sample_tasks.dart';

part 'reference_controls.dart';

class DesignSpecimensPage extends LScopedView<DesignSpecimensController> {
  const DesignSpecimensPage(this.address, {super.key});
  final Uri address;
  @override
  List<Object?> get args => [address.query];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<DesignSpecimensController>(
      () => DesignSpecimensController(
        address,
        scope.findOrNull<StaffRouter>(),
        scope.findOrNull<SettingsController>()?.language ?? 'fr',
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, DesignSpecimensController controller) {
    if (!kDebugMode) return const SizedBox.shrink();
    return Theme(
      data: edayaWebTheme(
        compact: true,
        dark:
            controller.dark ?? Theme.of(context).brightness == Brightness.dark,
      ),
      child: Localizations.override(
        context: context,
        locale: Locale(controller.language),
        child: const Scaffold(body: SafeArea(child: _Reference())),
      ),
    );
  }
}

class _Reference extends LView<DesignSpecimensController> {
  const _Reference();
  @override
  Widget buildView(BuildContext context, DesignSpecimensController controller) {
    final c = controller;
    final t = context.t;
    final dark = context.colors.brightness == Brightness.dark;
    final tabs = {
      'controls': t('Contrôles', 'Controls'),
      'confirmations': t('Confirmations', 'Confirmations'),
      'collections': t('Collections', 'Collections'),
      'tasks': t('Formulaires et tâches', 'Forms and tasks'),
      'foundations': t('Fondations', 'Foundations'),
      'read-states': t('États de lecture', 'Read states'),
      'brand': t('Marque', 'Brand'),
      'coverage': t('Couverture', 'Coverage'),
    };
    final section = c.section;
    final width = c.width;
    final scale = c.scale;
    final media = MediaQuery.of(context);
    final narrow =
        media.size.width < Desk.railAt || media.textScaler.scale(14) > 16;
    final preview = switch (section) {
      'confirmations' => const _Confirmations(),
      'collections' => const SampleCollection(),
      'tasks' => const SampleTasks(),
      'foundations' => _foundations(context, c.language),
      'read-states' => _readStates(context, c),
      'brand' => _brand(),
      'coverage' => _coverage(context),
      _ => const _Controls(),
    };
    return SingleChildScrollView(
      child: DeskPage(
        title: t('Référence UI', 'UI reference'),
        primary: DeskGroup([
          _menu(t('Langue', 'Language'), c.language, {
            'fr': 'Français',
            'en': 'English',
          }, c.changeLanguage),
          IconButton(
            tooltip: t('Changer de thème', 'Switch theme'),
            onPressed: () => c.changeAppearance(!dark),
            icon: Icon(
              dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
          ),
        ]),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Desk.group,
          children: [
            if (!c.framed)
              DeskGroup([
                _menu(t('Largeur', 'Width'), width, {
                  0: t('Automatique', 'Auto'),
                  for (final w in [360, 768, 1024, 1280]) w: '$w px',
                }, c.changeWidth),
                _menu(t('Texte', 'Text'), scale, {
                  1: '100%',
                  2: '200%',
                }, c.changeScale),
                Text(
                  t(
                    'Exemples locaux. Les modifications sont temporaires.',
                    'Local samples. Changes are temporary.',
                  ),
                  style: context.type.bodySmall,
                ),
              ]),
            if (narrow)
              _menu(t('Section', 'Section'), section, tabs, c.changeSection)
            else
              DeskTabs(
                values: tabs,
                selected: section,
                onSelected: c.changeSection,
              ),
            LayoutBuilder(
              builder: (ctx, box) {
                final size = width == 0 ? box.maxWidth : width.toDouble();
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: size,
                    child: MediaQuery(
                      data: media.copyWith(
                        size: Size(size, media.size.height),
                        textScaler: scale == 2
                            ? const TextScaler.linear(2)
                            : media.textScaler,
                      ),
                      child: preview,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

Widget _menu<T>(
  String label,
  T current,
  Map<T, String> values,
  ValueChanged<T> select,
) => PopupMenuButton<T>(
  initialValue: current,
  tooltip: label,
  onSelected: select,
  itemBuilder: (_) => [
    for (final e in values.entries)
      CheckedPopupMenuItem<T>(
        checked: e.key == current,
        value: e.key,
        child: Text(e.value),
      ),
  ],
  child: ConstrainedBox(
    constraints: const BoxConstraints(minHeight: Desk.target),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: Text('$label · ${values[current]}')),
        const Icon(Icons.expand_more, size: Desk.icon),
      ],
    ),
  ),
);

Widget _heading(BuildContext context, String text) =>
    Semantics(header: true, child: Text(text, style: context.type.titleMedium));
Widget _column(List<Widget> children) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  spacing: Desk.group,
  children: children,
);

Widget _foundations(BuildContext context, String language) {
  final t = context.t;
  final colors = context.colors;
  final type = context.type;
  final day = DateTime.utc(2026, 10, 24, 14, 30).toLocal();
  final time = DateFormat.yMMMd(language).add_jm().format(day);
  return _column([
    _heading(context, t('Palette', 'Palette')),
    DeskGroup([
      for (final entry in [
        (t('Principal', 'Primary'), colors.primary, colors.onPrimary),
        (t('Fond', 'Canvas'), colors.surface, colors.onSurface),
        (t('Surface', 'Surface'), colors.surfaceContainer, colors.onSurface),
        (t('Premier plan', 'Foreground'), colors.onSurface, colors.surface),
      ])
        ColoredBox(
          color: entry.$2,
          child: Padding(
            padding: const EdgeInsets.all(Desk.group),
            child: Text(entry.$1, style: TextStyle(color: entry.$3)),
          ),
        ),
    ]),
    DeskGroup([
      DeskStatus(t('Réussi', 'Success'), tone: DeskTone.success),
      DeskStatus(t('Attention', 'Warning'), tone: DeskTone.warning),
      DeskStatus(t('Erreur', 'Error'), tone: DeskTone.danger),
      DeskStatus(t('Prêt', 'Ready'), tone: DeskTone.info),
    ]),
    Text(
      t('Titre de page · Poppins', 'Page title · Poppins'),
      style: type.headlineLarge,
    ),
    _heading(context, t('Section · Poppins', 'Section · Poppins')),
    Text(t('Identité · Inter', 'Identity · Inter'), style: type.titleSmall),
    Text(t('Corps du texte · Inter', 'Body · Inter'), style: type.bodyMedium),
    Text(t('Métadonnées · Inter', 'Metadata · Inter'), style: type.bodySmall),
    DeskGroup([
      for (final gap in [
        Desk.micro,
        Desk.related,
        Desk.inset,
        Desk.group,
        Desk.section,
        Desk.generous,
      ])
        Column(
          children: [
            ColoredBox(
              color: colors.primary,
              child: SizedBox.square(dimension: gap),
            ),
            Text('${gap.toInt()} px'),
          ],
        ),
    ]),
    const Divider(),
    _heading(context, t('Valeurs', 'Values')),
    DeskGroup([
      Text(
        NumberFormat.simpleCurrency(
          locale: language,
          name: 'XOF',
          decimalDigits: 0,
        ).format(0),
      ),
      Text(t('Non', 'No')),
      Text(t('Non renseigné', 'Not provided')),
      Text(t('Indisponible', 'Unavailable')),
      Text('$time · ${day.timeZoneName}'),
    ]),
    ExpansionTile(
      title: Text(t('Texte complet', 'Full text')),
      children: [
        SelectableText(
          t(
            'Benjamin Alexandre de la Fontaine-Montgomery, élève de sixième.',
            'Benjamin Alexandre de la Fontaine-Montgomery, sixth-grade student.',
          ),
        ),
      ],
    ),
    ExpansionTile(
      title: Text(t('Référence technique', 'Technical reference')),
      children: const [SelectableText('fixture:reference-only')],
    ),
  ]);
}

Widget _readStates(BuildContext context, DesignSpecimensController c) {
  final t = context.t;
  final state = c.state;
  final labels = {
    ReadSample.ready: t('Prêt', 'Ready'),
    ReadSample.loading: t('Chargement', 'Loading'),
    ReadSample.refreshing: t('Actualisation', 'Refreshing'),
    ReadSample.more: t('Suite', 'Loading more'),
    ReadSample.empty: t('Vide', 'Empty'),
    ReadSample.noMatch: t('Aucun résultat', 'No matches'),
    ReadSample.denied: t('Accès refusé', 'Access denied'),
    ReadSample.unavailable: t('Indisponible', 'Unavailable'),
    ReadSample.error: t('Échec', 'Error'),
  };
  final message = switch (state) {
    ReadSample.empty => t('Aucun élève inscrit.', 'No students enrolled.'),
    ReadSample.noMatch => t(
      'Modifiez les filtres.',
      'Try changing the filters.',
    ),
    ReadSample.denied => t(
      'Demandez l’accès à votre établissement.',
      'Ask your school for access.',
    ),
    ReadSample.unavailable => t(
      'Ce dossier est indisponible.',
      'This record is unavailable.',
    ),
    ReadSample.error => t(
      'Impossible de lire les données.',
      'Could not load the data.',
    ),
    _ => null,
  };
  return _column([
    DeskGroup([_menu(t('État', 'State'), state, labels, c.changeState)]),
    if (state == ReadSample.loading || state == ReadSample.refreshing)
      const LinearProgressIndicator(),
    if (state != ReadSample.loading)
      Semantics(
        liveRegion: true,
        child: Text(message ?? 'Aminata Mariam Koné-Diabaté · 6e A'),
      ),
    if (state == ReadSample.more) const LinearProgressIndicator(),
    if (state == ReadSample.error)
      DeskGroup([
        OutlinedButton(
          onPressed: c.retry,
          child: Text(t('Réessayer', 'Retry')),
        ),
      ]),
    const Divider(),
    Text(
      t(
        'Enregistrement réussi. Actualisez pour voir les modifications.',
        'Saved. Refresh to see your changes.',
      ),
    ),
    Text(
      t(
        'Certains dossiers sont indisponibles.',
        'Some records are unavailable.',
      ),
    ),
  ]);
}

Widget _brand() => _column([
  for (final white in [false, true])
    ColoredBox(
      color: white
          ? edayaWebTheme(compact: true, dark: false).colorScheme.primary
          : edayaWebTheme(compact: true, dark: false).colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(Desk.group),
        child: DeskGroup([
          for (final variant in EdayaLogoVariant.values)
            EdayaBrandLogo(variant: variant, white: white),
        ]),
      ),
    ),
]);

Widget _coverage(BuildContext context) {
  final t = context.t;
  return _column([
    _heading(context, t('Vérifications complémentaires', 'Additional checks')),
    Text(
      t(
        'Vérifiez les comptes et les autorisations dans les parcours authentifiés.',
        'Review accounts and permissions in authenticated journeys.',
      ),
    ),
    Text(
      t(
        'Vérifiez les calendriers, les graphiques, les documents et les grilles sur leurs pages.',
        'Review calendars, charts, documents and grids on their own pages.',
      ),
    ),
    _heading(context, t('Accessibilité', 'Accessibility')),
    Text(
      t(
        'Testez le clavier, le retour du focus, le lecteur d’écran et le texte à 200 %.',
        'Test keyboard navigation, focus return, screen readers and 200% text.',
      ),
    ),
  ]);
}
