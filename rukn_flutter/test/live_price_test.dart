import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:rukn_thamin/models/product.dart';
import 'package:rukn_thamin/state/gold_ticker.dart';
import 'package:rukn_thamin/widgets/product_widgets.dart';

class _Ticker extends GoldTicker {
  double? rate;
  @override
  double? get productCatalogPrice => rate;
  void move(double to) {
    rate = to;
    notifyListeners();
  }
}

void main() {
  testWidgets('a product loaded before the first gold price still follows it', (tester) async {
    final ticker = _Ticker();
    final product = mapProduct({
      'id': 'p1',
      'title': 'خاتم',
      'variants': [
        {'id': 'v1', 'title': 'v1', 'calculated_price': {'calculated_amount': 1000}},
      ],
    });
    late double shown;
    await tester.pumpWidget(ChangeNotifierProvider<GoldTicker>.value(
      value: ticker,
      child: Builder(builder: (context) {
        shown = livePrice(context, product);
        return const SizedBox();
      }),
    ));
    expect(shown, 1000); // no rate yet
    ticker.move(400);
    await tester.pump();
    expect(shown, 1000); // the first rate is the anchor
    ticker.move(440);
    await tester.pump();
    expect(shown, 1100);
  });
}
