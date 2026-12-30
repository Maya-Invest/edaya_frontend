import 'package:edaya_shared/edaya_shared.dart' as edaya;
import 'package:edaya_shared/mobile_design.dart';
import 'package:flutter/material.dart';

import '../../design/components/components.dart';
import 'preference_rows.dart';

/// The preferences on their own, for links that open them directly.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final tr = edaya.AppLocalizations.of(context)!;
    return PrototypeDetailScaffold(
      fallbackRoute: '/account',
      title: tr.settingsTitle,
      body: SheetBody(
        children: [
          const PreferenceRows(),
          if (edaya.DemoAccess.of(context)?.store == null &&
              edaya.DeveloperSettingsConfig.enabled) ...[
            const SizedBox(height: 20),
            MobileSectionTitle(title: tr.developerSettings),
            const MobileCard(child: edaya.DevApiUrlSettings(compact: true)),
          ],
        ],
      ),
    );
  }
}
