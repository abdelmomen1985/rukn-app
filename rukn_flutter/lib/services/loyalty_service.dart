import 'dart:math' as math;

import '../core/api.dart';

/// «برنامج الولاء» — port of rukn-site `src/lib/loyalty.ts`.
///
/// `GET /store/loyalty` is the source of truth: points are a ledger there, earned on paid orders
/// and spent at checkout. Tiers are optional; the server sends them only while they are on.
class LoyaltyTier {
  const LoyaltyTier({required this.id, required this.minSpend, required this.nameAr, required this.nameEn});
  final String id;
  final double minSpend;
  final String nameAr;
  final String nameEn;

  factory LoyaltyTier.fromJson(Map<String, dynamic> m) {
    final id = asString(m['id']);
    final ar = asString(m['name_ar'], id);
    return LoyaltyTier(id: id, minSpend: asDouble(m['min_spend']) ?? 0, nameAr: ar, nameEn: asString(m['name_en'], ar));
  }
}

class LoyaltyTierStatus {
  const LoyaltyTierStatus({required this.tier, required this.nextTier, required this.progress, required this.remainingToNext, required this.tiers});
  final LoyaltyTier tier;
  final LoyaltyTier? nextTier;

  /// 0..1 from the current tier's threshold toward the next one.
  final double progress;
  final double remainingToNext;
  final List<LoyaltyTier> tiers;
}

/// One movement of points.
class LoyaltyEntry {
  const LoyaltyEntry({required this.id, required this.type, required this.points, this.note, this.createdAt});
  final String id;

  /// earn | reverse_earn | redeem | refund_redeem | adjust | expire | forfeit | refund_forfeit
  final String type;
  final int points;
  final String? note;
  final String? createdAt;
}

/// How points are spent, with the caps of «قواعد الاستبدال» in force today.
class LoyaltyRedemption {
  const LoyaltyRedemption({
    required this.pointValueSar,
    required this.minRedeemPoints,
    required this.maxRedeemPercent,
    this.maxRedeemSar,
    this.leftover = 'keep',
  });
  final double pointValueSar;
  final int minRedeemPoints;
  final double maxRedeemPercent;

  /// Most SAR off one order; null = only the percentage applies.
  final double? maxRedeemSar;

  /// `keep`; `forfeit` = what is left after a redemption is cancelled; `use_or_lose` = the
  /// balance is good for the next order only.
  final String leftover;

  /// The most points that may be spent on a basket. Formula-identical to the backend's
  /// `maxRedeemablePoints`, which checks again when the points are applied to the cart.
  int maxPoints(int balance, double itemsTotal) {
    if (balance <= 0 || itemsTotal <= 0 || pointValueSar <= 0) return 0;
    var cap = itemsTotal * maxRedeemPercent / 100;
    final sar = maxRedeemSar;
    if (sar != null && sar > 0) cap = math.min(cap, sar);
    final max = math.max(0, math.min(balance, (cap / pointValueSar + 1e-9).floor()));
    return max >= math.max(1, minRedeemPoints) ? max : 0;
  }

  /// The SAR value of [points], to the halala.
  double toSar(int points) => (points * pointValueSar * 100).round() / 100;
}

class LoyaltyStatus {
  const LoyaltyStatus({
    required this.enabled,
    required this.memberNumber,
    required this.memberSince,
    required this.points,
    required this.pointsValue,
    required this.expiringSoon,
    required this.lifetimeSpend,
    required this.orderCount,
    required this.qualifyingOrderCount,
    required this.redemption,
    required this.pointsPerSar,
    required this.expiryMonths,
    required this.tiers,
    required this.history,
  });

  /// The programme is on (earning and redemption). Off: balances are kept and shown.
  final bool enabled;
  final String memberNumber;
  final String? memberSince;

  /// Spendable balance; negative after a refund took back points already spent.
  final int points;
  final double pointsValue;
  final int expiringSoon;
  final double lifetimeSpend;
  final int orderCount;
  final int qualifyingOrderCount;
  final LoyaltyRedemption redemption;
  final double pointsPerSar;
  final int? expiryMonths;

  /// Null while tiers are switched off on the server.
  final LoyaltyTierStatus? tiers;
  final List<LoyaltyEntry> history;

  bool get isNew => orderCount == 0 && points == 0 && history.isEmpty;

  /// Points an order of [itemsTotal] may spend now: 0 when the programme is off, the balance is
  /// short of the minimum or nothing may be redeemed.
  int redeemable(double itemsTotal) => enabled ? redemption.maxPoints(points, itemsTotal) : 0;

  factory LoyaltyStatus.fromJson(Map<String, dynamic> m) {
    final r = asMap(m['redemption']);
    final e = asMap(m['earning']);
    final leftover = asString(r['leftover']);
    final maxSar = asDouble(r['max_redeem_sar']) ?? 0;
    final expiry = asInt(e['expiry_months']) ?? 0;
    final tier = asMap(m['tier']);
    final next = asMap(m['next_tier']);
    return LoyaltyStatus(
      enabled: m['enabled'] == true,
      memberNumber: asString(m['member_number']),
      memberSince: asStringOrNull(m['member_since']),
      points: asInt(m['points']) ?? 0,
      pointsValue: asDouble(m['points_value']) ?? 0,
      expiringSoon: asInt(m['expiring_soon']) ?? 0,
      lifetimeSpend: asDouble(m['lifetime_spend']) ?? 0,
      orderCount: asInt(m['order_count']) ?? 0,
      qualifyingOrderCount: asInt(m['qualifying_order_count']) ?? 0,
      redemption: LoyaltyRedemption(
        pointValueSar: asDouble(r['point_value_sar']) ?? 0,
        minRedeemPoints: asInt(r['min_redeem_points']) ?? 0,
        maxRedeemPercent: asDouble(r['max_redeem_percent']) ?? 0,
        maxRedeemSar: maxSar > 0 ? maxSar : null,
        leftover: leftover == 'forfeit' || leftover == 'use_or_lose' ? leftover : 'keep',
      ),
      pointsPerSar: asDouble(e['points_per_sar']) ?? 0,
      expiryMonths: expiry > 0 ? expiry : null,
      tiers: m['tiers_enabled'] == false || tier.isEmpty
          ? null
          : LoyaltyTierStatus(
              tier: LoyaltyTier.fromJson(tier),
              nextTier: next.isEmpty ? null : LoyaltyTier.fromJson(next),
              progress: (asDouble(m['progress']) ?? 0).clamp(0.0, 1.0),
              remainingToNext: asDouble(m['remaining_to_next']) ?? 0,
              tiers: [for (final t in asList(m['tiers'])) LoyaltyTier.fromJson(asMap(t))],
            ),
      history: [
        for (final row in asList(m['history']).map(asMap))
          LoyaltyEntry(
            id: asString(row['id']),
            type: asString(row['type']),
            points: asInt(row['points']) ?? 0,
            note: asStringOrNull(row['note']),
            createdAt: asStringOrNull(row['created_at']),
          ),
      ],
    );
  }
}

class LoyaltyService {
  LoyaltyService._();

  /// The signed-in customer's standing, with the latest [limit] point movements.
  static Future<LoyaltyStatus> status({int limit = 20}) async =>
      LoyaltyStatus.fromJson(asMap(asMap(await Api.get('/store/loyalty?limit=$limit'))['loyalty']));
}
