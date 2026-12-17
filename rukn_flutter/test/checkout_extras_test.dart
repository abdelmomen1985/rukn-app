// Ports of rukn-site's gift / buyerCompany / buyerIdentity / cardNetworkFee / cardFeeDisplay tests.
import 'package:flutter_test/flutter_test.dart';
import 'package:rukn_thamin/models/customer.dart';
import 'package:rukn_thamin/services/buyer_details.dart';
import 'package:rukn_thamin/services/card_fee.dart';
import 'package:rukn_thamin/services/checkout_service.dart';

Map<String, dynamic> _methods(Map<String, dynamic> card) => {
      'bank_transfer': {'enabled': true},
      'cod': {'enabled': false},
      'paymob': {'available': false, 'card_fee_percent': 0, 'card_fee_fixed': 0},
      'card': card,
    };

OrderItem _line(String title, int qty, double total, [Map<String, dynamic>? metadata]) => OrderItem.fromJson({
      'id': title,
      'title': title,
      'quantity': qty,
      'unit_price': total / qty,
      'total': total,
      'metadata': ?metadata,
    });

void main() {
  group('card fee by card type (Moyasar)', () {
    final moyasar = PaymentMethods.fromJson(_methods({
      'available': true,
      'gateway': 'moyasar',
      'card_fee_percent': 2.75,
      'card_fee_fixed': 1,
      'fee_by_network': {
        'mada': {'percent': 1, 'fixed': 1},
        'visa_mastercard': {'percent': 2.75, 'fixed': 1},
      },
    }));

    test('reads the gateway and asks for the card type', () {
      expect(moyasar.gateway, 'moyasar');
      expect(moyasar.cardProviderId, 'pp_moyasar_online');
      expect(moyasar.paymobAvailable, isTrue);
      expect(moyasar.asksCardNetwork, isTrue);
    });

    test('prices the 5 SAR test product per card type, as the backend does', () {
      expect(moyasar.cardFee(5, 'mada'), 1.05);
      expect(moyasar.cardFee(5, 'visa_mastercard'), 1.14);
    });

    test('caps the fee at card_fee_max, as the backend does', () {
      final capped = PaymentMethods.fromJson(_methods({
        'available': true,
        'gateway': 'moyasar',
        'card_fee_percent': 2.75,
        'card_fee_fixed': 1,
        'card_fee_max': 200,
        'fee_by_network': {
          'mada': {'percent': 1, 'fixed': 1, 'max': 200},
          'visa_mastercard': {'percent': 2.75, 'fixed': 1, 'max': 200},
        },
      }));
      expect(capped.cardFee(10000, 'mada'), 101);
      expect(capped.cardFee(10000, 'visa_mastercard'), 200);
      expect(capped.cardFee(50000, 'mada'), 200);
    });

    test('falls back to the single rate without per-network rates (Paymob)', () {
      final paymob = PaymentMethods.fromJson(_methods({
        'available': true,
        'gateway': 'paymob',
        'card_fee_percent': 2.5,
        'card_fee_fixed': 1,
      }));
      expect(paymob.asksCardNetwork, isFalse);
      expect(paymob.gateway, 'paymob');
      expect(paymob.cardFee(100, 'mada'), paymob.cardFee(100, 'visa_mastercard'));
      expect(paymob.cardFee(100), 3.5);
    });

    test('an older backend without a card block reads paymob', () {
      final legacy = PaymentMethods.fromJson({
        'bank_transfer': {'enabled': true},
        'cod': {'enabled': true},
        'paymob': {'available': true, 'card_fee_percent': 2.5, 'card_fee_fixed': 1},
      });
      expect(legacy.gateway, 'paymob');
      expect(legacy.paymobAvailable, isTrue);
      expect(legacy.cardFee(100), 3.5);
    });

    test('direct-payment discount is taken of the card price', () {
      expect(directPaymentDiscountPercent(1000, 25), 2.4);
      expect(directPaymentDiscountPercent(1000, 0), 0);
    });
  });

  group('card fee display', () {
    test('shareFee splits in proportion and always sums to the fee', () {
      final shares = shareFee([3, 7], 10);
      expect((shares.reduce((a, b) => a + b) * 100).round(), 1000);
      expect(shares[1], greaterThan(shares[0]));
      expect(shareFee([5, 6], 0), [0, 0]);
    });

    test('foldCardFeeLines drops the fee line and spreads it over the goods', () {
      final out = foldCardFeeLines([
        _line('خاتم', 2, 200),
        _line('سلسلة', 1, 300),
        _line('رسوم الدفع بالبطاقة', 1, 14.75, {'card_fee': true}),
      ]);
      expect(out, hasLength(2));
      expect(out.any((i) => i.isCardFee), isFalse);
      expect(out.fold<double>(0, (s, i) => s + i.total), closeTo(514.75, 0.005));
      expect(out[0].unitPrice, closeTo(out[0].total / 2, 0.005));
    });

    test('recognises the fee line by title when metadata is missing', () {
      final out = foldCardFeeLines([_line('منتج', 1, 5), _line(cardFeeLineTitle, 1, 1.21)]);
      expect(out, hasLength(1));
      expect(out.single.total, 6.21);
    });

    test('leaves orders without a fee untouched', () {
      final items = [_line('منتج', 1, 5)];
      expect(identical(foldCardFeeLines(items), items), isTrue);
    });
  });

  group('buyer company', () {
    test('normalizes Arabic-Indic digits and separators', () {
      expect(normalizeDigits('١٠١٠ ١٢٣-٤٥٦'), '1010123456');
    });

    test('accepts complete details and names each bad field', () {
      expect(buyerCompanyProblems(const BuyerCompanyInput(name: 'شركة المثال', crNumber: '1010123456', vatNumber: '٣٠٠٠٠٠٠٠٠٠٠٠٠٠٣')), isEmpty);
      expect(
        buyerCompanyProblems(const BuyerCompanyInput(name: ' ', crNumber: '123', vatNumber: '100000000000001')),
        ['name', 'crNumber', 'vatNumber'],
      );
    });

    test('writes the metadata the backend invoice reads, and nothing for an individual', () {
      expect(buyerCompanyMetadata(const BuyerCompanyInput(name: ' شركة المثال ', crNumber: '1010 123 456', vatNumber: '300000000000003')), {
        'buyer_type': 'company',
        'customer_company_name': 'شركة المثال',
        'customer_cr_number': '1010123456',
        'customer_vat_number': '300000000000003',
      });
      expect(buyerCompanyMetadata(null), isEmpty);
    });
  });

  group('buyer identity', () {
    test('accepts a National ID and an Iqama, in any digits', () {
      expect(idNumberProblem('1046838791'), isFalse);
      expect(idNumberProblem('2000000006'), isFalse);
      expect(idNumberProblem('١٠٤٦٨٣٨٧٩١'), isFalse);
      expect(idNumberProblem('۲۰۰۰۰۰۰۰۰۶'), isFalse);
      expect(buyerIdentityMetadata('104 683-8791'), {'customer_id_number': '1046838791'});
    });

    test('treats empty as not given', () {
      expect(idNumberProblem(''), isFalse);
      expect(idNumberProblem('   '), isFalse);
      expect(buyerIdentityMetadata(''), isEmpty);
      expect(buyerIdentityMetadata(null), isEmpty);
    });

    test('rejects bad shapes and a wrong check digit', () {
      expect(idNumberProblem('3046838791'), isTrue);
      expect(idNumberProblem('104683879'), isTrue);
      expect(idNumberProblem('10468387911'), isTrue);
      expect(idNumberProblem('10468abcde'), isTrue);
      expect(hasValidSaudiIdChecksum('1234567890'), isFalse);
      expect(idNumberProblem('1046838790'), isTrue);
    });
  });

  group('gift', () {
    test('validates the recipient and the message', () {
      expect(giftProblems(const GiftInput(recipientName: 'سارة', recipientPhone: '0500000000'), phoneOk: true), isEmpty);
      expect(
        giftProblems(GiftInput(recipientName: 'س', message: 'x' * 201), phoneOk: false),
        ['recipientName', 'recipientPhone', 'message'],
      );
    });

    test('metadata and read-back', () {
      final meta = giftMetadata(const GiftInput(recipientName: ' سارة ', message: ' مبروك '));
      expect(meta, {'is_gift': true, 'gift_recipient_name': 'سارة', 'gift_message': 'مبروك'});
      expect(giftMetadata(const GiftInput(recipientName: 'سارة')).containsKey('gift_message'), isFalse);
      expect(giftMetadata(null), isEmpty);
      expect(orderGiftOf(meta)?.recipientName, 'سارة');
      expect(orderGiftOf({'is_gift': 'true', 'gift_recipient_name': 'x'})?.message, '');
      expect(orderGiftOf({}), isNull);
    });

    test('a gift is never collected or kept in the vault', () {
      final form = CheckoutForm()..gift = const GiftInput(recipientName: 'سارة');
      expect(activeGift(form, const DeliveryChoice(optionId: 'o', kind: 'pickup', name: '', amount: 0)), isNull);
      expect(activeGift(form, const DeliveryChoice(optionId: 'o', kind: 'ups', name: '', amount: 0, vault: true)), isNull);
      expect(activeGift(form, const DeliveryChoice(optionId: 'o', kind: 'ups', name: '', amount: 0)), isNotNull);
    });
  });

  test('terms metadata carries the backend version', () {
    final meta = customerTermsMetadata(DateTime.utc(2026, 12, 17, 10));
    expect(meta['customer_terms_version'], 'agency-2026-11-04');
    expect(meta['customer_terms_accepted_at'], '2026-12-17T10:00:00.000Z');
    expect(meta['customer_terms_accepted_via'], 'customer');
  });
}
