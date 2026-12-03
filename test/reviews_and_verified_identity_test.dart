import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/identity/rider_identity_verification.dart';
import 'package:saurimart_rider/features/reviews/rider_reviews.dart';

void main() {
  testWidgets(
    'reviews are anonymous and shown newest first, including ratings without comments',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final reviews = [
        RiderReview(rating: 3, date: DateTime(2026, 7, 2), comment: 'Earlier'),
        RiderReview(rating: 5, date: DateTime(2026, 8, 13)),
        RiderReview(rating: 4, date: DateTime(2026, 8, 4), comment: 'Recent'),
      ];
      await tester.pumpWidget(
        MaterialApp(home: RiderReviews(reviews: reviews)),
      );
      expect(find.text('4.0'), findsOneWidget);
      expect(find.text('3 reviews'), findsOneWidget);
      expect(find.text('Customer'), findsNWidgets(3));
      expect(
        tester.getTopLeft(find.text('Aug 13, 2026')).dy,
        lessThan(tester.getTopLeft(find.text('Aug 4, 2026')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Aug 4, 2026')).dy,
        lessThan(tester.getTopLeft(find.text('Jul 2, 2026')).dy),
      );
      expect(find.text('Recent'), findsOneWidget);
    },
  );

  testWidgets('verified identity shows verified data and its document action', (
    tester,
  ) async {
    var viewed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderIdentityVerification(
          verified: true,
          verifiedDetails: const VerifiedIdentityDetails(
            documentType: 'National ID',
            idNumber: 'GHA-123456789-0',
          ),
          onViewDocument: () => viewed = true,
        ),
      ),
    );
    expect(find.text('Verified'), findsWidgets);
    expect(find.text('National ID'), findsOneWidget);
    expect(find.text('•••• 89-0'), findsOneWidget);
    expect(find.text('Start Identity Verification'), findsNothing);
    await tester.ensureVisible(find.text('View'));
    await tester.tap(find.text('View'));
    expect(viewed, isTrue);
  });
}
