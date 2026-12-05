import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;

import '../../services/rider_services.dart';
import 'delivery_job.dart';

/// The rider's position sent with a lifecycle action, so the server's
/// proximity check uses where they are now rather than the last upload.
class RiderFix {
  const RiderFix(this.lat, this.lng, {this.accuracy});
  final double lat, lng;
  final double? accuracy;

  Map<String, dynamic> toJson() => {
    'lat': lat,
    'lng': lng,
    'accuracy_m': ?accuracy,
  };
}

/// A chat message between the rider and the customer.
class CustomerChatMessage {
  const CustomerChatMessage({
    required this.id,
    required this.text,
    required this.fromRider,
    required this.sentAt,
  });

  static CustomerChatMessage? fromJson(Object? json) {
    if (json is! Map || json['id'] is! String) return null;
    final text = json['text'];
    if (text is! String || text.trim().isEmpty) return null;
    return CustomerChatMessage(
      id: json['id'] as String,
      text: text,
      fromRider:
          '${json['sender_type'] ?? json['senderType']}'.toUpperCase() ==
          'RIDER',
      sentAt:
          DateTime.tryParse('${json['sent_at'] ?? json['timestamp']}')
              ?.toLocal() ??
          DateTime.now(),
    );
  }

  final String id, text;
  final bool fromRider;
  final DateTime sentAt;
}

/// delivery-service rider lifecycle endpoints. Tests supply a fake.
abstract class DeliveryFlowGateway {
  Future<DeliveryFlowConfig> config();
  Future<DeliveryStop> load(String deliveryId);
  Future<DeliveryJob> loadJob(String deliveryId);
  Future<void> arrivedAtPickup(DeliveryStop stop);
  Future<void> confirmPickup(DeliveryJob job, DeliveryStop stop);
  Future<void> arrivedAtDropoff(DeliveryStop stop);
  Future<void> complete(DeliveryStop stop, String code, {String? photoKey});
  Future<void> fail(DeliveryStop stop, String reason, String reasonCode);
  Future<void> recordContact(DeliveryStop stop, String channel);
  Future<WaitStatus> waitStatus(DeliveryStop stop);
  Future<CodeOverride> requestOverride(
    DeliveryStop stop, {
    required String reason,
    String? note,
    required String photoKey,
  });
  Future<CodeOverride> overrideStatus(DeliveryStop stop);

  /// Uploads a proof-of-delivery photo and returns its storage key.
  Future<String> uploadPhoto(Uint8List bytes, String contentType);
  Future<List<CustomerChatMessage>> messages(DeliveryStop stop);
  Future<CustomerChatMessage> sendMessage(
    DeliveryStop stop,
    String text, {
    String? messageId,
  });

  /// The pickup → drop-off road route as (latitude, longitude) points, for the
  /// map before turn-by-turn guidance starts. Empty when unavailable.
  Future<List<(double, double)>> route(DeliveryStop stop);
}

/// Decodes a Google-encoded polyline. delivery-service returns precision 5
/// (`APP_SHAPE_PRECISION` and the Google Directions fallback).
List<(double, double)> decodePolyline(String encoded, {int precision = 5}) {
  final factor = _pow10(precision);
  final points = <(double, double)>[];
  var index = 0, lat = 0, lng = 0;
  int next() {
    var result = 0, shift = 0, byte = 0;
    do {
      if (index >= encoded.length) throw const FormatException('Truncated polyline');
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);
    return (result & 1) != 0 ? ~(result >> 1) : result >> 1;
  }

  while (index < encoded.length) {
    lat += next();
    lng += next();
    points.add((lat / factor, lng / factor));
  }
  return points;
}

double _pow10(int n) {
  var v = 1.0;
  for (var i = 0; i < n; i++) {
    v *= 10;
  }
  return v;
}

class ServerDeliveryFlowGateway implements DeliveryFlowGateway {
  ServerDeliveryFlowGateway(
    this.session, {
    this.fix = currentRiderFix,
    http.Client? uploadClient,
  }) : _upload = uploadClient;

  final RiderSession session;

  /// Current position; injectable for tests.
  final Future<RiderFix?> Function() fix;
  final http.Client? _upload;

  Future<({DeliveryJob job, DateTime confirmedAt})?> recovery() async {
    try {
      final data = await session.readDeliveryRecovery();
      if (data == null || data['stops'] is! List) return null;
      final time = DateTime.tryParse('${data['confirmed_at']}');
      final stops = (data['stops'] as List).map(DeliveryStop.fromJson).toList();
      final job = DeliveryJob(stops, batchId: data['batch_id'] as String?);
      if (time == null || job.current == null) return null;
      return (job: job, confirmedAt: time.toLocal());
    } catch (_) {
      return null;
    }
  }

  String _id(String id) => Uri.encodeComponent(id);

  /// One `Idempotency-Key` per logical action (for example "complete this
  /// stop"), kept until the server gives a definite answer. A retry after a
  /// timeout, dropped connection or 5xx reuses the key, so the server replays
  /// the first result instead of acting twice. Static so the key outlives the
  /// screen that made the request. Not persisted: after a restart the app
  /// reconciles with the server before allowing a retry.
  static final Map<String, String> _pendingKeys = {};

  @visibleForTesting
  static void resetPendingKeys() => _pendingKeys.clear();

  static bool _outcomeUncertain(Object error) =>
      error is! RiderApiException || (error.statusCode ?? 0) >= 500 ||
      error.statusCode == 408 || error.statusCode == 429;

  Future<T> _keyed<T>(
    String slot,
    Future<T> Function(Map<String, String> headers) send,
  ) async {
    final key = _pendingKeys[slot] ??= uuidV4();
    try {
      final result = await send({'Idempotency-Key': key});
      _pendingKeys.remove(slot);
      return result;
    } catch (error) {
      if (!_outcomeUncertain(error)) _pendingKeys.remove(slot);
      rethrow;
    }
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } catch (error) {
      if (error is RiderApiException && (error.statusCode ?? 0) >= 500) rethrow;
      throw DeliveryActionException.fromApi(error) ?? error;
    }
  }

  Future<Map<String, dynamic>> _withFix([
    Map<String, dynamic> body = const {},
  ]) async {
    final current = await fix();
    return {...body, ...?current?.toJson()};
  }

  @override
  Future<DeliveryFlowConfig> config() async =>
      DeliveryFlowConfig.fromJson(await session.get('/rider/delivery-config'));

  @override
  Future<DeliveryStop> load(String deliveryId) async => DeliveryStop.fromJson(
    await session.get('/rider/deliveries/${_id(deliveryId)}'),
  );

  @override
  Future<DeliveryJob> loadJob(String deliveryId) async {
    final stop = await load(deliveryId);
    if (stop.batchId == null) return _remember(DeliveryJob([stop]));
    final batch = await session.get('/rider/me/batch/active');
    final rows = batch is Map ? batch['deliveries'] : null;
    final stops = [
      if (rows is List)
        for (final row in rows) DeliveryStop.fromJson(row),
    ];
    if (stops.isEmpty || !stops.any((s) => s.id == stop.id)) {
      return _remember(DeliveryJob([stop]));
    }
    return _remember(DeliveryJob(stops, batchId: stop.batchId));
  }

  Future<DeliveryJob> _remember(DeliveryJob job) async {
    try {
      if (job.current == null) {
        await session.clearDeliveryRecovery();
      } else {
        await session.saveDeliveryRecovery({
          'confirmed_at': DateTime.now().toUtc().toIso8601String(),
          'batch_id': job.batchId,
          'stops': [for (final stop in job.stops) stop.toRecoveryJson()],
        });
      }
    } catch (_) {
      // A storage failure must not turn a successful server read into an error.
    }
    return job;
  }

  @override
  Future<void> arrivedAtPickup(DeliveryStop stop) => _guard(
    () => _keyed('arrived-pickup:${stop.id}', (headers) async {
      await session.request('POST',
        '/rider/deliveries/${_id(stop.id)}/arrived-pickup',
        body: await _withFix(), headers: headers,
      );
    }),
  );

  @override
  Future<void> confirmPickup(DeliveryJob job, DeliveryStop stop) {
    final path = job.isBatch
        ? '/rider/deliveries/batch/${_id(job.batchId!)}/pickup'
        : '/rider/deliveries/${_id(stop.id)}/pickup';
    return _guard(
      () => _keyed('pickup:$path', (headers) async {
        await session.request('PATCH', path,
            body: await _withFix(), headers: headers);
      }),
    );
  }

  @override
  Future<void> arrivedAtDropoff(DeliveryStop stop) => _guard(
    () => _keyed('arrived-dropoff:${stop.id}', (headers) async {
      await session.request('POST',
        '/rider/deliveries/${_id(stop.id)}/arrived',
        body: await _withFix(), headers: headers,
      );
    }),
  );

  @override
  Future<void> complete(DeliveryStop stop, String code, {String? photoKey}) =>
      _guard(
        () => _keyed('complete:${stop.id}:${photoKey ?? ''}', (headers) async {
          await session.request('PATCH',
            '/rider/deliveries/${_id(stop.id)}/complete',
            body: await _withFix({'pin': code, 'proof_of_delivery_key': ?photoKey}),
            headers: headers,
          );
        }),
      );

  @override
  Future<void> fail(DeliveryStop stop, String reason, String reasonCode) =>
      _guard(
        () => _keyed('fail:${stop.id}:$reasonCode', (headers) async {
          await session.request('PATCH', '/rider/deliveries/${_id(stop.id)}/fail',
            body: {'reason': reason, 'reason_code': reasonCode},
            headers: headers,
          );
        }),
      );

  @override
  Future<void> recordContact(DeliveryStop stop, String channel) =>
      _guard(
        () => _keyed('contact:${stop.id}:$channel', (headers) async {
          await session.request('POST',
            '/rider/deliveries/${_id(stop.id)}/contact-attempt',
            body: {'channel': channel},
            headers: headers,
          );
        }),
      );

  @override
  Future<WaitStatus> waitStatus(DeliveryStop stop) async => WaitStatus.fromJson(
    await session.get('/rider/deliveries/${_id(stop.id)}/wait-status'),
  );

  @override
  Future<CodeOverride> requestOverride(
    DeliveryStop stop, {
    required String reason,
    String? note,
    required String photoKey,
  }) => _guard(() async {
    final body = await _withFix({
      'reason': reason,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      'photo_key': photoKey,
    });
    return _keyed('pod-override:${stop.id}:$photoKey', (headers) async {
      final response = await session.request('POST',
        '/rider/deliveries/${_id(stop.id)}/pod-override',
        body: body, headers: headers,
      );
      // A replay carries no request body; read the stored request back.
      if (response is Map && response['replayed'] == true) {
        return overrideStatus(stop);
      }
      return CodeOverride.fromJson(response);
    });
  });

  @override
  Future<CodeOverride> overrideStatus(DeliveryStop stop) async =>
      CodeOverride.fromJson(
        await session.get('/rider/deliveries/${_id(stop.id)}/pod-override'),
      );

  @override
  Future<String> uploadPhoto(Uint8List bytes, String contentType) async {
    final intent = await session.post('/rider/deliveries/upload-intent', {
      'contentType': contentType,
    });
    if (intent is! Map ||
        intent['uploadUrl'] is! String ||
        intent['key'] is! String) {
      throw const FormatException('Invalid upload intent');
    }
    final uploadUri = Uri.tryParse(intent['uploadUrl'] as String);
    if (uploadUri == null ||
        uploadUri.scheme != 'https' ||
        uploadUri.host.isEmpty ||
        uploadUri.userInfo.isNotEmpty) {
      throw const FormatException('Invalid upload URL');
    }
    final client = _upload ?? http.Client();
    try {
      final response = await client
          .put(uploadUri, headers: {'Content-Type': contentType}, body: bytes)
          .timeout(const Duration(seconds: 60));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw RiderApiException(
          'Photo upload failed (${response.statusCode}).',
          statusCode: response.statusCode,
        );
      }
    } finally {
      if (_upload == null) client.close();
    }
    return intent['key'] as String;
  }

  @override
  Future<List<CustomerChatMessage>> messages(DeliveryStop stop) async {
    final body = await session.get(
      '/rider/messages?deliveryId=${_id(stop.id)}&limit=100',
    );
    final rows = body is List
        ? body
        : (body is Map ? body['messages'] ?? body['data'] : null);
    return [
      if (rows is List)
        for (final row in rows) ?CustomerChatMessage.fromJson(row),
    ]..sort((a, b) => a.sentAt.compareTo(b.sentAt));
  }

  @override
  Future<List<(double, double)>> route(DeliveryStop stop) async {
    final body = await session.get('/rider/deliveries/${_id(stop.id)}/route');
    final routes = body is Map ? body['routes'] : null;
    final first = routes is List && routes.isNotEmpty ? routes.first : null;
    final overview = first is Map ? first['overview_polyline'] : null;
    final points = overview is Map ? overview['points'] : null;
    if (points is! String || points.isEmpty) return const [];
    try {
      final decoded = decodePolyline(points);
      // A straight two-point fallback adds nothing over the pins.
      return decoded.length > 2 ? decoded : const [];
    } on FormatException {
      return const [];
    }
  }

  @override
  Future<CustomerChatMessage> sendMessage(
    DeliveryStop stop,
    String text, {
    String? messageId,
  }) => _guard(() async {
    final saved = await session.post('/rider/messages', {
      'deliveryId': stop.id,
      'messageId': messageId ?? uuidV4(),
      'message': text,
    });
    return CustomerChatMessage.fromJson(saved) ??
        CustomerChatMessage(
          id: uuidV4(),
          text: text,
          fromRider: true,
          sentAt: DateTime.now(),
        );
  });
}

/// The freshest position available: the on-duty worker's last fix, else a
/// one-off read. Null when location is off or slow.
Future<RiderFix?> currentRiderFix() async {
  final latest = RiderLocationWorker.instance.latestFix;
  bool usable(Position position) {
    final age = DateTime.now().difference(position.timestamp);
    return age >= const Duration(seconds: -10) &&
        age <= const Duration(seconds: 30) &&
        position.latitude.isFinite &&
        position.latitude.abs() <= 90 &&
        position.longitude.isFinite &&
        position.longitude.abs() <= 180 &&
        position.accuracy.isFinite &&
        position.accuracy >= 0 &&
        position.accuracy <= 10000;
  }

  if (latest != null && usable(latest)) {
    return RiderFix(
      latest.latitude,
      latest.longitude,
      accuracy: latest.accuracy,
    );
  }
  try {
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
    ).timeout(const Duration(seconds: 8));
    if (!usable(position)) return null;
    return RiderFix(
      position.latitude,
      position.longitude,
      accuracy: position.accuracy,
    );
  } catch (_) {
    // Never present an old cached location as a fresh action-time fix.
    return null;
  }
}

final _random = Random.secure();

/// RFC 4122 version 4 identifier for idempotent sends.
String uuidV4() {
  final b = List<int>.generate(16, (_) => _random.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  String hex(int from, int to) =>
      [for (var i = from; i < to; i++) b[i].toRadixString(16).padLeft(2, '0')]
          .join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}
