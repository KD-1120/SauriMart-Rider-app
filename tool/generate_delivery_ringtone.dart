// Generates the original SauriMart delivery-request ringtone.
//
//   dart run tool/generate_delivery_ringtone.dart
//
// Writes the same 16-bit mono PCM WAV to the three places it is played from:
// the Flutter asset (foreground loop), Android res/raw (notification channel)
// and the iOS bundle (APNs `sound`). iOS notification sounds must be under 30
// seconds; Android channel sounds are referenced by file name without
// extension, so the name must stay `delivery_request`.
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const _rate = 44100;

void main() {
  final samples = _render();
  final bytes = _wav(samples);
  for (final path in const [
    'assets/sounds/delivery_request.wav',
    'android/app/src/main/res/raw/delivery_request.wav',
    'ios/Runner/delivery_request.wav',
  ]) {
    File(path)
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(bytes);
    stdout.writeln('Wrote $path (${bytes.length} bytes)');
  }
}

/// A rising E-major motif played twice: three quick bell notes and a held
/// octave. Bell partials and a fast attack keep it audible over traffic.
Float64List _render() {
  const notes = <(double start, double freq, double length)>[
    (0.00, 659.25, 0.34), // E5
    (0.13, 830.61, 0.34), // G#5
    (0.26, 987.77, 0.34), // B5
    (0.39, 1318.51, 0.70), // E6
  ];
  const repeatAt = 1.15;
  const total = 2.4;
  final out = Float64List((total * _rate).round());
  for (final offset in const [0.0, repeatAt]) {
    for (final (start, freq, length) in notes) {
      _bell(out, offset + start, freq, length);
    }
  }
  var peak = 0.0;
  for (final s in out) {
    peak = max(peak, s.abs());
  }
  final gain = 0.89 / peak;
  for (var i = 0; i < out.length; i++) {
    out[i] *= gain;
  }
  // Short fade at the end so looping playback does not click.
  final fade = (0.02 * _rate).round();
  for (var i = 0; i < fade; i++) {
    out[out.length - 1 - i] *= i / fade;
  }
  return out;
}

void _bell(Float64List out, double start, double freq, double length) {
  const partials = <(double ratio, double amp, double decay)>[
    (1.0, 1.0, 6.0),
    (2.0, 0.42, 9.0),
    (3.01, 0.18, 13.0),
    (4.2, 0.07, 18.0),
  ];
  final first = (start * _rate).round();
  final count = (length * _rate).round();
  for (var n = 0; n < count && first + n < out.length; n++) {
    final t = n / _rate;
    final attack = min(1.0, t / 0.004);
    var value = 0.0;
    for (final (ratio, amp, decay) in partials) {
      value += amp * exp(-decay * t) * sin(2 * pi * freq * ratio * t);
    }
    out[first + n] += value * attack;
  }
}

Uint8List _wav(Float64List samples) {
  final data = ByteData(44 + samples.length * 2);
  void ascii(int offset, String text) {
    for (var i = 0; i < text.length; i++) {
      data.setUint8(offset + i, text.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  data.setUint32(4, 36 + samples.length * 2, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little); // PCM
  data.setUint16(22, 1, Endian.little); // mono
  data.setUint32(24, _rate, Endian.little);
  data.setUint32(28, _rate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  data.setUint32(40, samples.length * 2, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    data.setInt16(
      44 + i * 2,
      (samples[i].clamp(-1.0, 1.0) * 32767).round(),
      Endian.little,
    );
  }
  return data.buffer.asUint8List();
}
