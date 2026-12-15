import '../design/edaya.dart';
import 'package:edaya_shared/design.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/link.dart';

import '../routing/routes.dart';
import '../session.dart';
import 'preferences.dart';

class AdminNavigation extends StatelessWidget {
  const AdminNavigation(
    this.session,
    this.user,
    this.path, {
    super.key,
    required this.drawer,
    this.rail = false,
    this.findPage,
    this.logout,
  });
  final AdminSession session;
  final Operator user;
  final String path;
  final bool drawer;
  final bool rail;
  final VoidCallback? findPage;
  final VoidCallback? logout;

  @override
  Widget build(BuildContext context) {
    final t = session.t;
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final background = c.surfaceContainerLow;
    final foreground = c.onSurface;
    final muted = c.onSurfaceVariant;
    final accent = c.selectionFill;
    final destinations = menu.where((i) => allowed(i, user)).toList();

    Widget entry(MenuItem item) {
      final current = path == item.$1;
      final account = item.$1 == '/account';
      final color = current ? c.selectionInk : foreground;
      final label = t(item.$2, item.$3);
      return Link(
        uri: Uri.parse(item.$1),
        builder: (ctx, _) => Semantics(
          selected: current,
          child: Material(
            color: current ? accent : Colors.transparent,
            borderRadius: BorderRadius.circular(Desk.controlRadius),
            child: InkWell(
              key: ValueKey(item.$1),
              borderRadius: BorderRadius.circular(Desk.controlRadius),
              hoverColor: foreground.withValues(alpha: .08),
              focusColor: foreground.withValues(alpha: .18),
              onTap: () {
                final router = GoRouter.of(ctx);
                if (drawer) Navigator.of(ctx).pop();
                router.go(item.$1);
              },
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: rail || drawer ? Desk.target : 40,
                ),
                child: rail
                    ? Tooltip(
                        message: label,
                        child: Center(
                          child: account
                              ? CircleAvatar(
                                  radius: 14,
                                  backgroundColor: accent,
                                  child: Text(
                                    user.email.characters
                                        .take(1)
                                        .toString()
                                        .toUpperCase(),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: c.primary,
                                    ),
                                  ),
                                )
                              : Icon(
                                  item.$4,
                                  size: 20,
                                  color: current ? c.primary : muted,
                                ),
                        ),
                      )
                    : Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Desk.inset,
                          vertical: Desk.related,
                        ),
                        child: Row(
                          children: [
                            if (account)
                              ExcludeSemantics(
                                child: CircleAvatar(
                                  radius: 17,
                                  backgroundColor: color.withValues(alpha: .14),
                                  child: Text(
                                    user.email.characters
                                        .take(1)
                                        .toString()
                                        .toUpperCase(),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: color,
                                    ),
                                  ),
                                ),
                              )
                            else
                              Icon(
                                item.$4,
                                size: 18,
                                color: current ? c.primary : muted,
                              ),
                            const SizedBox(width: Desk.related),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    label,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: current
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                      color: color,
                                      height: 1.35,
                                    ),
                                  ),
                                  if (account)
                                    ExcludeSemantics(
                                      child: Tooltip(
                                        message: user.email,
                                        child: Text(
                                          user.email,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: current ? color : muted,
                                              ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            if (account)
                              Icon(Icons.chevron_right, size: 18, color: color),
                          ],
                        ),
                      ),
              ),
            ),
          ),
        ),
      );
    }

    final groups = {
      t('Workspace', 'Espace de travail'): const [
        '/',
        '/tenants',
        '/users',
        '/integrations',
        '/settings',
      ],
      t('Operations', 'Opérations'): const [
        '/support',
        '/operations',
        '/activity',
      ],
    };
    return Material(
      color: background,
      shape: Border(right: BorderSide(color: c.outlineVariant)),
      child: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                rail ? Desk.related : Desk.inset,
                Desk.inset,
                rail ? Desk.related : Desk.inset,
                0,
              ),
              sliver: SliverList.list(
                children: [
                  if (rail)
                    const EdayaBrandLogo(variant: EdayaLogoVariant.symbol)
                  else
                    Row(
                      children: [
                        const EdayaBrandLogo(),
                        Flexible(
                          child: Text(
                            'Admin',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  if (findPage != null) ...[
                    const SizedBox(height: Desk.related),
                    PageFinderButton(
                      findPage!,
                      t('Find a page', 'Trouver une page'),
                    ),
                  ],
                  for (final group in groups.entries)
                    if (destinations.any(
                      (i) => group.value.contains(i.$1),
                    )) ...[
                      if (rail)
                        const Divider(height: 24)
                      else
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            Desk.inset,
                            Desk.section,
                            Desk.inset,
                            Desk.related,
                          ),
                          child: Text(
                            group.key,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 12,
                              letterSpacing: 0,
                              fontWeight: FontWeight.w600,
                              color: muted,
                            ),
                          ),
                        ),
                      for (final i in destinations)
                        if (group.value.contains(i.$1))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 2),
                            child: entry(i),
                          ),
                    ],
                ],
              ),
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.all(rail ? 8 : 12),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    const Divider(height: 20),
                    if (logout != null)
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          ...preferences(session),
                          IconButton(
                            tooltip: t('Sign out', 'Déconnexion'),
                            onPressed: logout,
                            icon: const Icon(Icons.logout),
                          ),
                        ],
                      ),
                    entry(destinations.firstWhere((i) => i.$1 == '/account')),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> openPageFinder(
  BuildContext context,
  AdminSession session,
  Operator user,
) async {
  final t = session.t;
  final items = menu.where((i) => allowed(i, user)).toList();
  String normalize(String text) => text
      .trim()
      .toLowerCase()
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll('ô', 'o');
  Iterable<MenuItem> matching(String text) {
    final query = normalize(text);
    return items.where(
      (item) => normalize(t(item.$2, item.$3)).contains(query),
    );
  }

  var query = '';
  final path = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, update) {
        final matches = matching(query).toList();
        return Dialog(
          insetPadding: const EdgeInsets.all(16),
          alignment: const Alignment(0, -.55),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: Desk.maxForm,
              maxHeight: 528,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.all(Desk.group),
                  child: TextField(
                    autofocus: true,
                    decoration: InputDecoration(
                      isDense: false,
                      prefixIcon: const Icon(Icons.search, size: Desk.icon),
                      labelText: t('Find a page', 'Trouver une page'),
                      suffixIcon: IconButton(
                        tooltip: t('Close', 'Fermer'),
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ),
                    onChanged: (text) => update(() => query = text),
                    onSubmitted: (text) {
                      // A paste and Enter can arrive before the next layout.
                      final destination = matching(text).firstOrNull;
                      if (destination != null) {
                        Navigator.pop(ctx, destination.$1);
                      }
                    },
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 12),
                    children: [
                      if (matches.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            t('No matching pages', 'Aucune page trouvée'),
                          ),
                        ),
                      for (final i in matches)
                        ListTile(
                          minTileHeight: Desk.target,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: Desk.group,
                          ),
                          titleTextStyle: Theme.of(ctx).textTheme.bodyMedium,
                          leading: Icon(i.$4, size: Desk.icon),
                          title: Text(t(i.$2, i.$3)),
                          trailing: const Icon(Icons.arrow_forward, size: 18),
                          onTap: () => Navigator.pop(ctx, i.$1),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  if (context.mounted && path != null && identical(user, session.actor)) {
    context.go(path);
  }
}

class PageFinderButton extends StatelessWidget {
  const PageFinderButton(this.open, this.label, {super.key});
  final VoidCallback open;
  final String label;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context), c = theme.colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 184) {
          return IconButton(
            onPressed: open,
            tooltip: label,
            icon: const Icon(Icons.search),
          );
        }
        final mac = theme.platform == TargetPlatform.macOS;
        return ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: TextButton(
            onPressed: open,
            style: TextButton.styleFrom(
              foregroundColor: c.onSurfaceVariant,
              backgroundColor: c.surface,
              side: BorderSide(color: c.outlineVariant),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(Desk.controlRadius),
              ),
              padding: const EdgeInsets.symmetric(horizontal: Desk.inset),
              minimumSize: const Size(44, 34),
            ),
            child: Row(
              children: [
                const Icon(Icons.search, size: Desk.icon),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: c.onSurfaceVariant,
                    ),
                  ),
                ),
                if (MediaQuery.textScalerOf(context).scale(14) <= 17)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: c.outlineVariant),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: Text(
                        mac ? 'Cmd K' : 'Ctrl K',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
