import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/api.dart';
import '../l10n/i18n.dart';
import '../core/theme.dart';
import '../models/customer.dart';
import '../state/auth_state.dart';
import 'common.dart';
import 'rating_stars.dart';

/// Whether an order can be reviewed: fully delivered, not canceled. The server checks again.
bool canReviewOrder(Order o) =>
    o.status != 'canceled' && o.fulfillmentStatus == 'delivered' && (int.tryParse(o.displayId) ?? 0) > 0;

/// «تقييم الطلب» — one review per order, published after moderation (site: ReviewOrderPage).
/// The server matches the phone used at checkout, so it is asked for and never published.
/// Pops with true once the review is received.
class OrderReviewForm extends StatefulWidget {
  const OrderReviewForm({super.key, required this.order});
  final Order order;

  @override
  State<OrderReviewForm> createState() => _OrderReviewFormState();
}

class _OrderReviewFormState extends State<OrderReviewForm> {
  final _phone = TextEditingController();
  final _name = TextEditingController();
  final _title = TextEditingController();
  final _body = TextEditingController();
  int _rating = 0;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final c = context.read<AuthState>().customer;
    final shipped = asString(widget.order.shippingAddress?['phone']);
    _phone.text = shipped.isNotEmpty ? shipped : c?.phone ?? '';
    _name.text = c?.firstName ?? '';
  }

  @override
  void dispose() {
    for (final c in [_phone, _name, _title, _body]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final i18n = context.i18nRead;
    final phone = _phone.text.trim(), name = _name.text.trim(), title = _title.text.trim(), body = _body.text.trim();
    if (_rating == 0 || phone.isEmpty || name.length < 2 || title.isEmpty || body.length < 3) {
      setState(() => _error = i18n.t('orderReviewInvalid'));
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await Api.post('/store/order-reviews', {
        'order_number': widget.order.displayId,
        'phone': phone,
        'customerName': name,
        'rating': _rating,
        'title': title,
        'body': body,
      });
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      final key = switch (e is MedusaError ? e.status : 0) {
        404 => 'orderReviewNoMatch',
        409 => 'orderReviewNotDelivered',
        429 => 'orderReviewTooMany',
        400 => 'orderReviewInvalid',
        _ => 'reviewFailed',
      };
      if (mounted) {
        setState(() {
          _sending = false;
          _error = i18n.t(key);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final i18n = context.i18n;
    Widget field(TextEditingController c, String label, {int lines = 1, int? max, TextInputType? type}) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextField(
            controller: c,
            maxLines: lines,
            maxLength: max,
            keyboardType: type,
            decoration: InputDecoration(labelText: label, counterText: ''),
          ),
        );
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${i18n.t('orderReview')} #${widget.order.displayId}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Center(child: RatingStars(rating: _rating, size: 38, onTap: (v) => setState(() => _rating = v))),
            const SizedBox(height: 14),
            field(_name, i18n.t('orderReviewName'), max: 80),
            field(_title, i18n.t('orderReviewTitle'), max: 120),
            field(_body, i18n.t('orderReviewBody'), lines: 4, max: 2000),
            field(_phone, i18n.t('orderReviewPhone'), max: 40, type: TextInputType.phone),
            Text(i18n.t('orderReviewNote'), style: const TextStyle(color: AppColors.muted, fontSize: 12, height: 1.5)),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(_error!, style: const TextStyle(color: AppColors.error)),
              ),
            const SizedBox(height: 14),
            GoldButton(label: i18n.t('submit'), loading: _sending, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
