import '../core/format.dart';
import '../models/product.dart';

/// «مقاس مخصص» — a size the product does not list, typed by the customer (port of rukn-site
/// `src/lib/customSize.ts`).
///
/// The line is bought as the variant of the nearest listed size (on a tie, the larger one) and
/// carries the typed size as line-item metadata `custom_size`. Staff price it by hand; the
/// customer is told the price may change. The backend checks the value again.
const customSizeMin = 1;
const customSizeMax = 40;

String _fold(String v) => toWesternDigits(v).replaceAll(RegExp('[٫,]'), '.');

/// The number inside a size label: «مقاس - 17» → 17, «كبير» → null.
double? sizeNumber(String value) {
  final m = RegExp(r'\d+(?:\.\d+)?').firstMatch(_fold(value));
  return m == null ? null : double.tryParse(m[0]!);
}

/// «18٫5» → "18.5", «18.0» → "18"; null unless a number from 1 to 40 with at most one decimal.
String? parseCustomSize(String input) {
  final text = _fold(input).trim();
  if (!RegExp(r'^\d{1,2}(?:\.\d)?$').hasMatch(text)) return null;
  final n = double.parse(text);
  if (n < customSizeMin || n > customSizeMax) return null;
  return n == n.roundToDouble() ? '${n.toInt()}' : '$n';
}

List<({PurchaseOption variant, double n})> _numeric(ProductOption option, List<PurchaseOption> variants) => [
      for (final v in variants)
        if (v.price != null && v.variantId.isNotEmpty)
          if (sizeNumber(v.choices[option.title] ?? '') case final n?) (variant: v, n: n),
    ];

/// The size option a custom size is offered on: size-only or size/weight products with two or
/// more numeric sizes on sale. Never silently chooses a colour or another option.
ProductOption? customSizeOption(Product p) {
  if (p.options.length > 2 || p.options.any((o) => o.kind == ProductOptionKind.other)) return null;
  final sizes = p.options.where((o) => o.kind == ProductOptionKind.size).toList();
  if (sizes.length != 1) return null;
  final numbers = {for (final e in _numeric(sizes.single, p.purchaseOptions)) e.n};
  return numbers.length >= 2 ? sizes.single : null;
}

/// Nearest listed size, larger on a tie; the cheapest variant when one size has several weights.
PurchaseOption? customSizeBase(ProductOption option, List<PurchaseOption> variants, String size) {
  final target = double.tryParse(size);
  if (target == null) return null;
  final entries = _numeric(option, variants)
    ..sort((a, b) {
      final d = (a.n - target).abs().compareTo((b.n - target).abs());
      if (d != 0) return d;
      final larger = b.n.compareTo(a.n);
      return larger != 0 ? larger : a.variant.price!.compareTo(b.variant.price!);
    });
  return entries.firstOrNull?.variant;
}
