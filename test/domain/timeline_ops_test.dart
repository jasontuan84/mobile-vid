import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mobilevid/domain/color_effect.dart';
import 'package:mobilevid/domain/presets.dart';
import 'package:mobilevid/domain/project.dart';
import 'package:mobilevid/domain/timeline_ops.dart';

const s = usPerSecond;

Clip video(String id, int startS, int durS, {int srcS = 20, int inS = 0}) =>
    Clip(
      id: id,
      kind: ClipKind.video,
      startUs: startS * s,
      durationUs: durS * s,
      media: '$id.mp4',
      sourceDurationUs: srcS * s,
      sourceInUs: inS * s,
      hasAudio: true,
    );

Project projectWith(List<Track> tracks) => Project(
  id: 'p',
  name: 'Test',
  createdAt: DateTime.utc(2026),
  updatedAt: DateTime.utc(2026),
  tracks: tracks,
);

void main() {
  var counter = 0;
  String newId() => 'n${counter++}';

  test('moving a channel changes which one draws on top', () {
    final p = projectWith([
      Track(id: 't', kind: ClipKind.text),
      Track(id: 'i', kind: ClipKind.image),
      Track(id: 'v', kind: ClipKind.video),
    ]);
    List<String> order(Project p) => [for (final t in p.tracks) t.id];
    expect(order(moveTrack(p, 'v', 0)), ['v', 't', 'i']);
    expect(order(moveTrack(p, 't', 2)), ['i', 'v', 't']);
    expect(order(moveTrack(p, 'i', 9)), ['t', 'v', 'i']);
    expect(identical(moveTrack(p, 'i', 1), p), isTrue);
    expect(identical(moveTrack(p, 'missing', 0), p), isTrue);
  });

  group('split', () {
    test('splits a clip into two that continue the source', () {
      final p = projectWith([
        Track(
          id: 'v',
          kind: ClipKind.video,
          clips: [video('a', 0, 10, inS: 2)],
        ),
      ]);
      final out = splitClip(p, 'a', 4 * s, 'b')!;
      final clips = out.track('v')!.clips;
      expect(clips.map((c) => c.id), ['a', 'b']);
      expect(clips[0].durationUs, 4 * s);
      expect(clips[1].startUs, 4 * s);
      expect(clips[1].durationUs, 6 * s);
      expect(clips[1].sourceInUs, 6 * s);
    });

    test('keeps the transition on the right half', () {
      final p = projectWith([
        Track(
          id: 'v',
          kind: ClipKind.video,
          clips: [
            video('a', 0, 10).copyWith(
              transitionOut: const TransitionSpec(type: TransitionType.fade),
            ),
            video('c', 10, 5),
          ],
        ),
      ]);
      final out = splitClip(p, 'a', 4 * s, 'b')!;
      final clips = out.track('v')!.clips;
      expect(clips[0].transitionOut, isNull);
      expect(clips[1].transitionOut?.type, TransitionType.fade);
    });

    test('refuses to cut a sliver shorter than the minimum', () {
      final p = projectWith([
        Track(id: 'v', kind: ClipKind.video, clips: [video('a', 0, 10)]),
      ]);
      expect(splitClip(p, 'a', 50000, 'b'), isNull);
    });

    test('split all cuts every clip under the playhead', () {
      final p = projectWith([
        Track(id: 'v', kind: ClipKind.video, clips: [video('a', 0, 10)]),
        Track(
          id: 'm',
          kind: ClipKind.audio,
          clips: [
            Clip(
              id: 'm1',
              kind: ClipKind.audio,
              startUs: 0,
              durationUs: 8 * s,
              sourceDurationUs: 60 * s,
            ),
          ],
        ),
      ]);
      final out = splitAllAt(p, 5 * s, newId);
      expect(out.track('v')!.clips, hasLength(2));
      expect(out.track('m')!.clips, hasLength(2));
    });
  });

  group('trim', () {
    final p = projectWith([
      Track(
        id: 'v',
        kind: ClipKind.video,
        clips: [video('a', 0, 4), video('b', 6, 4, inS: 3)],
      ),
    ]);

    test('trim start cannot pass the previous clip or the source start', () {
      final out = trimStart(p, 'b', 1 * s);
      final b = out.find('b')!.clip;
      // Previous clip ends at 4 s, source in point allows 3 s back: 4 wins.
      expect(b.startUs, 4 * s);
      expect(b.sourceInUs, 1 * s);
      expect(b.endUs, 10 * s);
    });

    test('trim end cannot pass the next clip', () {
      final out = trimEnd(p, 'a', 9 * s);
      expect(out.find('a')!.clip.endUs, 6 * s);
    });

    test('trim end cannot pass the end of the source', () {
      final out = trimEnd(p, 'b', 40 * s);
      // Source 20 s, in point 3 s: at most 17 s long.
      expect(out.find('b')!.clip.durationUs, 17 * s);
    });

    test('a clip never gets shorter than the minimum', () {
      final out = trimEnd(p, 'a', 0);
      expect(out.find('a')!.clip.durationUs, minClipUs);
    });
  });

  group('move', () {
    test('a move onto another clip lands at the nearest free place', () {
      final p = projectWith([
        Track(
          id: 'v',
          kind: ClipKind.video,
          clips: [video('a', 0, 4), video('b', 10, 4)],
        ),
      ]);
      final out = moveClip(p, 'b', 'v', 3 * s);
      expect(out.find('b')!.clip.startUs, 4 * s);
    });

    test('a clip moves to another channel of the same kind', () {
      final p = projectWith([
        Track(id: 'v1', kind: ClipKind.video, clips: [video('a', 0, 4)]),
        const Track(id: 'v2', kind: ClipKind.video),
      ]);
      final out = moveClip(p, 'a', 'v2', 2 * s);
      expect(out.track('v1')!.clips, isEmpty);
      expect(out.track('v2')!.clips.single.startUs, 2 * s);
    });

    test('a channel of another kind refuses the clip', () {
      final p = projectWith([
        Track(id: 'v', kind: ClipKind.video, clips: [video('a', 0, 4)]),
        const Track(id: 'm', kind: ClipKind.audio),
      ]);
      expect(identical(moveClip(p, 'a', 'm', 0), p), isTrue);
    });

    test('moving a clip away drops the transition into it', () {
      final p = projectWith([
        Track(
          id: 'v',
          kind: ClipKind.video,
          clips: [
            video('a', 0, 4).copyWith(
              transitionOut: const TransitionSpec(type: TransitionType.wipe),
            ),
            video('b', 4, 4),
          ],
        ),
      ]);
      final out = moveClip(p, 'b', 'v', 8 * s);
      expect(out.find('a')!.clip.transitionOut, isNull);
    });
  });

  group('snap', () {
    test('snaps the nearer edge within the threshold', () {
      final targets = [0, 10 * s];
      expect(snapMove(9 * s, 2 * s, targets, s ~/ 2).valueUs, 9 * s);
      final r = snapMove((7.7 * s).round(), 2 * s, targets, s ~/ 2);
      expect(r.valueUs, 8 * s);
      expect(r.guideUs, 10 * s);
    });

    test('targets include clips on other channels and the playhead', () {
      final p = projectWith([
        Track(id: 'v', kind: ClipKind.video, clips: [video('a', 0, 4)]),
        Track(id: 'w', kind: ClipKind.video, clips: [video('b', 6, 2)]),
      ]);
      final targets = snapTargets(p, excludeClipId: 'a', playheadUs: 5 * s);
      expect(targets, containsAll([0, 5 * s, 6 * s, 8 * s]));
      expect(targets, isNot(contains(4 * s)));
    });

    test('no snap outside the threshold', () {
      expect(snapEdge(5 * s, [0], s).snapped, isFalse);
    });
  });

  group('transitions', () {
    test('only between touching clips', () {
      final p = projectWith([
        Track(
          id: 'v',
          kind: ClipKind.video,
          clips: [video('a', 0, 4), video('b', 5, 4)],
        ),
      ]);
      final out = setTransition(
        p,
        'a',
        const TransitionSpec(type: TransitionType.fade),
      );
      expect(out.find('a')!.clip.transitionOut, isNull);
    });

    test('duration is kept within the shorter clip', () {
      final p = projectWith([
        Track(
          id: 'v',
          kind: ClipKind.video,
          clips: [video('a', 0, 4), video('b', 4, 1)],
        ),
      ]);
      final out = setTransition(
        p,
        'a',
        const TransitionSpec(type: TransitionType.fade, durationUs: 2 * s),
      );
      expect(out.find('a')!.clip.transitionOut!.durationUs, 1 * s);
    });
  });

  group('add, duplicate, speed, extract', () {
    test('a clip that does not fit goes to a new channel', () {
      final p = projectWith([
        Track(id: 'v', kind: ClipKind.video, clips: [video('a', 0, 4)]),
      ]);
      final out = addClip(p, video('b', 2, 2), newTrackId: 'v2');
      expect(out.trackId, 'v2');
      expect(out.project.tracks.map((t) => t.id), ['v', 'v2']);
    });

    test('duplicate lands right after the original', () {
      final p = projectWith([
        Track(id: 'v', kind: ClipKind.video, clips: [video('a', 0, 4)]),
      ]);
      final out = duplicateClip(p, 'a', 'b')!;
      expect(out.project.find('b')!.clip.startUs, 4 * s);
    });

    test('double speed halves the length', () {
      final p = projectWith([
        Track(id: 'v', kind: ClipKind.video, clips: [video('a', 0, 4)]),
      ]);
      final out = setSpeed(p, 'a', 2);
      expect(out.find('a')!.clip.durationUs, 2 * s);
      expect(out.find('a')!.clip.sourceSpanUs, 4 * s);
    });

    test('extract audio mutes the video and adds a matching audio clip', () {
      final p = projectWith([
        Track(id: 'v', kind: ClipKind.video, clips: [video('a', 3, 4, inS: 2)]),
      ]);
      final out = extractAudio(
        p,
        'a',
        audioMedia: 'a.m4a',
        newClipId: 'x',
        newTrackId: 'm',
      )!;
      expect(out.project.find('a')!.clip.muted, isTrue);
      final x = out.project.find('x')!;
      expect(x.track.kind, ClipKind.audio);
      expect(x.clip.startUs, 3 * s);
      expect(x.clip.sourceInUs, 2 * s);
      expect(x.clip.durationUs, 4 * s);
    });

    test('separating stems mutes the clip and adds two aligned channels', () {
      final p = projectWith([
        Track(id: 'v', kind: ClipKind.video, clips: [video('a', 3, 4, inS: 2)]),
      ]);
      final out = separateStems(
        p,
        'a',
        keep: StemChoice.both,
        vocalsMedia: 'v.m4a',
        musicMedia: 'm.m4a',
        newId: newId,
      )!;
      expect(out.project.find('a')!.clip.muted, isTrue);
      final audio = out.project.tracks.where((t) => t.kind == ClipKind.audio);
      expect(audio, hasLength(2));
      final media = {for (final t in audio) t.clips.single.media};
      expect(media, {'v.m4a', 'm.m4a'});
      for (final t in audio) {
        expect(t.clips.single.startUs, 3 * s);
        expect(t.clips.single.sourceInUs, 2 * s);
      }
      final vocalsOnly = separateStems(
        p,
        'a',
        keep: StemChoice.vocals,
        vocalsMedia: 'v.m4a',
        musicMedia: 'm.m4a',
        newId: newId,
      )!;
      expect(
        vocalsOnly.project.allClips.where((c) => c.kind == ClipKind.audio),
        hasLength(1),
      );
    });
  });

  test('undo and redo walk the snapshots', () {
    final a = projectWith(const []);
    final b = a.copyWith(name: 'B');
    final c = a.copyWith(name: 'C');
    final stack = UndoStack()
      ..record(a)
      ..record(b);
    expect(stack.undo(c)!.name, 'B');
    expect(stack.undo(b)!.name, 'Test');
    expect(stack.redo(a)!.name, 'B');
  });

  test('project survives a JSON round trip', () {
    final p = projectWith([
      Track(
        id: 'v',
        kind: ClipKind.video,
        muted: true,
        clips: [
          video('a', 0, 4).copyWith(
            effect: ColorEffect.film,
            effectIntensity: 0.5,
            transitionOut: const TransitionSpec(type: TransitionType.circle),
          ),
        ],
      ),
    ]);
    final back = Project.fromJson(
      jsonDecode(jsonEncode(p.toJson())) as Map<String, Object?>,
    );
    expect(jsonEncode(back.toJson()), jsonEncode(p.toJson()));
  });

  group('presets and effects', () {
    test('frame sizes are even and use the short side', () {
      expect(AspectPreset.portrait9x16.frameSize(1080), (
        width: 1080,
        height: 1920,
      ));
      expect(AspectPreset.landscape16x9.frameSize(720), (
        width: 1280,
        height: 720,
      ));
      final cinema = AspectPreset.cinema21x9.frameSize(1080);
      expect(cinema.width.isEven && cinema.height == 1080, isTrue);
    });

    test('closest preset to a phone video is 9:16', () {
      expect(AspectPreset.closestTo(1080, 1920), AspectPreset.portrait9x16);
    });

    test('mono turns colors gray and zero intensity changes nothing', () {
      final gray = ColorEffect.mono.matrix.apply(200, 50, 10);
      expect(
        (gray[0] - gray[1]).abs() < 0.001 && (gray[1] - gray[2]).abs() < 0.001,
        isTrue,
      );
      final same = ColorEffect.cinematic.matrixAt(0).apply(200, 50, 10);
      expect(same, [200, 50, 10]);
    });
  });
}
