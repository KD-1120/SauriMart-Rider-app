import 'dart:io';

import 'package:doc_scan_flutter/doc_scan.dart' as ios_scan;
import 'package:flutter/services.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Matches an entire ID number, allowing spaces and dashes between characters.
/// It deliberately does not substitute easily confused characters such as O/0.
bool idNumberAppearsInOcr(String number, String text) {
  final normalized = number.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (normalized.length < 5) return false;
  final pattern = normalized.split('').map(RegExp.escape).join(r'[\s-]*');
  return RegExp('(?:^|[^A-Z0-9])$pattern(?=\$|[^A-Z0-9])')
      .hasMatch(text.toUpperCase());
}

class IdentityScan {
  const IdentityScan(this.image, {this.matches = false});
  final Uint8List image;
  final bool matches;
}

abstract class IdentityScanner {
  Future<IdentityScan?> capture({
    required String idNumber,
    required bool checkNumber,
  });
}

class NativeIdentityScanner implements IdentityScanner {
  const NativeIdentityScanner();

  @override
  Future<IdentityScan?> capture({
    required String idNumber,
    required bool checkNumber,
  }) async {
    List<String>? paths;
    if (Platform.isAndroid) {
      final scanner = DocumentScanner(
        options: DocumentScannerOptions(
          pageLimit: 1,
          mode: ScannerMode.base,
          isGalleryImport: false,
        ),
      );
      try {
        paths = (await scanner.scanDocument()).images;
      } on PlatformException catch (error) {
        if ((error.message ?? '').toLowerCase().contains('cancel')) return null;
        rethrow;
      } finally {
        await scanner.close();
      }
    } else if (Platform.isIOS) {
      paths = await ios_scan.DocumentScanner.scan();
    } else {
      throw UnsupportedError(
        'Camera scanning is available on Android and iOS.',
      );
    }
    if (paths == null || paths.isEmpty) return null;
    if (paths.length != 1) {
      throw StateError('Please capture one side at a time.');
    }
    final path = paths.single;
    try {
      final bytes = await File(path).readAsBytes();
      var matches = false;
      if (checkNumber) {
        final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
        try {
          final result = await recognizer.processImage(
            InputImage.fromFilePath(path),
          );
          matches = idNumberAppearsInOcr(idNumber, result.text);
        } finally {
          await recognizer.close();
        }
      }
      return IdentityScan(bytes, matches: matches);
    } finally {
      // Only remove files in the app's temporary directory, never arbitrary paths.
      try {
        final temp = await Directory.systemTemp.resolveSymbolicLinks();
        final file = File(path);
        final resolved = await file.resolveSymbolicLinks();
        if (resolved.startsWith('$temp${Platform.pathSeparator}')) {
          await file.delete();
        }
      } on FileSystemException {
        // Some scanners own their output and clean it up themselves.
      }
    }
  }
}

enum IdentityCountry { ghana, nigeria }

/// Evidence is kept in memory until a configured service accepts it.
class IdentityEvidence {
  const IdentityEvidence({
    required this.country,
    required this.idNumber,
    required this.front,
    required this.back,
    required this.selfie,
  });
  final IdentityCountry country;
  final String idNumber;
  final Uint8List front;
  final Uint8List? back;
  final Uint8List selfie;
}

abstract class IdentitySubmissionGateway {
  Future<void> submitForReview(IdentityEvidence evidence);
}
