import 'package:flutter/material.dart';
import 'package:levit_flutter/levit_flutter.dart';
import '../../l10n/l10n_extension.dart';
import 'login_controller.dart';

/// The login owns consent. Locale-specific work belongs to this child scope.
class TermsController extends LevitController {
  TermsController(this.login, this.locale);
  final LoginController login;
  final String locale;
  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!isClosed && !login.isClosed) login.syncTermsLocale(locale);
    });
  }

  void retry() => login.retryTerms(locale);
  void confirm(Object document, String identifier) {
    if (!isClosed &&
        !login.isClosed &&
        !login.isBusy.value &&
        !login.termsLoading.value &&
        !login.termsLoadError.value &&
        identical(login.terms.value?.document, document) &&
        login.email.value.trim().toLowerCase() == identifier) {
      login.setTermsAccepted(true);
    }
  }
}

class TermsAcceptance extends LScopedView<TermsController> {
  const TermsAcceptance({
    super.key,
    required this.controller,
    required this.locale,
  });
  final LoginController controller;
  final String locale;
  @override
  List<Object?> get args => [controller, locale];
  @override
  void onConfigureScope(LevitScope scope) {
    scope.put<TermsController>(
      () => TermsController(controller, locale == 'en' ? 'en' : 'fr'),
    );
  }

  void _readTerms(BuildContext context, TermsController review) {
    final document = controller.terms.value?.document;
    if (document == null || controller.isBusy.value) return;
    final identifier = controller.email.value.trim().toLowerCase();
    showLevitDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('auth-terms-dialog'),
        scrollable: true,
        title: Text(document.title),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (document.status == 'draft') Text(dialogContext.tr.termsDraft),
            for (final section in document.sections) ...[
              const SizedBox(height: 12),
              Semantics(
                header: true,
                child: Text(
                  section.heading,
                  style: Theme.of(dialogContext).textTheme.titleSmall,
                ),
              ),
              for (final paragraph in section.paragraphs)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(paragraph),
                ),
            ],
          ],
        ),
        actions: [
          TextButton(
            key: const Key('auth-terms-close'),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(
              MaterialLocalizations.of(dialogContext).closeButtonLabel,
            ),
          ),
          FilledButton(
            key: const Key('auth-terms-confirm'),
            onPressed: () {
              review.confirm(document, identifier);
              Navigator.of(dialogContext).pop();
            },
            child: Text(dialogContext.tr.termsConfirm),
          ),
        ],
      ),
    );
  }

  @override
  Widget buildView(BuildContext context, TermsController review) {
    if (controller.termsLoading.value) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Semantics(
          liveRegion: true,
          child: Text(context.tr.termsLoading),
        ),
      );
    }
    if (controller.termsLoadError.value) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              controller.connectionUnavailable
                  ? (locale == 'en'
                        ? 'Unable to reach the sign-in service.'
                        : 'Connexion au service impossible.')
                  : context.tr.termsUnavailable,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
          TextButton(
            onPressed: review.retry,
            child: Text(context.tr.termsRetry),
          ),
        ],
      );
    }
    final terms = controller.terms.value;
    final document = terms?.document;
    if (document == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (document.status == 'draft') Text(context.tr.termsDraft),
        TextButton(
          key: const Key('auth-terms-read'),
          onPressed: controller.isBusy.value
              ? null
              : () => _readTerms(context, review),
          child: Text(context.tr.termsRead),
        ),
        if (terms!.enforced)
          CheckboxListTile(
            key: const Key('auth-terms-accept'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(context.tr.termsAccept),
            value: controller.termsAccepted.value,
            onChanged: controller.isBusy.value
                ? null
                : (value) => controller.setTermsAccepted(value == true),
          ),
        const SizedBox(height: 16),
      ],
    );
  }
}
