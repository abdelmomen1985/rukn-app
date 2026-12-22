import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:rukn_thamin/models/customer.dart';
import 'package:rukn_thamin/models/product.dart';
import 'package:rukn_thamin/services/custom_size.dart';
import 'package:rukn_thamin/services/session.dart';
import 'package:rukn_thamin/state/cart_state.dart';
import 'package:rukn_thamin/widgets/order_review_form.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> variant(String id, double price, Map<String, String> choices) => {
      'id': id,
      'title': id,
      'calculated_price': {'calculated_amount': price},
      'options': [
        for (final e in choices.entries) {'value': e.value, 'option': {'title': e.key}},
      ],
    };

Product ring(List<Map<String, dynamic>> variants) => mapProduct({'id': 'p1', 'title': 'خاتم', 'variants': variants});

String jwt(DateTime issued, DateTime expires) {
  String part(Object o) => base64Url.encode(utf8.encode(jsonEncode(o))).replaceAll('=', '');
  return '${part({'alg': 'HS256'})}.${part({'iat': issued.millisecondsSinceEpoch ~/ 1000, 'exp': expires.millisecondsSinceEpoch ~/ 1000})}.x';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('session: expired, fresh, due for renewal, unreadable', () {
    final now = DateTime(2026, 12, 22, 12);
    DateTime ago(int hours) => now.subtract(Duration(hours: hours));
    final later = now.add(const Duration(days: 5));
    expect(sessionState(null, now), SessionState.none);
    expect(sessionState(jwt(ago(900), ago(1)), now), SessionState.expired);
    expect(sessionState(jwt(ago(3), later), now), SessionState.fresh);
    expect(sessionState(jwt(ago(25), later), now), SessionState.renewable);
    expect(sessionState('not-a-jwt', now), SessionState.renewable); // the server decides
  });

  test('custom size: accepts 1 to 40 with one decimal, in Arabic digits too', () {
    expect(parseCustomSize(' ١٨٫٥ '), '18.5');
    expect(parseCustomSize('18.0'), '18');
    expect(parseCustomSize('40'), '40');
    for (final bad in ['', '0', '41', '18.55', 'abc', '-3', '40.5']) {
      expect(parseCustomSize(bad), isNull, reason: bad);
    }
  });

  test('custom size: nearest listed size, larger on a tie, cheapest weight', () {
    final p = ring([
      variant('v16', 100, {'المقاس': 'مقاس - 16', 'الوزن': '2'}),
      variant('v18b', 140, {'المقاس': 'مقاس - 18', 'الوزن': '4'}),
      variant('v18a', 120, {'المقاس': 'مقاس - 18', 'الوزن': '3'}),
    ]);
    final option = customSizeOption(p)!;
    expect(customSizeBase(option, p.purchaseOptions, '17')!.variantId, 'v18a');
    expect(customSizeBase(option, p.purchaseOptions, '16.5')!.variantId, 'v16');
    expect(customSizeBase(option, p.purchaseOptions, '30')!.variantId, 'v18a');
  });

  test('custom size: not offered with one size, text sizes, or a colour to choose', () {
    expect(customSizeOption(ring([variant('a', 1, {'المقاس': '16'})])), isNull);
    expect(customSizeOption(ring([variant('a', 1, {'المقاس': 'صغير'}), variant('b', 1, {'المقاس': 'كبير'})])), isNull);
    expect(
      customSizeOption(ring([variant('a', 1, {'المقاس': '16', 'اللون': 'ذهبي'}), variant('b', 1, {'المقاس': '18', 'اللون': 'أبيض'})])),
      isNull,
    );
  });

  test('cart: each custom size is its own line on the real variant, and survives a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final p = ring([variant('v16', 100, {'المقاس': '16'}), variant('v18', 120, {'المقاس': '18'})]);
    final v18 = p.purchaseOptions.firstWhere((o) => o.variantId == 'v18');
    final cart = CartState();
    cart.add(p, option: v18, lang: 'ar');
    cart.add(p, option: v18, customSize: '18.5', label: 'مقاس مخصص 18.5', lang: 'ar');
    cart.add(p, option: v18, customSize: '18.5', label: 'مقاس مخصص 18.5', lang: 'ar');
    cart.add(p, option: v18, customSize: '19', label: 'مقاس مخصص 19', lang: 'ar');
    expect([for (final i in cart.items) (i.variantId, i.customSize, i.quantity)], [('v18', null, 1), ('v18', '18.5', 2), ('v18', '19', 1)]);
    final back = CartItem.fromJson(jsonDecode(jsonEncode(cart.items[1].toJson())))!;
    expect((back.customSize, back.variantId, back.optionLabel), ('18.5', 'v18', 'مقاس مخصص 18.5'));
  });

  test('unlisted products are recognised', () {
    expect(isUnlisted({'metadata': {'unlisted': 'true'}}), isTrue);
    expect(isUnlisted({'metadata': null}), isFalse);
  });

  test('order review: only a fully delivered order that was not canceled', () {
    Order order(String status, String? fulfillment) =>
        Order.fromJson({'id': 'o', 'display_id': 12, 'status': status, 'fulfillment_status': fulfillment});
    expect(canReviewOrder(order('pending', 'delivered')), isTrue);
    expect(canReviewOrder(order('pending', 'partially_delivered')), isFalse);
    expect(canReviewOrder(order('canceled', 'delivered')), isFalse);
    expect(canReviewOrder(order('pending', null)), isFalse);
  });
}
