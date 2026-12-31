import 'package:flutter/material.dart';

import '../../app/edaya_tokens.g.dart';
import '../../l10n/l10n_extension.dart';
import '../../mobile/mobile_theme.dart';
import '../settings/app_settings_models.dart';

/// The Guardian and Teacher sign-in toolbar, sized for the current text scale.
AppBar buildLoginLanguageAppBar(BuildContext context) {
  return AppBar(
    automaticallyImplyLeading: false,
    backgroundColor:
        MobileColors.maybeOf(context)?.frame ??
        Theme.of(context).scaffoldBackgroundColor,
    toolbarHeight: MediaQuery.textScalerOf(context).scale(16) + 40,
    actionsPadding: const EdgeInsets.symmetric(horizontal: EdayaTokens.spaceLg),
    actions: const [_LoginLanguagePicker()],
  );
}

class _LoginLanguagePicker extends StatelessWidget {
  const _LoginLanguagePicker();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final current = Localizations.localeOf(context).languageCode;
    return MenuAnchor(
      style: MenuStyle(
        alignment: AlignmentDirectional.bottomStart,
        minimumSize: const WidgetStatePropertyAll(Size(176, 0)),
        backgroundColor: WidgetStatePropertyAll(colors.surface),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(EdayaTokens.radiusSurface),
            side: BorderSide(color: colors.outlineVariant),
          ),
        ),
      ),
      alignmentOffset: const Offset(0, 4),
      menuChildren: [
        for (final (option, flag, label) in const [
          (LanguagePreference.en, '🇬🇧', 'English'),
          (LanguagePreference.fr, '🇫🇷', 'Français'),
        ])
          MenuItemButton(
            key: ValueKey('login-language-${option.name}'),
            onPressed: () => context.appSettings.setLanguage(option),
            leadingIcon: ExcludeSemantics(child: Text(flag)),
            trailingIcon: option.name == current
                ? Icon(Icons.check, size: 18, color: colors.primary)
                : null,
            style: ButtonStyle(
              minimumSize: const WidgetStatePropertyAll(Size(0, 48)),
              backgroundColor: option.name == current
                  ? WidgetStatePropertyAll(
                      colors.primary.withValues(alpha: 0.05),
                    )
                  : null,
            ),
            child: Semantics(
              selected: option.name == current,
              child: Text(label),
            ),
          ),
      ],
      builder: (context, controller, _) => Semantics(
        expanded: controller.isOpen,
        child: TextButton(
          key: const ValueKey('login-language'),
          onPressed: controller.isOpen ? controller.close : controller.open,
          style: TextButton.styleFrom(
            minimumSize: const Size(0, 48),
            foregroundColor: colors.onSurface,
            backgroundColor: colors.surface,
            side: BorderSide(color: colors.outlineVariant),
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(
              horizontal: EdayaTokens.spaceMd,
            ),
          ),
          child: Tooltip(
            message: context.tr.settingsLanguage,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.translate, size: 16, color: colors.onSurfaceVariant),
                const SizedBox(width: 6),
                Text(current.toUpperCase()),
                const SizedBox(width: 6),
                Icon(
                  controller.isOpen ? Icons.expand_less : Icons.expand_more,
                  size: 16,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
