import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../services/rider_services.dart';

class RiderPolicy {
  const RiderPolicy({
    required this.id,
    required this.slug,
    required this.version,
    required this.title,
    this.markdown,
    this.acceptedAt,
    this.deadline,
    this.overdue = false,
  });
  final String id, slug, version, title;
  final String? markdown;
  final DateTime? acceptedAt, deadline;
  final bool overdue;

  factory RiderPolicy.fromJson(Map<String, dynamic> json) => RiderPolicy(
    id: json['id'] as String,
    slug: json['slug'] as String,
    version: json['version'] as String,
    title: json['title'] as String,
    markdown: json['markdown'] as String?,
    acceptedAt: DateTime.tryParse('${json['accepted_at'] ?? ''}'),
    deadline: DateTime.tryParse('${json['deadline'] ?? ''}'),
    overdue: json['overdue'] == true,
  );
}

class RiderPolicyStatus {
  const RiderPolicyStatus({required this.blocked, required this.requirements});
  final bool blocked;
  final List<RiderPolicy> requirements;
  factory RiderPolicyStatus.fromJson(Map<String, dynamic> json) =>
      RiderPolicyStatus(
        blocked: json['blocked'] == true,
        requirements: (json['requirements'] as List)
            .map(
              (v) => RiderPolicy.fromJson(Map<String, dynamic>.from(v as Map)),
            )
            .toList(),
      );
  List<RiderPolicy> get pending =>
      requirements.where((p) => p.acceptedAt == null).toList();
}

abstract class PolicyGateway {
  Future<List<RiderPolicy>> list(String country);
  Future<RiderPolicy> version(String country, RiderPolicy policy);
  Future<RiderPolicyStatus> status();
  Future<RiderPolicyStatus> accept(String id);
}

class ServerPolicyGateway implements PolicyGateway {
  ServerPolicyGateway(this.session, {this.client});
  final RiderSession session;
  final http.Client? client;
  String _query(String country) => Uri(
    queryParameters: {'platform': 'rider', 'country': country.toUpperCase()},
  ).query;
  Future<dynamic> _public(String path) async {
    final uri = Uri.parse('${RiderSession.baseUrl}$path');
    final response = await (client?.get(uri) ?? http.get(uri)).timeout(
      const Duration(seconds: 15),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw riderPublicApiError(response);
    }
    return jsonDecode(response.body);
  }

  @override
  Future<List<RiderPolicy>> list(String country) async =>
      (await _public('/policies?${_query(country)}') as List)
          .map((v) => RiderPolicy.fromJson(Map<String, dynamic>.from(v as Map)))
          .toList();
  @override
  Future<RiderPolicy> version(
    String country,
    RiderPolicy policy,
  ) async => RiderPolicy.fromJson(
    Map<String, dynamic>.from(
      await _public(
        '/policies/${Uri.encodeComponent(policy.slug)}/versions/${Uri.encodeComponent(policy.version)}?${_query(country)}',
      ) as Map,
    ),
  );
  @override
  Future<RiderPolicyStatus> status() async => RiderPolicyStatus.fromJson(
    Map<String, dynamic>.from(await session.get('/rider/policies') as Map),
  );
  @override
  Future<RiderPolicyStatus> accept(String id) async =>
      RiderPolicyStatus.fromJson(
        Map<String, dynamic>.from(
          await session.post(
            '/rider/policies/${Uri.encodeComponent(id)}/accept',
            {},
          ) as Map,
        ),
      );
}

bool isPolicyRequired(Object error) =>
    error is RiderApiException &&
    error.statusCode == 403 &&
    error.code == 'POLICY_ACCEPTANCE_REQUIRED';
