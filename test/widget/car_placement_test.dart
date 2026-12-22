import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safedrive_ai/features/dashboard/presentation/ring_label.dart';
import 'package:safedrive_ai/shared/widgets/illustrations.dart';

void main() {
  testWidgets('the car picture is the road car, and the ring has no picture', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Column(
          children: [
            RoadCar(width: 132),
            SizedBox(
              width: 196,
              height: 196,
              child: RingLabel(
                ringSize: 196,
                stroke: 7,
                title: 'Driving',
                subtitle: 'Watch the road',
                color: Color(0xFF00FFFF),
              ),
            ),
          ],
        ),
      ),
    );
    expect(find.byKey(const ValueKey('road-car')), findsOneWidget);
    expect(tester.getSize(find.byType(RoadCar)), const Size(132, 132 * 291 / 359));
    // No picture of any kind inside the ring label.
    expect(find.descendant(of: find.byType(RingLabel), matching: find.byType(Image)), findsNothing);
  });
}
