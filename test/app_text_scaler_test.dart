import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/main.dart';

class _NonlinearScaler extends TextScaler {
  const _NonlinearScaler();

  @override
  double scale(double fontSize) => fontSize + 8;

  @override
  double get textScaleFactor => 1.5;
}

void main() {
  test('reduces text after applying the device scaling strategy', () {
    const scaler = AppTextScaler(_NonlinearScaler());
    expect(scaler.scale(20), closeTo(26.6, 0.001));
    expect(scaler.scale(40), closeTo(45.6, 0.001));
  });

  testWidgets('app applies the smaller text scaler', (tester) async {
    await tester.pumpWidget(const RiderApp());
    final context = tester.element(find.byType(Navigator).first);
    expect(MediaQuery.textScalerOf(context).scale(20), closeTo(19, 0.001));
  });
}
