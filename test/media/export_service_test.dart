import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/media/export_service.dart';

void main() {
  test('an encode with no frames counts as failed, cover or not', () {
    // Seen on the Android emulator: the encoder wrote nothing, but the
    // stored cover picture makes the video size look fine.
    const empty =
        'frame=    0 fps=0.0 size=       0kB time=00:00:01.25\n'
        'frame=    0 fps=0.0 size=     364kB time=00:00:11.98\n'
        'video:78kB audio:283kB subtitle:0kB other streams:0kB';
    expect(wroteNoVideo(empty), isTrue);
    expect(
      wroteNoVideo('frame=  360 fps=30 size=4800kB\nvideo:4600kB audio:283kB'),
      isFalse,
    );
    expect(wroteNoVideo('video:0kB audio:283kB'), isTrue);
  });
}
