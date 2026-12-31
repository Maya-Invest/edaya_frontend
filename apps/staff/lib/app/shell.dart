import 'package:edaya_workbench/edaya_workbench.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../core/preferences.dart';
import '../core/scope.dart';
import '../core/session.dart';
import 'attention.dart';
import 'palette.dart';
import 'peek.dart';
import 'places.dart';
import 'school_switch.dart';
import 'way_back.dart';

/// Shows a page only to people whose rights open it.
class Gate extends StatelessWidget {
  const Gate(this.opens, {super.key, required this.child});

  final bool Function(bool Function(String permission) can) opens;
  final Widget child;

  @override
  Widget build(BuildContext context) => opens(context.can)
      ? child
      : EmptyState(
          icon: Icons.lock_outline,
          title: context.t(
            'You do not have access to this page',
            'Vous n’avez pas accès à cette page',
          ),
          detail: context.t(
            'Your rights at ${context.work.member.label} do not open it. Someone who manages access can change that.',
            'Vos droits à ${context.work.member.label} ne l’ouvrent pas. La personne qui gère les accès peut les modifier.',
          ),
          action: OutlinedButton(
            onPressed: () => context.nav.open('/dashboard'),
            child: Text(context.t('Go to Today', 'Aller à Aujourd’hui')),
          ),
        );
}

/// The same for a place that asks for more than one right.
class PlaceGate extends StatelessWidget {
  const PlaceGate(this.place, {super.key, required this.child});
  final Place place;
  final Widget child;

  @override
  Widget build(BuildContext context) => Gate((_) => place.shows(context.work), child: child);
}

/// The navy frame with the page set into it.
class Shell extends StatefulWidget {
  const Shell({super.key, required this.child});
  final Widget child;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  final _scaffold = GlobalKey<ScaffoldState>();
  final _content = FocusNode(debugLabel: 'content', skipTraversal: true);

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    return LWatch(() {
      final work = session.work;
      return session.admission.value == Admission.ready && work != null
          // Another school or year starts every page from nothing.
          ? KeyedSubtree(
              key: ValueKey((work.member.actor, work.schoolId, work.yearId)),
              child: LScope(
                configure: (scope) => scope.put(() => Attention(session)),
                child: Builder(builder: _frame),
              ),
            )
          : const Waiting();
    });
  }

  Widget _frame(BuildContext context) {
    final c = context.ed;
    final wide = MediaQuery.sizeOf(context).width >= desktopBreakpoint;
    final preferences = context.preferences;
    final session = context.session;
    final sheet = Material(
      color: c.canvas,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.only(
        topLeft: const Radius.circular(Corner.sheet),
        topRight: wide ? Radius.zero : const Radius.circular(Corner.sheet),
      ),
      child: Focus(
        focusNode: _content,
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          child: Column(
            children: [
              LWatch.select(
                () => session.switchRejected,
                (rejected) => !rejected
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                        child: Notice(
                          context.t(
                            'You can no longer open that school or year. You are still where you were.',
                            'Vous ne pouvez plus ouvrir cette école ou cette année. Vous êtes resté où vous étiez.',
                          ),
                          tone: Tone.warn,
                          live: true,
                          action: TextButton(
                            onPressed: session.dismissSwitchError,
                            child: Text(context.t('Got it', 'Compris')),
                          ),
                        ),
                      ),
              ),
              Expanded(
                child: PeekLayer(child: WayBack(child: widget.child)),
              ),
            ],
          ),
        ),
      ),
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () => showPalette(context),
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () => showPalette(context),
      },
      child: Focus(
        autofocus: true,
        skipTraversal: true,
        child: Scaffold(
          key: _scaffold,
          backgroundColor: c.frame,
          drawer: wide
              ? null
              : Drawer(
                  width: 280,
                  backgroundColor: c.frame,
                  shape: const RoundedRectangleBorder(),
                  child: SafeArea(
                    child: Sidebar(rail: false, onGo: () => _scaffold.currentState?.closeDrawer()),
                  ),
                ),
          body: SafeArea(
            bottom: false,
            child: wide
                ? Stack(
                    children: [
                      Row(
                        children: [
                          LWatch.select(
                            () => preferences.rail,
                            (rail) => AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              curve: Curves.easeOut,
                              width: rail ? 68 : 236,
                              child: ClipRect(
                                child: OverflowBox(
                                  alignment: Alignment.topLeft,
                                  minWidth: rail ? 68 : 236,
                                  maxWidth: rail ? 68 : 236,
                                  child: Sidebar(rail: rail),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(top: Gap.sm),
                              child: sheet,
                            ),
                          ),
                        ],
                      ),
                      Positioned(top: Gap.sm, left: Gap.md, child: _SkipLink(_content)),
                    ],
                  )
                : Column(
                    children: [
                      SizedBox(
                        height: 56,
                        child: Row(
                          children: [
                            const SizedBox(width: Gap.xs),
                            _FrameIcon(
                              icon: Icons.menu,
                              label: context.t('Open navigation', 'Ouvrir la navigation'),
                              onTap: () => _scaffold.currentState?.openDrawer(),
                            ),
                            const SizedBox(width: Gap.sm),
                            Expanded(
                              child: Text(
                                context.work.member.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.type.titleMedium!.copyWith(color: c.onFrame),
                              ),
                            ),
                            _FrameIcon(
                              icon: Icons.search,
                              label: context.t('Search', 'Rechercher'),
                              onTap: () => showPalette(context),
                            ),
                            const SizedBox(width: Gap.xs),
                          ],
                        ),
                      ),
                      Expanded(child: sheet),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _FrameIcon extends StatelessWidget {
  const _FrameIcon({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    style: IconButton.styleFrom(
      foregroundColor: context.ed.onFrame,
      minimumSize: const Size(44, 44),
      hoverColor: Colors.white12,
      focusColor: Colors.white24,
    ),
    onPressed: onTap,
    icon: Icon(icon, size: 22),
  );
}

class Sidebar extends StatelessWidget {
  const Sidebar({super.key, required this.rail, this.onGo});

  final bool rail;
  final VoidCallback? onGo;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final preferences = context.preferences;
    final attention = context.levit.find<Attention>();
    final mac = Theme.of(context).platform == TargetPlatform.macOS;
    final visible = Place.values.where((place) => place.shows(context.work)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(rail ? 18 : 20, 16, rail ? 18 : 12, 6),
          child: rail
              ? Image.asset(
                  'assets/brand/edaya-symbole-blanc.png',
                  width: 32,
                  height: 34,
                  semanticLabel: 'EDAYA',
                  filterQuality: FilterQuality.medium,
                )
              : Row(
                  children: [
                    Image.asset(
                      'assets/brand/edaya-horizontal-blanc.png',
                      width: 116,
                      semanticLabel: 'EDAYA',
                      filterQuality: FilterQuality.medium,
                    ),
                    const Spacer(),
                    if (onGo == null)
                      _FrameIcon(
                        icon: Icons.keyboard_double_arrow_left,
                        label: context.t('Collapse navigation', 'Réduire la navigation'),
                        onTap: () => preferences.rail = true,
                      ),
                  ],
                ),
        ),
        if (rail)
          Center(
            child: _FrameIcon(
              icon: Icons.keyboard_double_arrow_right,
              label: context.t('Expand navigation', 'Développer la navigation'),
              onTap: () => preferences.rail = false,
            ),
          ),
        SchoolSwitch(rail: rail, onGo: onGo),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: rail ? 12 : 14, vertical: Gap.xs),
          child: rail
              ? _FrameIcon(
                  icon: Icons.search,
                  label: context.t('Search', 'Rechercher'),
                  onTap: () => showPalette(context),
                )
              : Semantics(
                  button: true,
                  child: Material(
                    color: Colors.white.withValues(alpha: .08),
                    borderRadius: BorderRadius.circular(Corner.control),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(Corner.control),
                      hoverColor: Colors.white12,
                      focusColor: Colors.white24,
                      onTap: () {
                        onGo?.call();
                        showPalette(context);
                      },
                      child: SizedBox(
                        height: 38,
                        child: Row(
                          children: [
                            const SizedBox(width: 10),
                            Icon(Icons.search, size: 19, color: c.onFrameMuted),
                            const SizedBox(width: Gap.sm),
                            Expanded(
                              child: Text(
                                context.t('Find a person', 'Trouver quelqu’un'),
                                style: context.type.labelMedium!.copyWith(color: c.onFrameMuted),
                              ),
                            ),
                            ExcludeSemantics(
                              child: Text(
                                mac ? '⌘K' : 'Ctrl K',
                                style: context.type.labelSmall!.copyWith(color: c.onFrameMuted),
                              ),
                            ),
                            const SizedBox(width: 10),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
        ),
        Expanded(
          child: LWatch(() {
            final current = Place.of(context.nav.location.path);
            Section? last;
            return ListView(
              padding: const EdgeInsets.fromLTRB(10, Gap.xs, 10, Gap.lg),
              children: [
                for (final place in visible) ...[
                  if (place.section != last && (last = place.section) != Section.day)
                    rail
                        ? const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            child: Divider(height: 1, color: Colors.white24),
                          )
                        : Padding(
                            padding: const EdgeInsets.fromLTRB(12, 10, 12, 3),
                            child: Text(
                              context.t(place.section.label.$1, place.section.label.$2),
                              style: context.type.labelSmall!.copyWith(
                                color: Ed.sky,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                  _NavItem(
                    place: place,
                    rail: rail,
                    selected: current == place,
                    badge: attention.of(place),
                    onTap: () {
                      onGo?.call();
                      context.nav.visit(place.path);
                    },
                  ),
                ],
              ],
            );
          }),
        ),
        _AccountMenu(rail: rail, onGo: onGo),
      ],
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.place,
    required this.rail,
    required this.selected,
    required this.onTap,
    required this.badge,
  });

  final Place place;
  final bool rail, selected;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final label = context.t(place.label.$1, place.label.$2);
    final ink = selected ? c.onFrame : c.onFrameMuted;
    final item = Semantics(
      button: true,
      selected: selected,
      label: badge > 0 ? '$label, $badge' : label,
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        color: selected ? Colors.white.withValues(alpha: .12) : Colors.transparent,
        borderRadius: BorderRadius.circular(Corner.control),
        child: InkWell(
          borderRadius: BorderRadius.circular(Corner.control),
          hoverColor: Colors.white.withValues(alpha: .07),
          focusColor: Colors.white24,
          onTap: onTap,
          child: SizedBox(
            height: isCompact(context) ? 44 : 32,
            child: Row(
              mainAxisAlignment: rail ? MainAxisAlignment.center : MainAxisAlignment.start,
              children: [
                if (!rail) const SizedBox(width: 11),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(place.icon, size: 20, color: selected ? Ed.sky : ink),
                    if (rail && badge > 0)
                      const Positioned(
                        right: -3,
                        top: -2,
                        child: CircleAvatar(radius: 4, backgroundColor: Ed.amber),
                      ),
                  ],
                ),
                if (!rail) ...[
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.labelMedium!.copyWith(
                        color: ink,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                  if (badge > 0)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Text(
                        context.lang.number(badge),
                        style: context.type.labelSmall!.copyWith(
                          color: Ed.amber,
                          fontWeight: FontWeight.w600,
                          fontFeatures: tabular,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 1),
      child: rail ? Tooltip(message: label, excludeFromSemantics: true, child: item) : item,
    );
  }
}

class _AccountMenu extends StatelessWidget {
  const _AccountMenu({required this.rail, this.onGo});
  final bool rail;
  final VoidCallback? onGo;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final account = context.work.account;
    final name = account.name?.trim().isNotEmpty ?? false ? account.name! : account.email;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Colors.white12)),
      ),
      child: Popover(
        width: 256,
        anchor: (context, toggle, open) => Semantics(
          button: true,
          expanded: open,
          label: context.t('Account and preferences', 'Compte et préférences'),
          child: InkWell(
            borderRadius: BorderRadius.circular(Corner.control),
            hoverColor: Colors.white12,
            focusColor: Colors.white24,
            onTap: toggle,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(
                mainAxisAlignment: rail ? MainAxisAlignment.center : MainAxisAlignment.start,
                children: [
                  Avatar(label: name),
                  if (!rail) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.labelMedium!.copyWith(color: c.onFrame),
                      ),
                    ),
                    Icon(Icons.unfold_more, size: 18, color: c.onFrameMuted),
                  ],
                ],
              ),
            ),
          ),
        ),
        content: (context, close) {
          void go(String path) {
            close();
            onGo?.call();
            context.nav.visit(path);
          }

          return ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 6),
            children: [
              PopoverOption(
                autofocus: true,
                label: context.t('My account', 'Mon compte'),
                leading: const Icon(Icons.person_outline, size: 19),
                onTap: () => go('/account'),
              ),
              PopoverOption(
                label: context.t('Help and support', 'Aide et assistance'),
                leading: const Icon(Icons.help_outline, size: 19),
                onTap: () => go('/support'),
              ),
              const Divider(height: 12),
              const Padding(
                padding: EdgeInsets.fromLTRB(12, 6, 12, 6),
                child: PreferenceControls(),
              ),
              const Divider(height: 12),
              PopoverOption(
                label: context.t('Sign out', 'Se déconnecter'),
                leading: const Icon(Icons.logout, size: 19),
                onTap: () async {
                  close();
                  final session = context.session;
                  if (await context.drafts.confirmLeave(context)) await session.logout();
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Language and appearance, reused by the menu, sign-in and the account page.
class PreferenceControls extends StatelessWidget {
  const PreferenceControls({super.key});

  @override
  Widget build(BuildContext context) {
    final Preferences preferences = context.preferences;
    return LWatch(
      () => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(context.t('Language', 'Langue'), style: context.type.labelSmall),
          const SizedBox(height: 6),
          Segmented<String>(
            label: context.t('Language', 'Langue'),
            value: preferences.locale,
            expand: true,
            options: const {'fr': 'Français', 'en': 'English'},
            onChanged: (value) => preferences.locale = value,
          ),
          const SizedBox(height: Gap.md),
          Text(context.t('Appearance', 'Apparence'), style: context.type.labelSmall),
          const SizedBox(height: 6),
          Segmented<String>(
            label: context.t('Appearance', 'Apparence'),
            value: preferences.mode,
            expand: true,
            options: {
              'system': context.t('Auto', 'Auto'),
              'light': context.t('Light', 'Clair'),
              'dark': context.t('Dark', 'Sombre'),
            },
            onChanged: (value) => preferences.mode = value,
          ),
        ],
      ),
    );
  }
}

class Waiting extends StatelessWidget {
  const Waiting({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.ed.frame,
    body: Center(
      child: Semantics(
        label: context.t('Opening EDAYA', 'Ouverture d’EDAYA'),
        liveRegion: true,
        child: const Loader(size: 44, color: Ed.sky),
      ),
    ),
  );
}

/// Lets keyboard users pass the navigation. Appears only while focused.
class _SkipLink extends StatefulWidget {
  const _SkipLink(this.content);
  final FocusNode content;

  @override
  State<_SkipLink> createState() => _SkipLinkState();
}

class _SkipLinkState extends State<_SkipLink> with LevitStateMixin {
  late final _focused = own(false.lx);

  @override
  Widget build(BuildContext context) => LWatch.select(
    _focused.call,
    (focused) => IgnorePointer(
      ignoring: !focused,
      child: Opacity(
        opacity: focused ? 1 : 0,
        alwaysIncludeSemantics: true,
        child: FilledButton(
          onFocusChange: (value) => _focused.value = value,
          onPressed: () =>
              (widget.content.traversalDescendants.firstOrNull ?? widget.content).requestFocus(),
          child: Text(context.t('Skip to content', 'Aller au contenu')),
        ),
      ),
    ),
  );
}
