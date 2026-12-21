// Strings for the checkout work package of the 2026-11 rukn-site sync, plus the 2026-12 sync
// (card type, terms acceptance, gift, company buyer, ID number). Texts copied from
// rukn-site/src/i18n/translations.ts.
// ignore_for_file: lines_longer_than_80_chars

const Map<String, String> syncCheckoutEn = {
  'deliverySmsaDesc': 'Home delivery via SMSA Express, for areas UPS does not reach.',
  'deliveryNotForAddress': 'Not available for your address',
  'upsUncoveredFallback': 'Sorry, UPS does not deliver to this address. You can choose branch pickup instead.',
  // Card
  'cardDesc': 'Pay securely by card, mada or Apple Pay. You will be taken to our payment provider and returned here.',
  'cardNetwork': 'Card type',
  'cardNetworkMada': 'mada',
  'cardNetworkVisa': 'Visa / Mastercard',
  'cardNetworkNote': 'The price depends on the card type. Please pay with the type you choose here.',
  // Terms
  'termsAgreeBefore': 'I have read and agree to the ',
  'termsLink': 'Terms & Conditions',
  'termsAgreeAfter': ', including the customer acknowledgement and mandate and the exchange, return & delivery policy.',
  'termsRequired': 'Please read and agree to the Terms & Conditions before confirming your order.',
  // Gift
  'giftTitle': 'Send this order as a gift',
  'giftIntro': "We'll deliver to the recipient's address and call their number for delivery. The invoice carries their name, and every order update still comes to your phone.",
  'giftRecipientName': "Recipient's name",
  'giftRecipientNameInvalid': "Enter the recipient's name.",
  'giftRecipientPhone': "Recipient's mobile",
  'giftRecipientPhoneHint': 'For the courier only — the recipient gets no order messages.',
  'giftRecipientPhoneInvalid': 'Enter a valid mobile number for the recipient.',
  'giftMessage': 'Gift message',
  'giftMessageHint': 'Printed on a gift card packed with the order',
  'giftMessageInvalid': 'The gift message can be up to 200 characters.',
  'giftAddressNote': "The address above is the recipient's delivery address.",
  'giftInvalid': "Complete the gift details: the recipient's name, and a message of up to 200 characters.",
  'giftNotDeliverable': "A gift is shipped to the recipient's address — it can't be collected at a branch or kept in the branch vault.",
  // Company buyer
  'companyTitle': 'Buying for a company',
  'companyIntro': 'If you are buying on behalf of a company or establishment, enter its name, commercial registration and VAT number and the order invoice will be issued to it.',
  'companyName': 'Company or establishment name',
  'companyNameInvalid': 'Enter the company or establishment name.',
  'companyCrNumber': 'Commercial registration',
  'companyCrNumberInvalid': 'The commercial registration number is 10 digits.',
  'companyVatNumber': 'VAT number',
  'companyVatNumberInvalid': 'The VAT number is 15 digits, starting and ending with 3.',
  'companyRequired': 'Please complete the company name, commercial registration and VAT number.',
  // ID number
  'idNumberLabel': 'National ID / Iqama number',
  'idNumberPlaceholder': '10 digits starting with 1 or 2',
  'idNumberHint': 'Printed on your tax invoice.',
  'idNumberInvalid': 'Enter a valid 10-digit ID starting with 1 (National ID) or 2 (Iqama) — check the digits for a typo.',
  // Orders
  'giftTo': 'Gift to',
};

const Map<String, String> syncCheckoutAr = {
  'deliverySmsaDesc': 'توصيل منزلي عبر سمسا للمناطق التي لا يصلها UPS.',
  'deliveryNotForAddress': 'غير متاح لعنوانك',
  'upsUncoveredFallback': 'عذرًا، التوصيل عبر UPS غير متاح لهذا العنوان. يمكنك اختيار الاستلام من الفرع.',
  // Card
  'cardDesc': 'ادفع بأمان بالبطاقة أو مدى أو Apple Pay. سيتم تحويلك إلى صفحة الدفع ثم إعادتك إلى هنا.',
  'cardNetwork': 'نوع البطاقة',
  'cardNetworkMada': 'مدى',
  'cardNetworkVisa': 'فيزا / ماستركارد',
  'cardNetworkNote': 'يختلف السعر بحسب نوع البطاقة، فاحرص على الدفع بالنوع الذي اخترته هنا.',
  // Terms
  'termsAgreeBefore': 'قرأت ',
  'termsLink': 'الشروط والأحكام',
  'termsAgreeAfter': ' وأوافق عليها، بما فيها «إقرار وتوكيل العميل» وسياسة الاستبدال والاسترجاع والتوصيل.',
  'termsRequired': 'يجب قراءة الشروط والأحكام والموافقة عليها قبل تأكيد الطلب.',
  // Gift
  'giftTitle': 'إرسال الطلب كهدية',
  'giftIntro': 'نوصل الطلب إلى عنوان المستلم ويتواصل الناقل مع جواله، ويظهر اسمه على الفاتورة، وتصلك أنت كل تحديثات الطلب على جوالك.',
  'giftRecipientName': 'اسم المستلم',
  'giftRecipientNameInvalid': 'أدخل اسم المستلم.',
  'giftRecipientPhone': 'جوال المستلم',
  'giftRecipientPhoneHint': 'للناقل فقط — لا تُرسل للمستلم رسائل الطلب.',
  'giftRecipientPhoneInvalid': 'أدخل رقم جوال صحيحًا للمستلم.',
  'giftMessage': 'رسالة الإهداء',
  'giftMessageHint': 'تُطبع على بطاقة إهداء مرفقة بالطلب',
  'giftMessageInvalid': 'رسالة الإهداء 200 حرف كحد أقصى.',
  'giftAddressNote': 'العنوان أعلاه هو عنوان توصيل المستلم.',
  'giftInvalid': 'أكمل بيانات الهدية: اسم المستلم، ورسالة إهداء لا تتجاوز 200 حرف.',
  'giftNotDeliverable': 'الهدية تُشحن إلى عنوان المستلم — لا يمكن استلامها من الفرع أو حفظها في خزنة الفرع.',
  // Company buyer
  'companyTitle': 'الشراء لشركة',
  'companyIntro': 'إذا كنت ممثلًا لشركة أو مؤسسة يمكنك إدراج اسمها والرقم الضريبي والسجل التجاري لتوثيقها في فاتورة الطلب.',
  'companyName': 'اسم الشركة أو المؤسسة',
  'companyNameInvalid': 'أدخل اسم الشركة أو المؤسسة.',
  'companyCrNumber': 'السجل التجاري',
  'companyCrNumberInvalid': 'رقم السجل التجاري مكوّن من 10 أرقام.',
  'companyVatNumber': 'الرقم الضريبي',
  'companyVatNumberInvalid': 'الرقم الضريبي مكوّن من 15 رقمًا ويبدأ وينتهي بالرقم 3.',
  'companyRequired': 'أكمل اسم الشركة والسجل التجاري والرقم الضريبي.',
  // ID number
  'idNumberLabel': 'رقم الهوية / الإقامة',
  'idNumberPlaceholder': '10 أرقام تبدأ بـ 1 أو 2',
  'idNumberHint': 'يظهر على الفاتورة الضريبية.',
  'idNumberInvalid': 'أدخل رقم هوية أو إقامة صحيحًا مكوّنًا من 10 أرقام ويبدأ بـ 1 (هوية وطنية) أو 2 (إقامة) — تحقق من الأرقام بحثًا عن خطأ كتابي.',
  // Orders
  'giftTo': 'هدية إلى',
};
