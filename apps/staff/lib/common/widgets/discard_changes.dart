import 'package:edaya_staff/common/widgets/scoped_dialog.dart';
import 'package:edaya_staff/common/copy.dart';
import 'package:edaya_web_design/edaya.dart';
import 'package:flutter/material.dart';

Future<bool> confirmDiscard(BuildContext context) async =>
    await showStaffDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: Desk.maxForm),
        scrollable: true,
        title: Text(
          ctx.t('Abandonner les modifications ?', 'Discard changes?'),
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(ctx.t('Continuer la saisie', 'Keep editing')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(ctx.t('Abandonner', 'Discard')),
          ),
        ],
      ),
    ) ??
    false;
