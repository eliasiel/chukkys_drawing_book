import 'package:chukkys_drawing_book/services/audio_service.dart';
import 'package:mocktail/mocktail.dart';

/// For widget tests — no real [AudioPlayer] / platform channels.
class MockAudioService extends Mock implements AudioService {}
