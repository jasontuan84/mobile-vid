import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/media/media_service.dart';

void main() {
  const log = '''
[Parsed_showinfo_2 @ 0x1] n:   0 pts:  12800 pts_time:1.0     duration: 512
[Parsed_showinfo_2 @ 0x1] n:   1 pts:  14000 pts_time:1.4     duration: 512
[Parsed_showinfo_2 @ 0x1] n:   2 pts:  64000 pts_time:5.25    duration: 512
''';

  test('starts at the opening shot and drops changes under a second apart', () {
    expect(sceneTimesFromLog(log), [500000, 5250000]);
  });

  test('keeps at most max times', () {
    final many = [for (var s = 2; s < 10; s++) 'pts_time:$s'].join('\n');
    expect(sceneTimesFromLog(many, max: 3), [500000, 2000000, 3000000]);
  });

  test('a video with no cuts still gives its opening', () {
    expect(sceneTimesFromLog(''), [500000]);
  });
}
