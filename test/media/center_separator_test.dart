import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/media/center_separator.dart';

void main() {
  const rate = 44100;

  /// Two seconds: a centered 440 Hz "voice" and a hard-left 660 Hz and
  /// hard-right 990 Hz "band".
  Float32List mix() {
    final out = Float32List(rate * 2 * 2);
    for (var i = 0; i < rate * 2; i++) {
      final t = i / rate;
      final voice = 0.3 * math.sin(2 * math.pi * 440 * t);
      out[i * 2] = voice + 0.3 * math.sin(2 * math.pi * 660 * t);
      out[i * 2 + 1] = voice + 0.3 * math.sin(2 * math.pi * 990 * t);
    }
    return out;
  }

  /// Amplitude of [hz] in one channel of interleaved stereo, ignoring the
  /// first and last 0.25 s.
  double level(Float32List x, int channel, double hz) {
    var re = 0.0, im = 0.0;
    final from = rate ~/ 4, to = x.length ~/ 2 - rate ~/ 4;
    for (var i = from; i < to; i++) {
      final a = 2 * math.pi * hz * i / rate;
      re += x[i * 2 + channel] * math.cos(a);
      im += x[i * 2 + channel] * math.sin(a);
    }
    return 2 * math.sqrt(re * re + im * im) / (to - from);
  }

  test('centered sound goes to vocals, panned sound to music', () async {
    final dir = await Directory.systemTemp.createTemp('sep');
    addTearDown(() => dir.delete(recursive: true));
    final input = mix();
    final inFile = File('${dir.path}/in.f32')
      ..writeAsBytesSync(input.buffer.asUint8List());
    await separateRawFiles(
      input: inFile.path,
      vocalsOut: '${dir.path}/v.f32',
      musicOut: '${dir.path}/m.f32',
    );
    final v = File('${dir.path}/v.f32')
        .readAsBytesSync()
        .buffer
        .asFloat32List();
    final m = File('${dir.path}/m.f32')
        .readAsBytesSync()
        .buffer
        .asFloat32List();
    expect(v.length, input.length);
    expect(m.length, input.length);

    expect(level(v, 0, 440), closeTo(0.3, 0.03));
    expect(level(v, 0, 660), lessThan(0.01));
    expect(level(v, 1, 990), lessThan(0.01));
    expect(level(m, 0, 440), lessThan(0.03));
    expect(level(m, 0, 660), closeTo(0.3, 0.02));
    expect(level(m, 1, 990), closeTo(0.3, 0.02));

    // Vocals plus music give back the original, sample for sample.
    var worst = 0.0;
    for (var i = 0; i < input.length; i++) {
      final ch = i % 2;
      final sum = m[i] + v[i - ch + 0];
      worst = math.max(worst, (sum - input[i]).abs());
    }
    expect(worst, lessThan(1e-4));
  });
}
