class BuyerOrderItem {
  final String productId;
  final String name;
  final int quantity;
  final int unitPrice;
  final int baseUnitPrice;
  final int customizationPrice;
  final Map<String, List<String>> customizations;
  final String image;

  const BuyerOrderItem({
    required this.productId,
    required this.name,
    required this.quantity,
    required this.unitPrice,
    this.baseUnitPrice = 0,
    this.customizationPrice = 0,
    this.customizations = const {},
    this.image = '',
  });

  int get total => quantity * unitPrice;
}

class BuyerOrder {
  final String id;
  final DateTime createdAt;
  final DateTime? updatedAt;
  final DateTime? deliveredAt;
  final String status;

  /// What the buyer paid for this order: items subtotal + platform fee.
  final int total;
  final int subtotal;
  final int platformFee;
  final List<BuyerOrderItem> items;
  final String deliveryAddress;

  /// The buyer's name as snapshotted on the order, for the invoice's
  /// "Bill To" line. Falls back to 'Customer' when missing on old orders.
  final String buyerName;
  final String? rejectionReason;
  final String? consignmentNumber;
  final String? carrierName;
  final String? trackingUrl;
  final String? lastLocation;
  final DateTime? trackingUpdatedAt;

  /// 'processing', 'refunded' or 'failed' once a paid order is rejected.
  /// 'refunded' means Razorpay accepted the refund, not that the money has
  /// reached the buyer yet; see [BuyerRefund].
  final String? refundStatus;

  /// When Razorpay accepted the refund.
  final DateTime? refundedAt;

  /// Photos of the packed item the creator uploaded at dispatch.
  final List<String> dispatchPhotos;

  /// When the order reached each fulfilment step, keyed by the normalized
  /// status (see `OrderStatus`). Older orders have none.
  final Map<String, DateTime> statusTimes;

  const BuyerOrder({
    required this.id,
    required this.createdAt,
    this.updatedAt,
    this.deliveredAt,
    required this.status,
    required this.total,
    this.subtotal = 0,
    this.platformFee = 0,
    required this.items,
    required this.deliveryAddress,
    this.buyerName = 'Customer',
    this.rejectionReason,
    this.consignmentNumber,
    this.carrierName,
    this.trackingUrl,
    this.lastLocation,
    this.trackingUpdatedAt,
    this.refundStatus,
    this.refundedAt,
    this.dispatchPhotos = const [],
    this.statusTimes = const {},
  });
}

/// What the buyer is told about a refund.
///
/// Razorpay marks a refund done as soon as it sends it, but banks take 5–7
/// business days to credit it. So the buyer sees "Refund initiated" for 7
/// business days after that, then "Refunded".
class BuyerRefund {
  final String label;

  /// True once the money should have reached the buyer.
  final bool isComplete;

  const BuyerRefund._(this.label, {this.isComplete = false});

  static const businessDaysToCredit = 7;

  factory BuyerRefund.of(BuyerOrder order, {DateTime? now}) {
    switch (order.refundStatus) {
      case 'refunded':
        final sentAt = order.refundedAt ?? order.updatedAt ?? order.createdAt;
        final expected = addBusinessDays(sentAt, businessDaysToCredit);
        if (!(now ?? DateTime.now()).isBefore(expected)) {
          return const BuyerRefund._(
            'Refunded to your original payment method',
            isComplete: true,
          );
        }
        return BuyerRefund._(
          'Refund initiated — it will reach your account in 5–7 business '
          'days (by ${_shortDate(expected)})',
        );
      case 'failed':
        return const BuyerRefund._('Refund pending — our team is on it');
      default:
        return const BuyerRefund._(
          'Refund being started — it then takes 5–7 business days to reach '
          'your account',
        );
    }
  }

  /// [from] moved forward by [days] weekdays (Saturdays and Sundays skipped).
  static DateTime addBusinessDays(DateTime from, int days) {
    var date = from;
    var added = 0;
    while (added < days) {
      date = date.add(const Duration(days: 1));
      if (date.weekday != DateTime.saturday &&
          date.weekday != DateTime.sunday) {
        added++;
      }
    }
    return date;
  }

  static const _months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String _shortDate(DateTime date) =>
      '${date.day} ${_months[date.month - 1]}';
}
