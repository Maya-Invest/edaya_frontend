import 'package:edaya_shared/passwordless.dart';
import 'package:levit_flutter/levit_flutter.dart';
import 'package:edaya_staff/services/preferences.dart';

class SettingsController extends LevitController {
  final _language = LxVar(preference('language') == 'en' ? 'en' : 'fr');
  String get language => _language.value;
  final _appearance = LxVar(switch (preference('appearance')) {
    'light' => 'light',
    'dark' => 'dark',
    _ => 'system',
  });
  String get appearance => _appearance.value;
  void setAppearance(String value) {
    _appearance.value = value;
    remember('appearance', value);
  }

  void selectLanguage(String code) {
    _language.value = code;
    AppSettingsStorage.publishLanguage(LanguagePreference.values.byName(code));
    remember('language', code);
    setDocumentLanguage(code);
  }

  @override
  void onInit() {
    super.onInit();
    selectLanguage(language);
  }
}
