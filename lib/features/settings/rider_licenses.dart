import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/app_theme.dart';
import '../../shared/widgets/rider_page_header.dart';

class RiderLicenses extends StatefulWidget {
  const RiderLicenses({super.key});
  @override
  State<RiderLicenses> createState() => _RiderLicensesState();
}

class _RiderLicensesState extends State<RiderLicenses> {
  late final Future<Map<String, List<LicenseEntry>>> _licenses = _load();
  Future<Map<String, List<LicenseEntry>>> _load() async {
    final result = <String, List<LicenseEntry>>{};
    await for (final entry in LicenseRegistry.licenses) {
      for (final package in entry.packages) {
        (result[package] ??= []).add(entry);
      }
    }
    return result;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: FutureBuilder<Map<String, List<LicenseEntry>>>(
            future: _licenses,
            builder: (context, snapshot) => ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
              children: [
                RiderPageHeader(
                  title: 'Open-source licences',
                  subtitle: 'Software and data used by SauriMart Rider.',
                  onBack: () => Navigator.pop(context),
                ),
                const SizedBox(height: 22),
                const Text(
                  'Map data © OpenStreetMap contributors',
                  style: TextStyle(color: riderInk),
                ),
                const SizedBox(height: 16),
                if (snapshot.hasError)
                  const Text('Could not load licences.')
                else if (!snapshot.hasData)
                  const Center(child: CircularProgressIndicator())
                else
                  for (final name in (snapshot.data!.keys.toList()..sort()))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Material(
                        color: Colors.white,
                        shape: RoundedRectangleBorder(
                          side: const BorderSide(color: riderBorder),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ExpansionTile(
                          title: Text(
                            name,
                            style: const TextStyle(
                              color: riderInk,
                              fontFamily: 'Boing',
                            ),
                          ),
                          children: [
                            for (final entry in snapshot.data![name]!)
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  16,
                                ),
                                child: SelectableText(
                                  entry.paragraphs
                                      .map((p) => p.text)
                                      .join('\n\n'),
                                  style: const TextStyle(color: riderInk),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
