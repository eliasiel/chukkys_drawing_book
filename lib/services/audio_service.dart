import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';

import '../core/constants/asset_paths.dart';
import '../core/utils/app_log.dart';

/// Wraps [AudioPlayer] with lifecycle-aware helpers.
/// “Mute” affects **looping BGM only** ([play]); [playSfx] always runs when called.
class AudioService {
  final AudioPlayer _player = AudioPlayer();
  final AudioPlayer _sfxPlayer = AudioPlayer();
  /// When true, [play] does not start/resume BGM; SFX is unchanged.
  bool _muted = false;
  bool _sfxLowLatencyReady = false;

  // Track the last played source so we can re-play after stop.
  String? _lastAssetPath;
  double _lastVolume = 0.5;

  /// When true, the next [playIntroMenuForNavigationLayer] restarts intro music
  /// (set from [notifyExitedDrawingCanvas] only).
  bool _restartIntroAfterCanvasExit = false;

  /// True when background music is silenced (toolbar note); SFX may still play.
  bool get isMuted => _muted;

  /// Looping music: media stream + gain so playback is heard on real devices.
  static AudioContext get _loopMusicContext => AudioContext(
        android: const AudioContextAndroid(
          contentType: AndroidContentType.music,
          usageType: AndroidUsageType.media,
          audioFocus: AndroidAudioFocus.gain,
          isSpeakerphoneOn: false,
          stayAwake: false,
        ),
      );

  /// Short UI / brush SFX ((game, sonification) with proper focus.
  static AudioContext get _sfxContext => AudioContext(
        android: const AudioContextAndroid(
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.game,
          audioFocus: AndroidAudioFocus.gainTransientMayDuck,
          isSpeakerphoneOn: false,
          stayAwake: false,
        ),
      );

  Future<void> play(String assetPath, {double volume = 0.5}) async {
    _lastAssetPath = assetPath;
    _lastVolume = volume;
    if (_muted) {
      try {
        await _player.stop();
      } catch (_) {}
      return;
    }
    try {
      await _player.stop();
      await _player.setAudioContext(_loopMusicContext);
      await _player.setReleaseMode(ReleaseMode.loop);

      // Android: [AssetSource] + looping background music sometimes hits
      // MEDIA_ERROR_UNKNOWN {what:-38} (invalid MediaPlayer state). Loading the
      // asset into memory and using [BytesSource] avoids that path.
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final bundlePath = 'assets/$assetPath';
        final data = await rootBundle.load(bundlePath);
        await _player.play(
          BytesSource(data.buffer.asUint8List()),
          volume: volume,
        );
      } else {
        await _player.play(AssetSource(assetPath), volume: volume);
      }
    } catch (e, st) {
      appLog('AudioService.play($assetPath) error', error: e, stackTrace: st);
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        try {
          await _player.stop();
          await _player.setAudioContext(_loopMusicContext);
          await _player.setReleaseMode(ReleaseMode.loop);
          await _player.play(AssetSource(assetPath), volume: volume);
        } catch (e2, st2) {
          appLog('AudioService.play fallback AssetSource', error: e2, stackTrace: st2);
        }
      }
    }
  }

  /// Short UI / drawing feedback — uses a dedicated player so BGM keeps looping.
  ///
  /// WAV/short clips always use [AssetSource]. Raw [BytesSource] for WAV on
  /// Android often fails silently; looping MP3 in [play] still uses bytes on
  /// Android only.
  Future<void> playSfx(String assetPath, {double volume = 0.88}) async {
    try {
      if (!_sfxLowLatencyReady) {
        await _sfxPlayer.setPlayerMode(PlayerMode.lowLatency);
        _sfxLowLatencyReady = true;
      }
      await _sfxPlayer.stop();
      await _sfxPlayer.setAudioContext(_sfxContext);
      await _sfxPlayer.setReleaseMode(ReleaseMode.release);
      await _sfxPlayer.play(AssetSource(assetPath), volume: volume);
    } catch (e, st) {
      appLog('AudioService.playSfx($assetPath) error', error: e, stackTrace: st);
    }
  }

  void playCanvasUiTap() => playSfx(AssetPaths.sfxCanvasUiTap);

  void playMenuUiTap() => playSfx(AssetPaths.sfxMenuUiTap);

  /// Intro / menu music from the beginning — use when landing on mode selection.
  Future<void> playIntroMenuMusicRestart({double volume = 0.4}) async {
    await play(AssetPaths.introMusic, volume: volume);
  }

  /// Keeps the intro / menu track if it is already playing; otherwise starts it.
  /// Use under the intro sequence through theme / free-canvas pickers so music
  /// does not restart until the drawing canvas switches to [drawingMusic].
  Future<void> playIntroMenuMusicContinue({double volume = 0.4}) async {
    try {
      if (_lastAssetPath == AssetPaths.introMusic &&
          _player.state == PlayerState.playing) {
        return;
      }
    } catch (_) {}
    await play(AssetPaths.introMusic, volume: volume);
  }

  /// Call when leaving the drawing canvas ([DrawingScreen]). The intro track
  /// ([AssetPaths.introMusic]) then restarts on the next picker screen only.
  void notifyExitedDrawingCanvas() {
    _restartIntroAfterCanvasExit = true;
  }

  /// Mode, theme, and free-canvas pickers: continues intro unless the user
  /// just left the canvas — then [UI_Theme] restarts once.
  Future<void> playIntroMenuForNavigationLayer({double volume = 0.4}) async {
    if (_restartIntroAfterCanvasExit) {
      _restartIntroAfterCanvasExit = false;
      await playIntroMenuMusicRestart(volume: volume);
      return;
    }
    await playIntroMenuMusicContinue(volume: volume);
  }

  Future<void> stop() async {
    try {
      await _player.stop();
    } catch (_) {}
  }

  /// Canvas toolbar note: toggles **background music only**; UI/drawing SFX unchanged.
  Future<void> toggleMute() async {
    _muted = !_muted;
    try {
      if (_muted) {
        await _player.pause();
      } else {
        // resume() only works when the player is in a paused state.
        // If it was stopped for any reason, replay from scratch.
        if (_player.state == PlayerState.paused) {
          await _player.resume();
        } else if (_lastAssetPath != null) {
          await play(_lastAssetPath!, volume: _lastVolume);
        }
      }
    } catch (e) {
      appLog('AudioService.toggleMute error', error: e);
    }
  }

  /// Call this from [WidgetsBindingObserver.didChangeAppLifecycleState].
  void handleLifecycle(AppLifecycleState state) {
    try {
      if (state == AppLifecycleState.paused) {
        _player.pause();
        _sfxPlayer.stop();
      } else if (state == AppLifecycleState.resumed && !_muted) {
        if (_player.state == PlayerState.paused) {
          _player.resume();
        } else if (_lastAssetPath != null) {
          play(_lastAssetPath!, volume: _lastVolume);
        }
      }
    } catch (_) {}
  }

  void dispose() {
    try {
      _player.dispose();
    } catch (_) {}
    try {
      _sfxPlayer.dispose();
    } catch (_) {}
  }
}
