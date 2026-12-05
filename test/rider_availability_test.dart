import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/availability/rider_availability.dart';

class _Gateway implements AvailabilityGateway {
  List<AvailabilityWindow> saved = const [AvailabilityWindow(1, '08:00', '12:00')];
  final booked = <String>{};
  final cancelled = <String>[];
  @override
  Future<List<AvailabilityWindow>> availability() async => saved;
  @override
  Future<List<AvailabilityWindow>> saveAvailability(List<AvailabilityWindow> w) async => saved = w;
  @override
  Future<List<RiderShift>> shifts() async => [
    RiderShift(id: 'a', startsAt: DateTime(2026, 12, 7, 9), endsAt: DateTime(2026, 12, 7, 13), seatsLeft: 2, mine: booked.contains('a'), changeable: true, area: 'Osu'),
    RiderShift(id: 'b', startsAt: DateTime(2026, 12, 8, 17), endsAt: DateTime(2026, 12, 8, 21), seatsLeft: 0, mine: false, changeable: true),
  ];
  @override
  Future<void> book(String id) async => booked.add(id);
  @override
  Future<void> cancel(String id) async { booked.remove(id); cancelled.add(id); }
}

void main() {
  testWidgets('shows availability, removes a window and saves, and books then cancels a shift', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final gateway = _Gateway();
    await tester.pumpWidget(MaterialApp(home: RiderAvailabilityScreen(gateway: gateway)));
    await tester.pumpAndSettle();

    expect(find.text('08:00–12:00'), findsOneWidget);
    tester.widget<InputChip>(find.byType(InputChip)).onDeleted!();
    await tester.pump();
    await tester.tap(find.text('Save availability'));
    await tester.pumpAndSettle();
    expect(gateway.saved, isEmpty);

    await tester.scrollUntilVisible(find.text('Full'), 200);
    expect(find.text('Mon 7/12 · 09:00–13:00'), findsOneWidget);
    expect(find.text('Osu · 2 places left'), findsOneWidget);
    await tester.tap(find.text('Book').first);
    await tester.pumpAndSettle();
    expect(gateway.booked, {'a'});
    expect(find.text('Osu · Booked'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(gateway.cancelled, ['a']);
  });
}
