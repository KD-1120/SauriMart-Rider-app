import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/l10n/l10n.dart';

void main() {
  testWidgets('the app delegates provide rider and material strings', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: riderLocalizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Builder(builder: (context) { ctx = context; return const SizedBox(); }),
    ));
    expect(ctx.l10n.shiftPlacesLeft(1), '1 place left');
    expect(ctx.l10n.shiftPlacesLeft(3), '3 places left');
    expect(MaterialLocalizations.of(ctx).okButtonLabel, isNotEmpty);
  });

  testWidgets('falls back to English without the app root', (tester) async {
    late BuildContext ctx;
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: Builder(builder: (context) { ctx = context; return const SizedBox(); })));
    expect(ctx.l10n.streakDays(4), '4-day streak');
  });
}
