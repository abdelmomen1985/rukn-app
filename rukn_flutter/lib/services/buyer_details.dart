// Checkout extras ported from rukn-site: «إرسال الطلب كهدية» (gift.ts), «الشراء لشركة»
// (buyerCompany.ts), «رقم الهوية / الإقامة» (buyerIdentity.ts) and «إقرار وتوكيل العميل»
// (customerTerms.ts). Each mirrors a backend util in rukn-admin/src/utils — same metadata keys,
// same rules — so change them in all three places together.

// --- Digits ------------------------------------------------------------------

/// Arabic-Indic and Persian digits to ASCII, spaces and dashes dropped — what a phone keyboard types.
String normalizeDigits(String value) {
  final buf = StringBuffer();
  for (final rune in value.runes) {
    if (rune >= 0x0660 && rune <= 0x0669) {
      buf.write(rune - 0x0660);
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      buf.write(rune - 0x06F0);
    } else if (rune == 0x20 || rune == 0x09 || rune == 0x0A || rune == 0x0D || rune == 0x2D || rune == 0x2013) {
      // whitespace, '-' and '–' are dropped
    } else {
      buf.writeCharCode(rune);
    }
  }
  return buf.toString();
}

// --- Gift (rukn-admin/src/utils/order-gift.ts) --------------------------------

const giftRecipientNameMin = 2;
const giftRecipientNameMax = 80;
const giftMessageMax = 200;

class GiftInput {
  const GiftInput({this.recipientName = '', this.recipientPhone = '', this.message = ''});
  final String recipientName;
  final String recipientPhone;
  final String message;
}

/// Which fields are missing or malformed (`recipientName`, `recipientPhone`, `message`). Empty = ok.
/// [phoneOk] is the caller's verdict on the phone (normalised with the phone helpers).
List<String> giftProblems(GiftInput gift, {required bool phoneOk}) {
  final problems = <String>[];
  final name = gift.recipientName.trim();
  if (name.length < giftRecipientNameMin || name.length > giftRecipientNameMax) problems.add('recipientName');
  if (!phoneOk) problems.add('recipientPhone');
  if (gift.message.trim().length > giftMessageMax) problems.add('message');
  return problems;
}

/// Cart metadata for a gift; `{}` when the order is not one.
Map<String, dynamic> giftMetadata(GiftInput? gift) {
  if (gift == null) return {};
  final message = gift.message.trim();
  return {
    'is_gift': true,
    'gift_recipient_name': gift.recipientName.trim(),
    if (message.isNotEmpty) 'gift_message': message,
  };
}

/// The gift an order carries (from `order.metadata`), or null.
({String recipientName, String message})? orderGiftOf(Map<String, dynamic>? metadata) {
  final meta = metadata ?? const {};
  if (meta['is_gift'] != true && meta['is_gift'] != 'true') return null;
  return (
    recipientName: '${meta['gift_recipient_name'] ?? ''}'.trim(),
    message: '${meta['gift_message'] ?? ''}'.trim(),
  );
}

// --- Company buyer (rukn-admin/src/utils/buyer-company.ts) --------------------

const companyNameMax = 150;
final _vatNumberRe = RegExp(r'^3\d{13}3$');
final _crNumberRe = RegExp(r'^\d{10}$');

class BuyerCompanyInput {
  const BuyerCompanyInput({this.name = '', this.crNumber = '', this.vatNumber = ''});
  final String name;
  final String crNumber;
  final String vatNumber;
}

/// Which fields are missing or malformed (`name`, `crNumber`, `vatNumber`). Empty = ok.
List<String> buyerCompanyProblems(BuyerCompanyInput input) {
  final problems = <String>[];
  final name = input.name.trim();
  if (name.length < 2 || name.length > companyNameMax) problems.add('name');
  if (!_crNumberRe.hasMatch(normalizeDigits(input.crNumber))) problems.add('crNumber');
  if (!_vatNumberRe.hasMatch(normalizeDigits(input.vatNumber))) problems.add('vatNumber');
  return problems;
}

/// The cart metadata the invoice reads. Empty for an individual purchase.
Map<String, String> buyerCompanyMetadata(BuyerCompanyInput? company) {
  if (company == null) return {};
  return {
    'buyer_type': 'company',
    'customer_company_name': company.name.trim(),
    'customer_cr_number': normalizeDigits(company.crNumber),
    'customer_vat_number': normalizeDigits(company.vatNumber),
  };
}

// --- ID / Iqama (rukn-admin/src/utils/buyer-identity.ts) ----------------------

final _idNumberRe = RegExp(r'^[12]\d{9}$');

/// The official Saudi check digit (Luhn variant): odd positions doubled, minus 9 when two digits.
bool hasValidSaudiIdChecksum(String normalized) {
  if (!_idNumberRe.hasMatch(normalized)) return false;
  var sum = 0;
  for (var i = 0; i < 10; i++) {
    var digit = normalized.codeUnitAt(i) - 48;
    if (i.isEven) {
      digit *= 2;
      if (digit > 9) digit -= 9;
    }
    sum += digit;
  }
  return sum % 10 == 0;
}

/// True when the value was given but is not a valid Saudi ID number. Empty = not given.
bool idNumberProblem(String raw) {
  final normalized = normalizeDigits(raw);
  return normalized.isNotEmpty && !hasValidSaudiIdChecksum(normalized);
}

/// The cart metadata the invoice reads. Empty when no valid ID number was given.
Map<String, String> buyerIdentityMetadata(String? raw) {
  final normalized = normalizeDigits(raw ?? '');
  if (!hasValidSaudiIdChecksum(normalized)) return {};
  return {'customer_id_number': normalized};
}

// --- Customer mandate terms (rukn-admin/src/utils/customer-terms.ts) ----------

/// Bump together with the backend and the site: a cart accepted under another version is refused.
const customerTermsVersion = 'agency-2026-11-04';

/// The cart metadata recording the acceptance — the keys the backend checks.
Map<String, String> customerTermsMetadata([DateTime? acceptedAt]) => {
      'customer_terms_version': customerTermsVersion,
      'customer_terms_accepted_at': (acceptedAt ?? DateTime.now()).toUtc().toIso8601String(),
      'customer_terms_accepted_via': 'customer',
    };
