/// Order status labels / timeline / action mapping for the grocery module.
class OrderStatus {
  static const awaitingPayment = 'AWAITING_PAYMENT';
  static const pending = 'PENDING_STORE_APPROVAL';
  static const waiting = 'WAITING_FOR_CUSTOMER_CONFIRMATION';
  static const accepted = 'STORE_ACCEPTED';
  static const rejected = 'STORE_REJECTED';
  static const cancelled = 'CUSTOMER_CANCELLED';
  static const preparing = 'PREPARING';
  static const packed = 'PACKED';
  static const outForDelivery = 'OUT_FOR_DELIVERY';
  static const delivered = 'DELIVERED';
  static const failed = 'DELIVERY_FAILED';

  static bool isActive(String s) => !{
        delivered,
        failed,
        rejected,
        cancelled,
      }.contains(s);

  /// Translation key fragment for a status (used as 'od_status_' + key).
  static String labelKey(String status) {
    const map = {
      awaitingPayment: 'awaiting_payment',
      pending: 'pending',
      waiting: 'waiting',
      accepted: 'accepted',
      rejected: 'rejected',
      cancelled: 'cancelled',
      preparing: 'preparing',
      packed: 'packed',
      outForDelivery: 'out_for_delivery',
      delivered: 'delivered',
      failed: 'failed',
    };
    return map[status] ?? 'unknown';
  }

  /// Ordered milestone list used to build the tracking timeline.
  /// Delivery confirmation follows three steps: accepted, out for delivery, delivered.
  static List<String> get timeline => [
        accepted,
        outForDelivery,
        delivered,
      ];

  static int stepOf(String status) {
    if (status == waiting || status == rejected || status == cancelled) return -1;
    if (status == failed) return timeline.indexOf(outForDelivery);
    final idx = timeline.indexOf(status);
    return idx < 0 ? -1 : idx;
  }

  /// Actions the customer may take given the status.
  static bool canCancel(String s) => s == awaitingPayment || s == pending || s == waiting;
  static bool canEdit(String s) => s == pending;
  static bool needsReview(String s) => s == waiting;

  /// Actions available to store staff by current status.
  static List<String> staffActions(String s) {
    switch (s) {
      case pending:
        return const ['accept', 'reject', 'add_delay'];
      case accepted:
        return const ['start_preparing', 'add_delay'];
      case preparing:
        return const ['mark_packed', 'add_delay'];
      case packed:
        return const ['out_for_delivery', 'delivery_failed', 'add_delay'];
      case outForDelivery:
        return const ['delivered', 'delivery_failed', 'add_delay'];
      case waiting:
        return const ['add_delay'];
      default:
        return const [];
    }
  }

  static String actionLabelKey(String action) {
    const map = {
      'accept': 'od_action_accept',
      'reject': 'od_action_reject',
      'start_preparing': 'od_action_start_preparing',
      'mark_packed': 'od_action_mark_packed',
      'out_for_delivery': 'od_action_out_for_delivery',
      'delivered': 'od_action_delivered',
      'delivery_failed': 'od_action_delivery_failed',
      'add_delay': 'od_action_add_delay',
    };
    return map[action] ?? action;
  }
}