import 'rider_services.dart';

class RiderCountry {
  const RiderCountry({required this.code, required this.name, this.flagUrl});
  final String code, name;
  final String? flagUrl;
}

class RiderCountryCatalog {
  const RiderCountryCatalog(this.session);
  final RiderSession session;

  Future<List<RiderCountry>> load() async {
    final result = await session.get('/rider/countries');
    if (result is! Map || result['countries'] is! List) {
      throw const FormatException('Invalid country catalogue');
    }
    final seen = <String>{};
    final countries = <RiderCountry>[];
    for (final row in result['countries'] as List) {
      if (row is! Map || row['code'] is! String || row['name'] is! String) {
        throw const FormatException('Invalid country');
      }
      final code = (row['code'] as String).toUpperCase();
      final name = (row['name'] as String).trim();
      if (!RegExp(r'^[A-Z]{2}$').hasMatch(code) ||
          name.isEmpty ||
          !seen.add(code)) {
        throw const FormatException('Invalid country');
      }
      final url = row['flag_url'];
      if (url != null) {
        final uri = url is String ? Uri.tryParse(url) : null;
        if (uri == null ||
            uri.scheme != 'https' ||
            uri.host.isEmpty ||
            uri.userInfo.isNotEmpty) {
          throw const FormatException('Invalid country flag');
        }
      }
      countries.add(
        RiderCountry(code: code, name: name, flagUrl: url as String?),
      );
    }
    return countries;
  }
}
