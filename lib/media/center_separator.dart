import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Splits a stereo mix into the sound panned to the center (usually the
/// lead vocal) and everything else (the music).
///
/// Works per frequency bin of a short-time Fourier transform: where the
/// left and right channels carry the same signal in phase, that part goes
/// to the vocal stem. The music stem is the original minus the vocal stem,
/// so the two always add back up to the original exactly.
///
/// This is signal processing, not machine learning: instruments mixed in
/// the center (bass, kick, snare) partly follow the voice, which is why
/// bass and the highest frequencies are kept out of the vocal stem.
class CenterSeparator {
  CenterSeparator({this.sampleRate = 44100});

  final int sampleRate;

  static const n = 4096;
  static const hop = n ~/ 4;

  /// Vocal band. Below and above it everything stays in the music.
  static const lowHz = 120.0;
  static const highHz = 11000.0;

  /// Higher is stricter about what counts as centered.
  static const sharpness = 8.0;

  final _window = Float64List.fromList([
    for (var i = 0; i < n; i++)
      math.sqrt(0.5 - 0.5 * math.cos(2 * math.pi * i / n)),
  ]);
  late final _fft = _Fft(n);

  // Last n input samples per channel, and the overlap-add accumulator.
  final _inL = Float64List(n);
  final _inR = Float64List(n);
  final _acc = Float64List(n);
  final _re = Float64List(n);
  final _im = Float64List(n);
  late final _mask = Float64List(n ~/ 2 + 1);
  late final _prevMask = Float64List(n ~/ 2 + 1);

  /// Pending input not yet a full hop, interleaved stereo.
  final _pending = <double>[];
  int _framesDone = 0;

  /// Feeds interleaved stereo samples. Calls [emit] with finished samples:
  /// the original stereo, and the vocal as mono, same length.
  void add(
    Float32List interleaved,
    void Function(Float64List left, Float64List right, Float64List vocal) emit,
  ) {
    _pending.addAll(interleaved);
    var offset = 0;
    while (_pending.length - offset >= hop * 2) {
      _frame(_pending, offset, emit);
      offset += hop * 2;
    }
    _pending.removeRange(0, offset);
  }

  /// Pushes the tail out by feeding silence.
  void flush(void Function(Float64List, Float64List, Float64List) emit) {
    add(Float32List(n * 2), emit);
  }

  /// Leading output that only covers silence before the start.
  static const latencySamples = n - hop;

  void _frame(
    List<double> src,
    int offset,
    void Function(Float64List, Float64List, Float64List) emit,
  ) {
    // Slide the input window by one hop.
    _inL.setRange(0, n - hop, _inL, hop);
    _inR.setRange(0, n - hop, _inR, hop);
    for (var i = 0; i < hop; i++) {
      _inL[n - hop + i] = src[offset + i * 2];
      _inR[n - hop + i] = src[offset + i * 2 + 1];
    }

    // One complex FFT for both channels: x = L + iR.
    for (var i = 0; i < n; i++) {
      _re[i] = _inL[i] * _window[i];
      _im[i] = _inR[i] * _window[i];
    }
    _fft.transform(_re, _im, inverse: false);

    final binHz = sampleRate / n;
    final half = n ~/ 2;
    for (var k = 0; k <= half; k++) {
      final j = (n - k) % n;
      // Untangle the two real spectra.
      final lr = (_re[k] + _re[j]) / 2, li = (_im[k] - _im[j]) / 2;
      final rr = (_im[k] + _im[j]) / 2, ri = -(_re[k] - _re[j]) / 2;
      final f = k * binHz;
      double m = 0;
      if (f >= lowHz && f <= highHz) {
        final cross = lr * rr + li * ri; // Re(L · conj(R))
        final power = lr * lr + li * li + rr * rr + ri * ri;
        if (power > 1e-12 && cross > 0) {
          m = math.pow(math.min(1.0, 2 * cross / power), sharpness).toDouble();
        }
      }
      // A little smoothing over time keeps the result from warbling.
      _mask[k] = 0.7 * m + 0.3 * _prevMask[k];
      _prevMask[k] = m;
    }

    // Vocal spectrum: mask × (L + R) / 2, built as a Hermitian spectrum.
    for (var k = 0; k <= half; k++) {
      final j = (n - k) % n;
      final lr = (_re[k] + _re[j]) / 2, li = (_im[k] - _im[j]) / 2;
      final rr = (_im[k] + _im[j]) / 2, ri = -(_re[k] - _re[j]) / 2;
      final m = _mask[k] / 2;
      final vr = m * (lr + rr), vi = m * (li + ri);
      _re[k] = vr;
      _im[k] = vi;
      if (j != k) {
        _re[j] = vr;
        _im[j] = -vi;
      }
    }
    _fft.transform(_re, _im, inverse: true);

    // Overlap-add. sqrt-Hann in and out at 75% overlap sums to 2.
    for (var i = 0; i < n; i++) {
      _acc[i] += _re[i] * _window[i] / 2;
    }

    // The first hop of the window is complete now.
    final left = Float64List.sublistView(_inL, 0, hop);
    final right = Float64List.sublistView(_inR, 0, hop);
    final vocal = Float64List.fromList(Float64List.sublistView(_acc, 0, hop));
    _framesDone++;
    if (_framesDone > latencySamples ~/ hop) {
      emit(Float64List.fromList(left), Float64List.fromList(right), vocal);
    }
    _acc.setRange(0, n - hop, _acc, hop);
    _acc.fillRange(n - hop, n, 0);
  }
}

/// In-place radix-2 complex FFT.
class _Fft {
  _Fft(this.n)
    : _cos = Float64List(n ~/ 2),
      _sin = Float64List(n ~/ 2),
      _rev = Int32List(n) {
    for (var i = 0; i < n ~/ 2; i++) {
      _cos[i] = math.cos(2 * math.pi * i / n);
      _sin[i] = math.sin(2 * math.pi * i / n);
    }
    final bits = (math.log(n) / math.ln2).round();
    for (var i = 0; i < n; i++) {
      var r = 0;
      for (var b = 0; b < bits; b++) {
        r = (r << 1) | ((i >> b) & 1);
      }
      _rev[i] = r;
    }
  }

  final int n;
  final Float64List _cos;
  final Float64List _sin;
  final Int32List _rev;

  void transform(Float64List re, Float64List im, {required bool inverse}) {
    for (var i = 0; i < n; i++) {
      final j = _rev[i];
      if (j > i) {
        final tr = re[i], ti = im[i];
        re[i] = re[j];
        im[i] = im[j];
        re[j] = tr;
        im[j] = ti;
      }
    }
    final sign = inverse ? 1.0 : -1.0;
    for (var size = 2; size <= n; size <<= 1) {
      final halfSize = size >> 1, step = n ~/ size;
      for (var start = 0; start < n; start += size) {
        for (var k = 0; k < halfSize; k++) {
          final wr = _cos[k * step], wi = sign * _sin[k * step];
          final a = start + k, b = a + halfSize;
          final xr = re[b] * wr - im[b] * wi;
          final xi = re[b] * wi + im[b] * wr;
          re[b] = re[a] - xr;
          im[b] = im[a] - xi;
          re[a] += xr;
          im[a] += xi;
        }
      }
    }
    if (inverse) {
      for (var i = 0; i < n; i++) {
        re[i] /= n;
        im[i] /= n;
      }
    }
  }
}

/// Separates raw interleaved stereo float PCM ([input]) into two raw
/// stereo float files of the same length. Reports progress 0–1. Meant to
/// run in a background isolate.
Future<void> separateRawFiles({
  required String input,
  required String vocalsOut,
  required String musicOut,
  void Function(double progress)? onProgress,
}) async {
  final inFile = File(input);
  final total = await inFile.length() ~/ 8; // stereo float32 frames
  final sep = CenterSeparator();
  final vocals = File(vocalsOut).openSync(mode: FileMode.write);
  final music = File(musicOut).openSync(mode: FileMode.write);
  var written = 0;

  void emit(Float64List l, Float64List r, Float64List v) {
    final count = math.min(v.length, total - written);
    if (count <= 0) return;
    final vb = Float32List(count * 2), mb = Float32List(count * 2);
    for (var i = 0; i < count; i++) {
      vb[i * 2] = v[i];
      vb[i * 2 + 1] = v[i];
      mb[i * 2] = l[i] - v[i];
      mb[i * 2 + 1] = r[i] - v[i];
    }
    vocals.writeFromSync(vb.buffer.asUint8List());
    music.writeFromSync(mb.buffer.asUint8List());
    written += count;
  }

  final raf = inFile.openSync();
  const block = 1 << 16; // frames per read
  var read = 0;
  var lastReport = 0.0;
  try {
    while (true) {
      final bytes = raf.readSync(block * 8);
      if (bytes.isEmpty) break;
      final samples = Float32List.view(
        bytes.buffer,
        bytes.offsetInBytes,
        bytes.lengthInBytes ~/ 4,
      );
      sep.add(Float32List.fromList(samples), emit);
      read += bytes.length ~/ 8;
      final p = total == 0 ? 1.0 : read / total;
      if (p - lastReport >= 0.01) {
        lastReport = p;
        onProgress?.call(p);
      }
    }
    sep.flush(emit);
  } finally {
    raf.closeSync();
    vocals.closeSync();
    music.closeSync();
  }
}
