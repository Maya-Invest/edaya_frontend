import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../l10n/l10n_extension.dart';
import 'otp_delivery_state.dart';

/// Delivery guidance and user-triggered replacements shared by login and linking.
class OtpDeliveryControls extends StatelessWidget {
  const OtpDeliveryControls({
    super.key,
    required this.state,
    required this.onResend,
    required this.onSms,
    this.onWhatsApp,
    required this.onRetry,
  });
  final VoidCallback? onWhatsApp;
  final OtpDeliveryState state;
  final VoidCallback onResend, onSms, onRetry;
  @override
  Widget build(BuildContext context) {
    state.visible =
        (ModalRoute.of(context)?.isCurrent ?? true) &&
        TickerMode.valuesOf(context).enabled;
    return LWatch(() {
      final status = state.status.value;
      if (status == null) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (state.canReveal) ...[
            Text(context.tr.testingOnly),
            OutlinedButton(
              key: const Key('auth-test-reveal'),
              onPressed: state.revealing.value ? null : () => state.reveal(),
              child: Text(context.tr.showTestCode),
            ),
            if (state.revealFailed.value) Text(context.tr.testCodeUnavailable),
          ],
          if (state.retryable.value)
            TextButton(
              key: const Key('auth-retry'),
              onPressed: state.busy() ? null : onRetry,
              child: Text(context.tr.retryRequest),
            ),
          const SizedBox(height: 12),
          if (!state.isTestAutofilled(state.input.text)) ...[
            Text(
              status.channel == 'whatsapp'
                  ? context.tr.checkWhatsApp
                  : status.channel == 'sms'
                  ? context.tr.checkSms
                  : context.tr.checkEmailCode,
            ),
            Text(context.tr.useMostRecentCode),
          ],
          if (status.delivery == 'failed') Text(context.tr.codeDeliveryFailed),
          if (status.delivery == 'uncertain')
            Text(context.tr.codeDeliveryUncertain),
          if (status.lifecycle == 'expired') Text(context.tr.codeExpired),
          if (state.remaining.value > 0)
            Text(context.tr.resendCountdown(state.remaining.value)),
          TextButton(
            key: const Key('auth-resend'),
            onPressed: state.canResend ? onResend : null,
            child: Text(context.tr.resendCodeButton),
          ),
          if (status.canWhatsApp)
            TextButton(
              onPressed: state.canWhatsApp ? onWhatsApp : null,
              child: Text(context.tr.sendByWhatsapp),
            ),
          if (status.canSms)
            TextButton(
              key: const Key('auth-sms'),
              onPressed: state.canSms ? onSms : null,
              child: Text(context.tr.sendBySms),
            ),
        ],
      );
    });
  }
}

class OtpMethodPicker extends StatelessWidget {
  const OtpMethodPicker({
    super.key,
    required this.state,
    required this.contact,
  });
  final String contact;
  final OtpDeliveryState state;
  @override
  Widget build(BuildContext context) => LWatch(() {
    final methods = state.eligibleMethods(contact);
    if (methods.length < 2) return const SizedBox.shrink();
    return DropdownButtonFormField<String>(
      decoration: InputDecoration(labelText: context.tr.otpDeliveryMethod),
      initialValue: state.selectedMethod(contact),
      items: [
        for (final method in methods)
          DropdownMenuItem(
            value: method,
            child: Text(method == 'sms' ? 'SMS' : 'WhatsApp'),
          ),
      ],
      onChanged: state.busy() ? null : state.selectPhoneMethod,
    );
  });
}
