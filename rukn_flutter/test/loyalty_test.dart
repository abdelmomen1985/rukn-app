import 'package:flutter_test/flutter_test.dart';
import 'package:rukn_thamin/services/loyalty_service.dart';

Map<String, dynamic> payload([Map<String, dynamic> extra = const {}]) => {
      'enabled': true,
      'member_number': 'ABC123',
      'points': 5000,
      'points_value': 50,
      'order_count': 2,
      'redemption': {'point_value_sar': 0.01, 'min_redeem_points': 100, 'max_redeem_percent': 50, 'max_redeem_sar': null, 'leftover': 'forfeit'},
      'earning': {'points_per_sar': 1, 'award_on': 'paid', 'expiry_months': 12},
      'tiers_enabled': false,
      'history': [
        {'id': 'l1', 'type': 'redeem', 'points': -200, 'created_at': '2026-12-20T10:00:00Z'},
      ],
      ...extra,
    };

LoyaltyRedemption rules({double percent = 50, double? sar, int min = 100, double value = 0.01}) =>
    LoyaltyRedemption(pointValueSar: value, minRedeemPoints: min, maxRedeemPercent: percent, maxRedeemSar: sar);

void main() {
  test('reads the server payload; no tier while tiers are off', () {
    final s = LoyaltyStatus.fromJson(payload());
    expect((s.enabled, s.points, s.pointsValue, s.expiryMonths, s.redemption.leftover), (true, 5000, 50.0, 12, 'forfeit'));
    expect(s.tiers, isNull);
    expect(s.history.single.points, -200);
    expect(s.isNew, isFalse);
  });

  test('reads tiers when the server sends them', () {
    final s = LoyaltyStatus.fromJson(payload({
      'tiers_enabled': true,
      'tier': {'id': 'silver', 'min_spend': 25000, 'name_ar': 'فضي', 'name_en': 'Silver'},
      'next_tier': {'id': 'gold', 'min_spend': 100000, 'name_ar': 'ذهبي', 'name_en': 'Gold'},
      'progress': 0.4,
      'remaining_to_next': 45000,
    }));
    expect((s.tiers!.tier.nameEn, s.tiers!.nextTier!.nameAr, s.tiers!.progress), ('Silver', 'ذهبي', 0.4));
  });

  test('redeemable points: balance, percentage cap, riyal cap, minimum', () {
    expect(rules().maxPoints(5000, 1000), 5000); // the whole balance
    expect(rules().maxPoints(5000, 60), 3000); // half of 60 SAR
    expect(rules(sar: 20).maxPoints(5000, 1000), 2000); // the riyal cap is lower
    expect(rules(min: 6000).maxPoints(5000, 1000), 0); // short of the minimum
    expect(rules().maxPoints(-50, 1000), 0);
    expect(rules(value: 0).maxPoints(5000, 1000), 0);
    expect(rules(percent: 100).maxPoints(100000, 0.29 * 100), 2900); // no floating-point loss
    expect(rules().toSar(2551), 25.51);
  });

  test('nothing is redeemable while the programme is off', () {
    expect(LoyaltyStatus.fromJson(payload({'enabled': false})).redeemable(1000), 0);
    expect(LoyaltyStatus.fromJson(payload()).redeemable(1000), 5000);
  });
}
