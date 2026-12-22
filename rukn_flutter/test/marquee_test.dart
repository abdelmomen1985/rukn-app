import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rukn_thamin/services/store_settings.dart';
import 'package:rukn_thamin/widgets/marquee.dart';

void main() {
  Future<void> pump(WidgetTester tester, TextDirection dir, {bool still = false}) => tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: Directionality(
            textDirection: dir,
            child: const Center(
              child: SizedBox(
                height: 34,
                child: Marquee(speed: 60, children: [SizedBox(width: 900, child: Text('A')), SizedBox(width: 300, child: Text('B'))]),
              ),
            ),
          ),
        ),
      ));

  double offset(WidgetTester tester) => tester.state<ScrollableState>(find.byType(Scrollable)).position.pixels;

  Future<void> run(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('moves at its speed, in the reading direction', (tester) async {
    for (final (dir, sign) in [(TextDirection.ltr, -1), (TextDirection.rtl, 1)]) {
      await tester.pumpWidget(const SizedBox());
      await pump(tester, dir);
      final before = tester.getTopLeft(find.text('A').first).dx;
      await run(tester, 1000);
      expect(tester.getTopLeft(find.text('A').first).dx - before, closeTo(60.0 * sign, 4));
    }
  });

  testWidgets('never runs out: it loops', (tester) async {
    await pump(tester, TextDirection.rtl);
    await run(tester, 60000);
    expect(offset(tester), greaterThan(3000));
    expect(find.byType(Text), findsWidgets);
  });

  testWidgets('holds under a finger and moves on after it', (tester) async {
    await pump(tester, TextDirection.ltr);
    await run(tester, 500);
    final finger = await tester.startGesture(tester.getCenter(find.byType(Marquee)));
    final held = offset(tester);
    await run(tester, 1000);
    expect(offset(tester), held);
    await finger.up();
    await run(tester, 3000);
    expect(offset(tester), greaterThan(held));
  });

  testWidgets('stays still when the phone removes animations', (tester) async {
    await pump(tester, TextDirection.ltr, still: true);
    await run(tester, 1000);
    expect(offset(tester), 0);
  });

  test('announcement texts: own language first, the other alone or only when bilingual', () {
    const both = Announcement(id: '1', textAr: 'ع', textEn: 'E');
    const arOnly = Announcement(id: '2', textAr: 'ع', textEn: '');
    const bi = AnnouncementBar(theme: 'gold', bilingual: true, items: [both]);
    const mono = AnnouncementBar(theme: 'gold', bilingual: false, items: [both]);
    expect(bi.parts(both, 'ar'), ['ع', 'E']);
    expect(bi.parts(both, 'en'), ['E', 'ع']);
    expect(mono.parts(both, 'en'), ['E']);
    expect(mono.parts(arOnly, 'en'), ['ع']);
  });
}
