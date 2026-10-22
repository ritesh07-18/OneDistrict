import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:onedistrict/core/widgets/hover_toast.dart';

void main() {
  Future<void> pumpHost(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SizedBox.shrink()),
      ),
    );
  }

  testWidgets('hover toast appears at the top, not in the bottom bar',
      (tester) async {
    await pumpHost(tester);

    HoverToast.show(
      tester.element(find.byType(Scaffold)),
      title: 'Order shipped',
      body: 'Your order #42 is on the way',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Order shipped'), findsOneWidget);
    expect(find.text('Your order #42 is on the way'), findsOneWidget);

    // Rendered in the top half of the screen (overlay), not the bottom bar.
    final toastTop = tester.getTopLeft(find.text('Order shipped')).dy;
    expect(toastTop, lessThan(tester.getSize(find.byType(Scaffold)).height / 2));
  });

  testWidgets('toast auto-dismisses after its duration', (tester) async {
    await pumpHost(tester);

    HoverToast.show(
      tester.element(find.byType(Scaffold)),
      title: 'Transient',
      duration: const Duration(seconds: 2),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Transient'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Transient'), findsNothing);
  });

  testWidgets('tap fires onTap and dismisses the toast', (tester) async {
    await pumpHost(tester);

    var opened = false;
    HoverToast.show(
      tester.element(find.byType(Scaffold)),
      title: 'New listing',
      onTap: () => opened = true,
      actionLabel: 'OPEN',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.text('New listing'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(opened, isTrue);
    expect(find.text('New listing'), findsNothing);
  });

  testWidgets('hovering pauses the auto-dismiss timer', (tester) async {
    await pumpHost(tester);

    HoverToast.show(
      tester.element(find.byType(Scaffold)),
      title: 'Hover me',
      duration: const Duration(seconds: 2),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await gesture.moveTo(tester.getCenter(find.text('Hover me')));
    await tester.pump();

    // Well past the 2s duration — the toast should still be visible.
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Hover me'), findsOneWidget);

    // Leave the toast: the timer restarts and it dismisses.
    await gesture.moveTo(Offset.zero);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Hover me'), findsNothing);
  });

  testWidgets('toasts stack, capped at three', (tester) async {
    await pumpHost(tester);
    final context = tester.element(find.byType(Scaffold));

    for (var i = 1; i <= 4; i++) {
      HoverToast.show(context, title: 'Toast $i');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Toast 4'), findsOneWidget);
    expect(find.text('Toast 3'), findsOneWidget);
    expect(find.text('Toast 2'), findsOneWidget);
    expect(find.text('Toast 1'), findsNothing);
  });

  testWidgets('action buttons run their callback and dismiss', (tester) async {
    await pumpHost(tester);

    var accepted = false;
    var rejected = false;
    HoverToast.show(
      tester.element(find.byType(Scaffold)),
      title: 'New order #42',
      body: 'Accept or reject this order',
      actions: <HoverToastAction>[
        HoverToastAction(label: 'Accept', onPressed: () => accepted = true),
        HoverToastAction(
          label: 'Reject',
          destructive: true,
          onPressed: () => rejected = true,
        ),
      ],
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Accept'), findsOneWidget);
    expect(find.text('Reject'), findsOneWidget);

    await tester.tap(find.text('Accept'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(accepted, isTrue);
    expect(rejected, isFalse);
    expect(find.text('New order #42'), findsNothing);
  });
}
