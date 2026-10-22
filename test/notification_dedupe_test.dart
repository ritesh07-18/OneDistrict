import 'package:flutter_test/flutter_test.dart';
import 'package:onedistrict/core/services/notification_dedupe.dart';

void main() {
  group('NotificationDedupe.forOrderEvent', () {
    test('folds a notification type and an order status into one token', () {
      // The same milestone arrives twice: once as a `notifications` row
      // (ORDER_PACKED) and once as a `grocery_orders` row (PACKED).
      expect(
        NotificationDedupe.forOrderEvent(12, 'ORDER_PACKED'),
        NotificationDedupe.forOrderEvent(12, 'PACKED'),
      );
      expect(
        NotificationDedupe.forOrderEvent(12, 'ORDER_OUT_FOR_DELIVERY'),
        NotificationDedupe.forOrderEvent(12, 'OUT_FOR_DELIVERY'),
      );
      expect(
        NotificationDedupe.forOrderEvent(12, 'ORDER_ACCEPTED'),
        NotificationDedupe.forOrderEvent(12, 'STORE_ACCEPTED'),
      );
      expect(
        NotificationDedupe.forOrderEvent(12, 'ORDER_DELIVERED'),
        NotificationDedupe.forOrderEvent(12, 'DELIVERED'),
      );
    });

    test('new order events share one token', () {
      expect(
        NotificationDedupe.forOrderEvent(7, 'NEW_ORDER'),
        NotificationDedupe.forOrderEvent(7, 'ORDER_RECEIVED'),
      );
      expect(
        NotificationDedupe.forOrderEvent(7, 'NEW_ORDER'),
        'order:7:new',
      );
    });

    test('keeps different milestones of the same order apart', () {
      final keys = <String>{
        NotificationDedupe.forOrderEvent(12, 'ORDER_ACCEPTED')!,
        NotificationDedupe.forOrderEvent(12, 'ORDER_PACKED')!,
        NotificationDedupe.forOrderEvent(12, 'ORDER_DELIVERED')!,
        NotificationDedupe.forOrderEvent(12, 'ORDER_CANCELLED')!,
      };
      expect(keys.length, 4);
    });

    test('keeps different orders apart', () {
      expect(
        NotificationDedupe.forOrderEvent(12, 'ORDER_PACKED'),
        isNot(NotificationDedupe.forOrderEvent(13, 'ORDER_PACKED')),
      );
    });

    test('rejects ids that are not orders', () {
      expect(NotificationDedupe.forOrderEvent(null, 'ORDER_PACKED'), isNull);
      expect(NotificationDedupe.forOrderEvent(0, 'ORDER_PACKED'), isNull);
      expect(NotificationDedupe.forOrderEvent('abc', 'ORDER_PACKED'), isNull);
    });

    test('unknown events still collapse by their raw name', () {
      expect(
        NotificationDedupe.forOrderEvent(12, 'something_new'),
        NotificationDedupe.forOrderEvent(12, 'SOMETHING_NEW'),
      );
    });
  });

  group('NotificationDedupe.hit', () {
    test('collapses the same key inside the window', () {
      final key = NotificationDedupe.forOrderEvent(99, 'ORDER_PACKED')!;
      expect(NotificationDedupe.hit(key), isFalse);
      expect(NotificationDedupe.hit(key), isTrue);
    });

    test('different keys do not collapse', () {
      final a = NotificationDedupe.forOrderEvent(98, 'ORDER_PACKED')!;
      final b = NotificationDedupe.forOrderEvent(98, 'ORDER_DELIVERED')!;
      expect(NotificationDedupe.hit(a), isFalse);
      expect(NotificationDedupe.hit(b), isFalse);
    });
  });
}
