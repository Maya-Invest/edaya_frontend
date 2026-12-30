import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:levit_flutter/levit_flutter.dart';

import '../core/browser.dart' as browser;
import '../core/labels.dart';
import '../core/scope.dart';
import '../core/session.dart';
import '../ui/controls.dart';
import '../ui/crest.dart';
import '../ui/lang.dart';
import '../ui/theme.dart';
import 'destinations.dart';
import 'palette.dart';

/// Shows a page only to operators whose permissions open it.
class Gate extends StatelessWidget {
  const Gate(this.place, {super.key, required this.child});

  final Destination place;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    return LWatch.select(
      () => place.permissions.isEmpty || session.canAny(place.permissions),
      (allowed) => allowed
          ? child
          : EmptyState(
              icon: Icons.lock_outline,
              title: context.t(
                'You do not have access to this page',
                'Vous n’avez pas accès à cette page',
              ),
              detail: context.t(
                'An operator who manages access can give you the permission.',
                'Un opérateur qui gère les accès peut vous accorder l’autorisation.',
              ),
            ),
    );
  }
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
    return LWatch(
      () => switch (session.admission.value) {
        Admission.ready => _frame(context),
        Admission.loading || Admission.anonymous => const _Waiting(),
        final other => _Refused(restricted: other == Admission.restricted),
      },
    );
  }

  Widget _frame(BuildContext context) {
    final c = context.ed;
    final wide = MediaQuery.sizeOf(context).width >= desktopBreakpoint;
    final preferences = context.preferences;
    final sheet = Material(
      color: c.canvas,
      clipBehavior: Clip.antiAlias,
      borderRadius: BorderRadius.only(
        topLeft: const Radius.circular(Corner.sheet),
        topRight: wide ? Radius.zero : const Radius.circular(Corner.sheet),
      ),
      child: Focus(
        focusNode: _content,
        child: Semantics(container: true, explicitChildNodes: true, child: widget.child),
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
                  width: 272,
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
                            Image.asset(
                              'assets/brand/edaya-horizontal-blanc.png',
                              width: 128,
                              height: 32,
                              fit: BoxFit.contain,
                              semanticLabel: 'EDAYA',
                              filterQuality: FilterQuality.medium,
                            ),
                            const Spacer(),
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
    final session = context.session;
    final preferences = context.preferences;
    final mac = Theme.of(context).platform == TargetPlatform.macOS;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(rail ? 18 : 20, 20, rail ? 18 : 12, 10),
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
                      width: 128,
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
                                context.t('Search', 'Rechercher'),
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
            final path = context.nav.location.path;
            final visible = Destination.values.where(
              (d) => d.permissions.isEmpty || session.canAny(d.permissions),
            );
            Section? last;
            return ListView(
              padding: const EdgeInsets.fromLTRB(10, Gap.sm, 10, Gap.lg),
              children: [
                for (final place in visible) ...[
                  if (place.section != last && (last = place.section) != Section.home)
                    rail
                        ? const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            child: Divider(height: 1, color: Colors.white24),
                          )
                        : Padding(
                            padding: const EdgeInsets.fromLTRB(12, 11, 12, 3),
                            child: Text(
                              context.copy(place.section.label, ''),
                              style: context.type.labelSmall!.copyWith(
                                color: Ed.sky,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                  _NavItem(
                    place: place,
                    rail: rail,
                    selected: path == place.path,
                    badge: _badge(context, place),
                    onTap: () {
                      onGo?.call();
                      context.nav.open(place.path);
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

  int? _badge(BuildContext context, Destination place) => switch (place) {
    Destination.cases => context.attention.of('support'),
    Destination.jobs => context.attention.of('jobs'),
    _ => null,
  };
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.place,
    required this.rail,
    required this.selected,
    required this.onTap,
    this.badge,
  });

  final Destination place;
  final bool rail, selected;
  final int? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ed;
    final label = context.copy(place.label, '');
    final ink = selected ? c.onFrame : c.onFrameMuted;
    final count = badge ?? 0;
    final item = Semantics(
      button: true,
      selected: selected,
      label: count > 0 ? '$label, $count' : label,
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
            height: isCompact(context) ? 44 : 33,
            child: Row(
              mainAxisAlignment: rail ? MainAxisAlignment.center : MainAxisAlignment.start,
              children: [
                if (!rail) const SizedBox(width: 11),
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(place.icon, size: 20, color: selected ? Ed.sky : ink),
                    if (rail && count > 0)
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
                  if (count > 0)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Text(
                        context.lang.number(count),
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
      padding: const EdgeInsets.only(bottom: 2),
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
    final session = context.session;
    final preferences = context.preferences;
    return LWatch(() {
      final email = session.operator?.email ?? '';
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
                    Avatar(label: email),
                    if (!rail) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          email,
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
          content: (context, close) => LWatch(
            () => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 6),
                PopoverOption(
                  autofocus: true,
                  label: context.t('My account', 'Mon compte'),
                  leading: const Icon(Icons.person_outline, size: 19),
                  onTap: () {
                    close();
                    onGo?.call();
                    context.nav.open('/account');
                  },
                ),
                const Divider(height: 12),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                  child: PreferenceControls(
                    preferencesOnly: true,
                    key: ValueKey(preferences.locale),
                  ),
                ),
                const Divider(height: 12),
                PopoverOption(
                  label: context.t('Sign out', 'Se déconnecter'),
                  leading: const Icon(Icons.logout, size: 19),
                  onTap: () async {
                    close();
                    final messenger = ScaffoldMessenger.of(context);
                    final failed = context.t(
                      'You are signed out here, but the server did not confirm. Sign in and out again to be sure.',
                      'Vous êtes déconnecté ici, mais le serveur n’a pas confirmé. Reconnectez-vous puis déconnectez-vous pour vous en assurer.',
                    );
                    if (!await context.drafts.confirmLeave(context)) return;
                    if (!await session.signOut()) {
                      showToast(messenger, failed, tone: Tone.warn);
                    }
                  },
                ),
                const SizedBox(height: 6),
              ],
            ),
          ),
        ),
      );
    });
  }
}

/// Language and appearance, reused by the menu, sign-in and the account page.
class PreferenceControls extends StatelessWidget {
  const PreferenceControls({super.key, this.preferencesOnly = false});
  final bool preferencesOnly;

  @override
  Widget build(BuildContext context) {
    final preferences = context.preferences;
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

class _Waiting extends StatelessWidget {
  const _Waiting();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.ed.frame,
    body: Center(
      child: Semantics(
        label: context.t('Opening EDAYA Admin', 'Ouverture d’EDAYA Admin'),
        liveRegion: true,
        child: const Loader(size: 44, color: Ed.sky),
      ),
    ),
  );
}

class _Refused extends StatelessWidget {
  const _Refused({required this.restricted});
  final bool restricted;

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    return Scaffold(
      body: EmptyState(
        icon: restricted ? Icons.lock_outline : Icons.cloud_off_outlined,
        title: restricted
            ? context.t(
                'This account cannot open EDAYA Admin',
                'Ce compte n’a pas accès à EDAYA Admin',
              )
            : context.t('EDAYA Admin could not start', 'EDAYA Admin n’a pas pu démarrer'),
        detail: restricted
            ? context.t(
                'Only platform operators have access. Sign in with another account, or ask an operator to add you.',
                'Seuls les opérateurs de la plateforme y ont accès. Connectez-vous avec un autre compte ou demandez à un opérateur de vous ajouter.',
              )
            : context.t(
                'The server did not answer. Check your connection, then try again.',
                'Le serveur n’a pas répondu. Vérifiez votre connexion, puis réessayez.',
              ),
        action: Wrap(
          alignment: WrapAlignment.center,
          spacing: Gap.sm,
          runSpacing: Gap.sm,
          children: [
            FilledButton(
              onPressed: session.restore,
              child: Text(context.t('Try again', 'Réessayer')),
            ),
            OutlinedButton(
              onPressed: () async {
                await session.signOut();
                browser.setDocumentTitle('EDAYA Admin');
              },
              child: Text(context.t('Use another account', 'Utiliser un autre compte')),
            ),
          ],
        ),
      ),
    );
  }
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
