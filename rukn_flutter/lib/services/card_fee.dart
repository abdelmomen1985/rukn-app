// Card payment fee (port of rukn-site/src/lib/checkout.ts `computeCardFee` and
// rukn-site/src/lib/cardFeeDisplay.ts).
//
// The fee is never shown as its own line (operator's decision, 2026-12-12): it is folded into the
// item prices. The backend still keeps it as a separate order line «رسوم الدفع بالبطاقة» so the
// charged amount, refunds and the tax invoice stay exact — only the display spreads it.

/// The card type the customer picks for the fee (backend `card-fee-network.ts`).
const cardNetworks = ['mada', 'visa_mastercard'];

class CardFeeRate {
  const CardFeeRate({this.percent = 0, this.fixed = 0, this.max});
  final double percent;
  final double fixed;

  /// Cap in SAR (Moyasar); null = no cap.
  final double? max;
}

/// `subtotal × percent% + fixed`, in halalas, capped — formula-identical to the backend's
/// `paymob-card-fee.ts`. A one-halala mismatch breaks «المبلغ الظاهر عند التأكيد هو المبلغ النهائي».
double computeCardFee(double subtotal, CardFeeRate? rate) {
  if (!subtotal.isFinite || subtotal < 0 || rate == null) return 0;
  final percent = rate.percent.isFinite ? rate.percent.clamp(0, 100) : 0;
  final fixed = rate.fixed.isFinite && rate.fixed > 0 ? rate.fixed : 0.0;
  if (percent == 0 && fixed == 0) return 0;
  final subtotalHalalas = (subtotal * 100).round();
  final feeHalalas = (subtotalHalalas * percent / 100).round() + (fixed * 100).round();
  final max = rate.max;
  final capHalalas = max != null && max.isFinite && max > 0 ? (max * 100).round() : null;
  return (capHalalas != null && capHalalas < feeHalalas ? capHalalas : feeHalalas) / 100;
}

/// The card fee restated as the discount the direct methods get off the card price, one decimal.
double directPaymentDiscountPercent(double subtotal, double cardFee) {
  if (!(cardFee > 0) || !(subtotal >= 0)) return 0;
  return ((cardFee / (subtotal + cardFee)) * 1000).round() / 10;
}

int _halalas(num n) => (n * 100).round();

/// Shares [fee] (SAR) over [lineTotals] (SAR) in proportion; the shares sum to the fee exactly,
/// the rounding remainder going to the largest line.
List<double> shareFee(List<double> lineTotals, double fee) {
  final feeH = _halalas(fee);
  if (lineTotals.isEmpty || feeH <= 0) return [for (final _ in lineTotals) 0.0];
  final totalsH = lineTotals.map(_halalas).toList();
  final base = totalsH.fold<int>(0, (a, b) => a + (b > 0 ? b : 0));
  final shares = base > 0
      ? [for (final t in totalsH) ((t > 0 ? t : 0) * feeH) ~/ base]
      : [for (var i = 0; i < totalsH.length; i++) i == 0 ? feeH : 0];
  final remainder = feeH - shares.fold<int>(0, (a, b) => a + b);
  var largest = 0;
  for (var i = 0; i < totalsH.length; i++) {
    if (totalsH[i] > totalsH[largest]) largest = i;
  }
  shares[largest] += remainder;
  return [for (final s in shares) s / 100];
}

const cardFeeLineTitle = 'رسوم الدفع بالبطاقة';

/// Whether an order line is the backend's card-fee line.
bool isCardFeeLine({String? title, Map<String, dynamic>? metadata}) {
  final flag = metadata?['card_fee'];
  return flag == true || flag == 'true' || title == cardFeeLineTitle;
}
