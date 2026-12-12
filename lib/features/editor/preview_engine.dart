import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../domain/project.dart';
import 'editor_controller.dart';

/// Plays the timeline: a master clock plus one player per clip near the
/// playhead, each kept in step with the clock.
class PreviewEngine extends ChangeNotifier {
  PreviewEngine(this.editor, TickerProvider vsync) {
    _ticker = vsync.createTicker(_onTick);
    editor.addListener(_onProjectChanged);
    _configureAudio();
    // Load the players at the start so the first frame shows.
    scheduleMicrotask(_sync);
  }

  final EditorController editor;
  late final Ticker _ticker;

  /// The playhead. Listened to separately from [notifyListeners] because
  /// it changes every frame.
  final position = ValueNotifier<int>(0);

  bool _playing = false;
  bool get playing => _playing;

  int _playFromUs = 0;
  final _videos = <String, _VideoSlot>{};
  final _audios = <String, _AudioSlot>{};
  Timer? _driftTimer;

  /// Clips are loaded this long before they reach the playhead.
  static const _preloadUs = 2 * usPerSecond;

  /// And kept this long after.
  static const _keepUs = 1 * usPerSecond;

  Project get _project => editor.project;

  /// The ready video player of a clip, if any.
  VideoPlayerController? videoOf(String clipId) {
    final slot = _videos[clipId];
    return slot != null && slot.ready ? slot.controller : null;
  }

  void play() {
    if (_playing) return;
    if (position.value >= _project.durationUs) position.value = 0;
    _playing = true;
    _playFromUs = position.value;
    _ticker.start();
    _driftTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _checkAudioDrift(),
    );
    _sync();
    notifyListeners();
  }

  void pause() {
    if (!_playing) return;
    _playing = false;
    _ticker.stop();
    _driftTimer?.cancel();
    _sync();
    notifyListeners();
  }

  void toggle() => _playing ? pause() : play();

  /// Moves the playhead; playback continues from there if it was playing.
  void seek(int us) {
    final int t = us.clamp(0, math.max(0, _project.durationUs));
    position.value = t;
    if (_playing) {
      _ticker.stop();
      _playFromUs = t;
      _ticker.start();
    }
    _sync();
  }

  void _onTick(Duration elapsed) {
    final t = _playFromUs + elapsed.inMicroseconds;
    final end = _project.durationUs;
    if (t >= end) {
      position.value = end;
      pause();
      return;
    }
    position.value = t;
    _sync();
  }

  void _onProjectChanged() {
    // Edited clips get fresh players so in points and speeds take effect.
    for (final id in _videos.keys.toList()) {
      final hit = _project.find(id);
      if (hit == null || hit.clip.media != _videos[id]!.media) {
        _disposeVideo(id);
      }
    }
    for (final id in _audios.keys.toList()) {
      final hit = _project.find(id);
      if (hit == null || hit.clip.media != _audios[id]!.media) {
        _disposeAudio(id);
      }
    }
    if (position.value > _project.durationUs) {
      position.value = _project.durationUs;
    }
    _sync();
  }

  /// Gain of a clip at [t]: volume, mute and fades.
  double _gain(Track track, Clip c, int t) {
    if (track.muted || c.muted || !c.audible) return 0;
    var g = c.volume;
    final into = t - c.startUs, left = c.endUs - t;
    if (c.fadeInUs > 0 && into < c.fadeInUs) g *= into / c.fadeInUs;
    if (c.fadeOutUs > 0 && left < c.fadeOutUs) g *= left / c.fadeOutUs;
    return g.clamp(0, 2);
  }

  void _sync() {
    final t = position.value;
    final wantVideo = <String>{};
    final wantAudio = <String>{};
    for (final track in _project.tracks) {
      for (final c in track.clips) {
        final near = t >= c.startUs - _preloadUs && t <= c.endUs + _keepUs;
        if (!near || c.media == null) continue;
        if (c.kind == ClipKind.video) {
          wantVideo.add(c.id);
          _syncVideo(track, c, t);
        } else if (c.kind == ClipKind.audio) {
          wantAudio.add(c.id);
          _syncAudio(track, c, t);
        }
      }
    }
    for (final id in _videos.keys.toList()) {
      if (!wantVideo.contains(id)) _disposeVideo(id);
    }
    for (final id in _audios.keys.toList()) {
      if (!wantAudio.contains(id)) _disposeAudio(id);
    }
  }

  void _syncVideo(Track track, Clip c, int t) {
    final slot = _videos.putIfAbsent(c.id, () => _createVideo(c));
    if (!slot.ready) return;
    final ctrl = slot.controller;
    final active = c.containsUs(t);
    // Hold the last frame a little before the end so it stays visible.
    final last = c.sourceInUs + c.sourceSpanUs - 40000;
    final desired = math.min(c.sourceAt(t), last);
    final pos = ctrl.value.position.inMicroseconds;
    if (_playing && active) {
      if (!ctrl.value.isPlaying) {
        slot.seek(desired);
        ctrl.setPlaybackSpeed(c.speed);
        ctrl.play();
      } else if ((pos - desired).abs() > 250000) {
        slot.seek(desired);
      }
    } else {
      if (ctrl.value.isPlaying) ctrl.pause();
      // The first seek also makes the player draw its first frame.
      if (!slot.primed) {
        // A seek to where the player already is does nothing, so nudge it.
        slot.primed = true;
        slot.seek(desired + 1000);
      } else if ((pos - desired).abs() > 30000) {
        slot.seek(desired);
      }
    }
    slot.setVolume(math.min(1, _gain(track, c, t)));
  }

  _VideoSlot _createVideo(Clip c) {
    final ctrl = VideoPlayerController.file(
      File(editor.mediaPath(c.media!)),
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    final slot = _VideoSlot(ctrl, c.media!);
    ctrl
        .initialize()
        .then((_) {
          if (slot.disposed) return;
          slot.ready = true;
          _sync();
          notifyListeners();
        })
        .catchError((Object _) {});
    return slot;
  }

  void _syncAudio(Track track, Clip c, int t) {
    final slot = _audios.putIfAbsent(c.id, () => _createAudio(c));
    if (!slot.ready) return;
    final active = c.containsUs(t);
    final desired = c.sourceAt(t);
    slot.setVolume(math.min(1, _gain(track, c, t)));
    if (_playing && active) {
      if (!slot.playing) {
        slot.playing = true;
        slot.player.setPlaybackRate(c.speed);
        slot.player.seek(Duration(microseconds: desired)).then((_) {
          if (slot.playing && !slot.disposed) slot.player.resume();
        });
      }
    } else if (slot.playing) {
      slot.playing = false;
      slot.player.pause();
    }
  }

  _AudioSlot _createAudio(Clip c) {
    final player = AudioPlayer();
    final slot = _AudioSlot(player, c.media!);
    player.setReleaseMode(ReleaseMode.stop);
    player
        .setSource(DeviceFileSource(editor.mediaPath(c.media!)))
        .then((_) {
          if (slot.disposed) return;
          slot.ready = true;
          _sync();
        })
        .catchError((Object _) {});
    return slot;
  }

  /// Audio players drift slowly; nudge them back once a second.
  Future<void> _checkAudioDrift() async {
    final t = position.value;
    for (final entry in _audios.entries.toList()) {
      final slot = entry.value;
      if (!slot.playing) continue;
      final c = _project.find(entry.key)?.clip;
      if (c == null) continue;
      final pos = await slot.player.getCurrentPosition();
      if (pos == null || slot.disposed) continue;
      if ((pos.inMicroseconds - c.sourceAt(t)).abs() > 120000) {
        await slot.player.seek(
          Duration(microseconds: c.sourceAt(position.value)),
        );
      }
    }
  }

  void _disposeVideo(String id) {
    final slot = _videos.remove(id);
    if (slot == null) return;
    slot.disposed = true;
    slot.controller.dispose();
    notifyListeners();
  }

  void _disposeAudio(String id) {
    final slot = _audios.remove(id);
    if (slot == null) return;
    slot.disposed = true;
    slot.player.dispose();
  }

  static var _audioConfigured = false;

  /// Lets several clips sound at once instead of each player taking the
  /// audio focus from the others.
  static void _configureAudio() {
    if (_audioConfigured) return;
    _audioConfigured = true;
    AudioPlayer.global.setAudioContext(
      AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
    );
  }

  @override
  void dispose() {
    editor.removeListener(_onProjectChanged);
    _ticker.dispose();
    _driftTimer?.cancel();
    for (final id in _videos.keys.toList()) {
      _disposeVideo(id);
    }
    for (final id in _audios.keys.toList()) {
      _disposeAudio(id);
    }
    position.dispose();
    super.dispose();
  }
}

/// A video player and its pending seek. Seeks are serialized: while one
/// runs, only the latest target is kept.
class _VideoSlot {
  _VideoSlot(this.controller, this.media);

  final VideoPlayerController controller;
  final String media;
  bool ready = false;
  bool primed = false;
  bool disposed = false;
  bool _seeking = false;
  int? _pending;
  double _volume = -1;

  void seek(int us) {
    if (_seeking) {
      _pending = us;
      return;
    }
    _seeking = true;
    controller.seekTo(Duration(microseconds: us)).whenComplete(() {
      _seeking = false;
      final next = _pending;
      _pending = null;
      if (next != null && !disposed) seek(next);
    });
  }

  void setVolume(double v) {
    if ((v - _volume).abs() < 0.02) return;
    _volume = v;
    controller.setVolume(v);
  }
}

class _AudioSlot {
  _AudioSlot(this.player, this.media);

  final AudioPlayer player;
  final String media;
  bool ready = false;
  bool playing = false;
  bool disposed = false;
  double _volume = -1;

  void setVolume(double v) {
    if ((v - _volume).abs() < 0.02) return;
    _volume = v;
    player.setVolume(v);
  }
}
