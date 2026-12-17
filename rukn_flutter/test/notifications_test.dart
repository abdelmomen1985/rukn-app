import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
// Imported so the whole app — push service included — compiles under test.
// ignore: unused_import
import 'package:rukn_thamin/main.dart';
import 'package:rukn_thamin/l10n/i18n.dart';
import 'package:rukn_thamin/screens/notifications_screen.dart';
import 'package:rukn_thamin/services/push_service.dart';
import 'package:rukn_thamin/state/auth_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pump(WidgetTester tester, String lang) async {
    SharedPreferences.setMockInitialValues({'app_language': lang});
    final i18n = I18n();
    await i18n.load();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: i18n),
        ChangeNotifierProvider.value(value: AuthState()),
      ],
      child: const MaterialApp(home: NotificationsScreen()),
    ));
    await tester.pump();
  }

  test('push stays off until Firebase is configured', () {
    expect(PushService.instance.enabled, isFalse);
  });

  testWidgets('without Firebase the screen says notifications are unavailable', (tester) async {
    await pump(tester, 'ar');
    expect(find.text('الإشعارات غير متاحة'), findsOneWidget);
    await pump(tester, 'en');
    expect(find.text('Notifications are not available'), findsOneWidget);
  });
}
