import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fvp/fvp.dart';

import 'app/app.dart';
import 'data/saved_drawings_store.dart';
import 'services/ad_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // H.264: prefer device hardware (MediaCodec). FFmpeg fallback for VP8 WebM alpha.
  registerWith(options: {
    'video.decoders': ['auto', 'FFmpeg'],
  });

  // Load any previously saved drawings from device storage before the UI shows.
  await SavedDrawingsStore.initialize();

  // Lock to landscape for drawing experience.
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  // Global session: iOS must allow mixing so muted [VideoPlayer] on mode select
  // does not permanently duck/stop [AudioService] menu BGM; Android/Windows use
  // defaults. Per-player contexts in [AudioService] still apply on each play().
  await AudioPlayer.global.setAudioContext(
    AudioContext(
      iOS: AudioContextIOS(
        options: const {AVAudioSessionOptions.mixWithOthers},
      ),
    ),
  );

  // No-op placeholder — keep disabled for child-directed / Families builds unless
  // you have a compliant, reviewed ad or IAP strategy (see [AdService]).
  await AdService.initialize();

  runApp(const ChukkysDrawingBookApp());
}
