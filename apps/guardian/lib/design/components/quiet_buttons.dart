import 'package:flutter/material.dart';

/// Tones filled buttons down where one is repeated on every row.
class QuietButtons extends StatelessWidget {
  const QuietButtons({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Theme(
      data: theme.copyWith(
        filledButtonTheme: FilledButtonThemeData(
          style: (theme.filledButtonTheme.style ?? const ButtonStyle())
              .copyWith(
                backgroundColor: WidgetStatePropertyAll(
                  scheme.primaryContainer,
                ),
                foregroundColor: WidgetStatePropertyAll(
                  scheme.onPrimaryContainer,
                ),
              ),
        ),
      ),
      child: child,
    );
  }
}
