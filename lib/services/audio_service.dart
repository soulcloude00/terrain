import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class AudioService {
  static final AudioService _instance = AudioService._internal();

  factory AudioService() {
    return _instance;
  }

  AudioService._internal();

  final AudioPlayer _player = AudioPlayer();

  // Cache players for frequent sounds (polyphony)
  final List<AudioPlayer> _pool = [];

  Future<void> init() async {
    // Preload sounds if possible or needed
    await _player.setReleaseMode(ReleaseMode.stop);
  }

  Future<void> playFootstep() async {
    await _playSound('audio/step.mp3', volume: 0.3);
  }

  Future<void> playRadarPing() async {
    await _playSound('audio/radar.mp3', volume: 0.6);
  }

  Future<void> playLevelUp() async {
    await _playSound('audio/levelup.mp3', volume: 1.0);
  }

  Future<void> playUiBlip() async {
    await _playSound('audio/ui_open.mp3', volume: 0.4);
  }

  Future<void> _playSound(String assetPath, {double volume = 0.5}) async {
    try {
      // Use fire-and-forget for UI/Game sounds
      // For a real game, we'd use a pool or Soundpool for lower latency
      // AudioPlayer is okay for beta

      // We create a new player for overlapping sounds if needed,
      // but to keep it simple and resource friendly, let's try a simple strategy first:

      final player = AudioPlayer();
      await player.setVolume(volume);
      await player.play(AssetSource(assetPath));

      // Auto dispose logic could go here, but AudioPlayer handles it reasonably well in stop mode
      player.onPlayerComplete.listen((event) {
        player.dispose();
      });
    } catch (e) {
      // Suppress missing asset errors for now
      // debugPrint("Audio Error ($assetPath): $e");
    }
  }
}
