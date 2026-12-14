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

  /// False from play or seek until the video on screen is running, so the
  /// clock and the sound wait for the picture instead of running ahead.
  bool _clockLive = false;

  /// Longest wait for a video to start before the clock runs anyway.
  static const _startWaitUs = 1000 * 1000;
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
    _clockLive = false;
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
      _clockLive = false;
      _playFromUs = t;
      _ticker.start();
    }
    _sync();
  }

  int _dbgLastPos = -1;
  int _dbgStillSince = 0;
  void _dbg(Duration elapsed, String where, [int? t, int? lead]) {
    final now = elapsed.inMicroseconds;
    if (position.value != _dbgLastPos) {
      _dbgLastPos = position.value;
      _dbgStillSince = now;
      return;
    }
    if (now - _dbgStillSince > 300000) {
      final vids = _videos.entries
          .map((e) {
            final v = e.value.controller.value;
            return '${e.key.substring(0, 4)}:ready=${e.value.ready},play=${v.isPlaying},buf=${v.isBuffering},pos=${v.position.inMilliseconds},seek=${e.value.seeking},sample=${e.value.lastSample}';
          })
          .join(' | ');
      debugPrint(
        'STALL[$where] el=${now ~/ 1000} pos=${position.value ~/ 1000} t=${t == null ? '-' : t ~/ 1000} lead=${lead == null ? '-' : lead ~/ 1000} from=${_playFromUs ~/ 1000} live=$_clockLive vids=$vids',
      );
      _dbgStillSince = now;
    }
  }

  void _onTick(Duration elapsed) {
    if (!_clockLive) {
      final waited = elapsed.inMicroseconds;
      if (_leadSample() != null ||
          !_videoShownAt(position.value) ||
          waited > _startWaitUs) {
        _clockLive = true;
        _playFromUs = position.value - waited;
        _sync();
      } else {
        // Hold the playhead while the player starts.
        _dbg(elapsed, 'hold');
        _sync();
        return;
      }
    }
    var t = _playFromUs + elapsed.inMicroseconds;
    // The clock follows the video on screen rather than forcing the video
    // to chase the clock: a seek stalls the picture and drops its sound.
    final lead = _leadSample();
    if (lead != null) {
      final err = lead - t;
      if (err.abs() < _resyncUs) {
        final step = err ~/ 2;
        _playFromUs += step;
        t += step;
      }
    }
    final end = _project.durationUs;
    if (t >= end) {
      position.value = end;
      pause();
      return;
    }
    // Never step back while playing: hold the playhead until the video
    // catches up.
    if (t > position.value) position.value = t;
    _dbg(elapsed, 'live', t, lead);
    _sync();
  }

  bool _videoShownAt(int t) => _project.tracks.any(
    (track) =>
        track.kind == ClipKind.video &&
        !track.hidden &&
        track.clips.any((c) => c.media != null && c.containsUs(t)),
  );

  /// Beyond this the players are re-seeked instead of followed.
  static const _resyncUs = 1500 * 1000;

  /// Timeline time of the lowest playing video, when its player reported a
  /// new position since the last frame.
  int? _leadSample() {
    final t = position.value;
    for (final track in _project.tracks) {
      if (track.kind != ClipKind.video || track.hidden) continue;
      for (final c in track.clips) {
        if (!c.containsUs(t)) continue;
        final slot = _videos[c.id];
        if (slot == null || !slot.ready || slot.seeking) continue;
        final v = slot.controller.value;
        if (!v.isPlaying || v.isBuffering) continue;
        final pos = v.position.inMicroseconds;
        if (pos == slot.lastSample) return null;
        slot.lastSample = pos;
        return c.startUs + ((pos - c.sourceInUs) / c.speed).round();
      }
    }
    return null;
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
        // A preloaded player already waits on the right frame; a seek
        // here would only delay the start.
        if (slot.seeking || (pos - desired).abs() > 100000) {
          slot.seek(desired);
        }
        ctrl.setPlaybackSpeed(c.speed);
        ctrl.play();
      } else if (!slot.seeking &&
          slot.sinceSeekMs > 1000 &&
          (pos - desired).abs() > _driftLimitUs(track)) {
        // Only a player far off is re-seeked, and not again until the last
        // seek has had time to settle.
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

  /// The lowest video channel leads the clock, so only a big jump moves
  /// it; videos above it follow within a few frames.
  int _driftLimitUs(Track track) {
    final lead = _project.tracks.firstWhere(
      (t) => t.kind == ClipKind.video && !t.hidden,
      orElse: () => track,
    );
    return identical(lead, track) ? _resyncUs : 400 * 1000;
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
    if (_playing && active && _clockLive) {
      if (!slot.playing) {
        slot.playing = true;
        slot.startedAt.reset();
        slot.startedAt.start();
        slot.player.setPlaybackRate(c.speed);
        slot.player.seek(Duration(microseconds: desired)).then((_) {
          if (slot.playing && !slot.disposed) slot.player.resume();
        });
      }
    } else if (slot.playing && !(_playing && active)) {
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
      // A player needs a moment to start; judge it once it runs.
      if (!slot.playing || slot.startedAt.elapsedMilliseconds < 1500) continue;
      final c = _project.find(entry.key)?.clip;
      if (c == null) continue;
      // Near its end a clip is about to stop anyway, and a finished player
      // reports 0.
      if (c.endUs - t < 300000) continue;
      final pos = await slot.player.getCurrentPosition();
      if (pos == null || pos == Duration.zero || slot.disposed) continue;
      // Small drift is inaudible; a seek is not.
      if ((pos.inMicroseconds - c.sourceAt(t)).abs() > 250000) {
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
  final _sinceSeek = Stopwatch()..start();

  /// Last position read for the clock, to spot fresh reports.
  int? lastSample;

  /// Whether a seek is running or queued; the position is stale meanwhile.
  bool get seeking => _seeking || _pending != null;

  int get sinceSeekMs => _sinceSeek.elapsedMilliseconds;

  void seek(int us) {
    _sinceSeek.reset();
    lastSample = null;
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
  final startedAt = Stopwatch();

  void setVolume(double v) {
    if ((v - _volume).abs() < 0.02) return;
    _volume = v;
    player.setVolume(v);
  }
}
