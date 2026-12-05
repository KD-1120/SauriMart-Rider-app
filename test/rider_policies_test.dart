import 'package:flutter_test/flutter_test.dart';

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:saurimart_rider/features/policies/rider_policies.dart';
import 'package:saurimart_rider/features/policies/rider_policy_gateway.dart';
import 'package:saurimart_rider/features/home/rider_home.dart';
import 'package:saurimart_rider/services/rider_services.dart';

class FakePolicies implements PolicyGateway {
  bool accepted = false;
  bool stale = false;
  int acceptCalls = 0;
  final policy = const RiderPolicy(
    id: 'p1',
    slug: 'terms',
    version: '1',
    title: 'Rider terms',
  );
  @override
  Future<List<RiderPolicy>> list(String country) async => [policy];
  @override
  Future<RiderPolicyStatus> status() async => RiderPolicyStatus(
    blocked: false,
    requirements: [
      RiderPolicy(
        id: 'p1',
        slug: 'terms',
        version: '1',
        title: 'Rider terms',
        acceptedAt: accepted ? DateTime.utc(2026) : null,
        deadline: DateTime.utc(2027, 2, 1),
      ),
    ],
  );
  @override
  Future<RiderPolicy> version(String country, RiderPolicy policy) async =>
      RiderPolicy(
        id: stale ? 'p2' : policy.id,
        slug: policy.slug,
        version: policy.version,
        title: policy.title,
        markdown: '# Important\nRead the **terms**.\n[Unsafe](javascript:alert)\n![Image](https://example.com/a.png)\n<script>bad</script>',
      );
  @override
  Future<RiderPolicyStatus> accept(String id) async {
    acceptCalls++;
    accepted = true;
    return status();
  }
}

/// A rider who joined after policies were switched on: blocked until they
/// accept, with the deadline at their sign-up (no grace period).
class NewRiderPolicies extends FakePolicies {
  @override
  Future<RiderPolicyStatus> status() async => RiderPolicyStatus(
    blocked: !accepted,
    requirements: [
      RiderPolicy(
        id: 'p1',
        slug: 'terms',
        version: '1',
        title: 'Rider terms',
        acceptedAt: accepted ? DateTime.utc(2026, 12, 5) : null,
        deadline: DateTime.utc(2026, 12, 5),
      ),
    ],
  );
}

class _PolicySession extends RiderSession {
  String? acceptedId;
  @override
  Future<dynamic> get(String path) async => {
    'blocked': false,
    'requirements': [
      {
        'id': 'p1',
        'slug': 'terms',
        'version': '1',
        'title': 'Rider terms',
        'accepted_at': null,
        'deadline': '2027-02-01T00:00:00Z',
        'overdue': false,
      },
    ],
  };
  @override
  Future<dynamic> post(String path, Map<String, dynamic> body) async {
    acceptedId = path;
    return get('/rider/policies');
  }
}

void main() {
  test(
    'gateway uses public country and version endpoints and rider acceptance',
    () async {
      final paths = <Uri>[];
      final client = MockClient((request) async {
        paths.add(request.url);
        final item = {
          'id': 'p1',
          'slug': 'terms',
          'version': '1',
          'title': 'Rider terms',
          'markdown': '# Terms',
        };
        return http.Response(
          jsonEncode(request.url.path == '/policies' ? [item] : item),
          200,
        );
      });
      final session = _PolicySession();
      final gateway = ServerPolicyGateway(session, client: client);
      final list = await gateway.list('gh');
      final document = await gateway.version('GH', list.single);
      expect(paths.first.queryParameters, {
        'platform': 'rider',
        'country': 'GH',
      });
      expect(paths.last.path, '/policies/terms/versions/1');
      expect(document.markdown, '# Terms');
      expect((await gateway.status()).pending.single.id, 'p1');
      await gateway.accept('p1');
      expect(session.acceptedId, '/rider/policies/p1/accept');
      client.close();
    },
  );
  test('policy 403 is distinguished from other authorization errors', () {
    expect(
      isPolicyRequired(
        RiderApiException(
          'blocked',
          statusCode: 403,
          code: 'POLICY_ACCEPTANCE_REQUIRED',
        ),
      ),
      isTrue,
    );
    expect(
      isPolicyRequired(RiderApiException('forbidden', statusCode: 403)),
      isFalse,
    );
  });
  testWidgets(
    'explicit acceptance follows exact version review and refreshes status',
    (tester) async {
      final gateway = FakePolicies();
      await tester.pumpWidget(
        MaterialApp(
          home: RiderPolicies(gateway: gateway, country: 'GH'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Accept by'), findsOneWidget);
      await tester.tap(find.text('Rider terms'));
      await tester.pumpAndSettle();
      expect(find.text('Important'), findsOneWidget);
      expect(find.text('Accept policy'), findsOneWidget);
      expect(find.byType(Image), findsNothing);
      await tester.scrollUntilVisible(find.text('Accept policy'), 200);
      await tester.tap(find.text('Accept policy'));
      await tester.pumpAndSettle();
      expect(gateway.acceptCalls, 1);
      expect(find.textContaining('Accepted'), findsOneWidget);
    },
  );
  testWidgets('mismatched version cannot be accepted', (tester) async {
    final gateway = FakePolicies()..stale = true;
    await tester.pumpWidget(
      MaterialApp(
        home: RiderPolicies(gateway: gateway, country: 'GH'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rider terms'));
    await tester.pumpAndSettle();
    expect(find.text('Accept policy'), findsNothing);
    expect(
      find.textContaining('Could not load this policy version'),
      findsOneWidget,
    );
    expect(gateway.acceptCalls, 0);
  });
  testWidgets('public policy viewing never requests acceptance', (
    tester,
  ) async {
    final gateway = FakePolicies();
    await tester.pumpWidget(
      MaterialApp(
        home: RiderPolicies(
          gateway: gateway,
          country: 'GH',
          authenticated: false,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rider terms'));
    await tester.pumpAndSettle();
    expect(find.text('Accept policy'), findsNothing);
    expect(gateway.acceptCalls, 0);
  });
  testWidgets('a blocked new rider is sent from home to the policies to accept', (tester) async {
    final policies = NewRiderPolicies();
    await tester.pumpWidget(
      MaterialApp(
        home: RiderHome(policyGateway: policies, profileCountry: 'GH'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Acceptance is overdue.'), findsOneWidget);

    await tester.tap(find.text('Policies need your review'));
    await tester.pumpAndSettle();
    expect(find.byType(RiderPolicies), findsOneWidget);
  });

  testWidgets('home displays pending acceptance with deadline', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: RiderHome(policyGateway: FakePolicies(), profileCountry: 'GH'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Policies need your review'), findsOneWidget);
    expect(find.textContaining('Accept by'), findsOneWidget);
  });
}
