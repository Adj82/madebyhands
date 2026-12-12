import 'package:flutter_test/flutter_test.dart';
import 'package:madebyhands/features/buyer/domain/entities/buyer_order.dart';

BuyerOrder _order(String? refundStatus, {DateTime? refundedAt}) => BuyerOrder(
  id: 'o1',
  createdAt: DateTime(2026, 12, 1),
  status: 'rejected',
  total: 500,
  items: const [],
  deliveryAddress: '',
  refundStatus: refundStatus,
  refundedAt: refundedAt,
);

void main() {
  // Friday 11 Dec 2026 → 7 business days later is Tuesday 22 Dec.
  final sentFriday = DateTime(2026, 12, 11, 15);

  test('business days skip weekends', () {
    expect(
      BuyerRefund.addBusinessDays(sentFriday, 7),
      DateTime(2026, 12, 22, 15),
    );
    expect(
      BuyerRefund.addBusinessDays(DateTime(2026, 12, 14), 1),
      DateTime(2026, 12, 15),
    );
  });

  test('a sent refund shows as initiated for 7 business days', () {
    final order = _order('refunded', refundedAt: sentFriday);
    final early = BuyerRefund.of(order, now: DateTime(2026, 12, 18));
    expect(early.isComplete, isFalse);
    expect(early.label, contains('Refund initiated'));
    expect(early.label, contains('by 22 Dec'));

    final later = BuyerRefund.of(order, now: DateTime(2026, 12, 22, 16));
    expect(later.isComplete, isTrue);
    expect(later.label, 'Refunded to your original payment method');
  });

  test('pending and failed refunds are never shown as done', () {
    expect(BuyerRefund.of(_order('processing')).isComplete, isFalse);
    expect(
      BuyerRefund.of(_order(null)).label,
      contains('Refund being started'),
    );
    expect(
      BuyerRefund.of(_order('failed')).label,
      contains('our team is on it'),
    );
  });

  test('old refunds without a date fall back to when the order changed', () {
    final order = _order('refunded');
    expect(BuyerRefund.of(order, now: DateTime(2027)).isComplete, isTrue);
  });
}
