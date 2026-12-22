import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rukn_thamin/l10n/i18n.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  Future<String> open(Map<String, Object> saved) async {
    SharedPreferences.setMockInitialValues(saved);
    final i18n = I18n();
    await i18n.load();
    return i18n.lang;
  }

  test('opens in Arabic, even on an English phone', () async {
    binding.platformDispatcher.localesTestValue = const [Locale('en', 'GB')];
    addTearDown(binding.platformDispatcher.clearLocalesTestValue);
    expect(await open({}), 'ar');
  });

  test('keeps the language the customer picked', () async {
    expect(await open({'app_language': 'en'}), 'en');
    expect(await open({'app_language': 'ar'}), 'ar');
    expect(await open({'app_language': 'fr'}), 'ar');
  });
}
