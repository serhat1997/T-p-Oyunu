import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// Ses efektleri + arka plan müziği + titreşim.
/// Sesler `tools/generate_assets.py` ile üretilir (assets/audio/*.wav).
class AudioService {
  AudioService._();
  static final AudioService I = AudioService._();

  static const List<String> _sfxNames = [
    'tap', 'select', 'pour', 'complete', 'win', 'error', 'coin', 'click', 'star', 'spin',
  ];

  final Map<String, List<AudioPlayer>> _pool = {};
  final Map<String, int> _rr = {};
  AudioPlayer? _music;
  bool sfxOn = true;
  bool musicOn = true;
  bool hapticsOn = true;
  bool _ready = false;
  bool _musicPlaying = false;
  bool _suspended = false;

  Future<void> init() async {
    if (_ready) return;
    try {
      await AudioPlayer.global.setAudioContext(AudioContext(
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.ambient,
          options: const {},
        ),
        android: AudioContextAndroid(
          isSpeakerphoneOn: false,
          stayAwake: false,
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.game,
          audioFocus: AndroidAudioFocus.none,
        ),
      ));
    } catch (_) {}
    for (final n in _sfxNames) {
      try {
        final list = <AudioPlayer>[];
        for (int i = 0; i < 2; i++) {
          final p = AudioPlayer();
          await p.setPlayerMode(PlayerMode.lowLatency);
          await p.setReleaseMode(ReleaseMode.stop);
          list.add(p);
        }
        _pool[n] = list;
      } catch (_) {}
    }
    _ready = true;
  }

  void apply({required bool sfx, required bool music, required bool haptics}) {
    sfxOn = sfx;
    hapticsOn = haptics;
    if (music != musicOn) {
      musicOn = music;
      if (musicOn) {
        startMusic();
      } else {
        stopMusic();
      }
    }
  }

  void play(String name, {double volume = 1.0}) {
    if (!sfxOn || !_ready) return;
    final list = _pool[name];
    if (list == null || list.isEmpty) return;
    final i = (_rr[name] ?? 0) % list.length;
    _rr[name] = i + 1;
    final p = list[i];
    try {
      p.play(AssetSource('audio/$name.wav'), volume: volume);
    } catch (_) {}
  }

  Future<void> startMusic() async {
    if (!musicOn || !_ready || _suspended) return;
    try {
      _music ??= AudioPlayer();
      if (_musicPlaying) return;
      await _music!.setReleaseMode(ReleaseMode.loop);
      await _music!.play(AssetSource('audio/music.wav'), volume: 0.28);
      _musicPlaying = true;
    } catch (_) {}
  }

  Future<void> stopMusic() async {
    try {
      await _music?.stop();
    } catch (_) {}
    _musicPlaying = false;
  }

  /// Uygulama arka plana gidince / reklam açılınca.
  Future<void> suspend() async {
    _suspended = true;
    try {
      await _music?.pause();
    } catch (_) {}
    _musicPlaying = false;
  }

  Future<void> resume() async {
    _suspended = false;
    if (!musicOn) return;
    try {
      if (_music != null) {
        await _music!.resume();
        _musicPlaying = true;
      } else {
        await startMusic();
      }
    } catch (_) {}
  }

  void haptic([int level = 0]) {
    if (!hapticsOn) return;
    try {
      if (level <= 0) {
        HapticFeedback.selectionClick();
      } else if (level == 1) {
        HapticFeedback.lightImpact();
      } else if (level == 2) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.heavyImpact();
      }
    } catch (_) {}
  }
}
