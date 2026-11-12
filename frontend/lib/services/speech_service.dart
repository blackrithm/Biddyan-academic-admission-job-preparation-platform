import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

enum SpeechGender { male, female, neutral }

class SpeechSegment {
  const SpeechSegment({required this.text, this.gender = SpeechGender.neutral});

  final String text;
  final SpeechGender gender;
}

class SpeechPlaybackService extends ChangeNotifier {
  SpeechPlaybackService._();

  static final instance = SpeechPlaybackService._();

  final FlutterTts _tts = FlutterTts();
  Future<void>? _initialization;
  int _playbackId = 0;
  bool _isSpeaking = false;
  String? _errorMessage;

  bool get isSpeaking => _isSpeaking;
  String? get errorMessage => _errorMessage;

  Future<void> _initialize() async {
    await _tts.awaitSpeakCompletion(true);
    await _tts.setSpeechRate(0.47);
    await _tts.setVolume(1.0);
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      await _tts.setAudioAttributesForNavigation();
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      await _tts.setSharedInstance(true);
      await _tts.setIosAudioCategory(
        IosTextToSpeechAudioCategory.playback,
        const [
          IosTextToSpeechAudioCategoryOptions.mixWithOthers,
          IosTextToSpeechAudioCategoryOptions.duckOthers,
        ],
        IosTextToSpeechAudioMode.spokenAudio,
      );
    }
    _tts.setStartHandler(() {
      _isSpeaking = true;
      notifyListeners();
    });
    _tts.setErrorHandler((message) {
      _errorMessage = message;
      _isSpeaking = false;
      notifyListeners();
    });
    _tts.setCancelHandler(() {
      _isSpeaking = false;
      notifyListeners();
    });
  }

  Future<void> _ensureInitialized() => _initialization ??= _initialize();

  Future<void> speakText(
    String text, {
    SpeechGender gender = SpeechGender.neutral,
  }) =>
      speakAll([SpeechSegment(text: text, gender: gender)]);

  Future<void> speakAll(List<SpeechSegment> segments) async {
    final textSegments = segments
        .map((segment) => SpeechSegment(
              text: _cleanText(segment.text),
              gender: segment.gender,
            ))
        .where((segment) => segment.text.isNotEmpty)
        .toList();
    if (textSegments.isEmpty) return;

    final playbackId = ++_playbackId;
    _errorMessage = null;
    await _ensureInitialized();
    await _tts.stop();
    if (playbackId != _playbackId) return;

    try {
      final hasBengali = textSegments.any(_containsBengali);
      final bengaliLocale = hasBengali ? await _resolveBengaliLocale() : null;
      if (hasBengali && bengaliLocale == null) {
        _errorMessage = kIsWeb
            ? 'এই ব্রাউজারে বাংলা TTS voice নেই। Bengali speech voice যোগ করে পেজ reload করুন।'
            : 'এই ডিভাইসে বাংলা TTS voice নেই। Bengali speech voice install করে আবার চেষ্টা করুন।';
        notifyListeners();
        return;
      }
      await _setWakelock(true);
      _isSpeaking = true;
      notifyListeners();
      for (final segment in textSegments) {
        if (playbackId != _playbackId) break;
        await _configureSegment(segment, bengaliLocale: bengaliLocale);
        if (playbackId != _playbackId) break;
        await _tts.speak(segment.text, focus: true);
      }
    } catch (error) {
      _errorMessage = error is StateError
          ? error.message.toString()
          : error.toString().replaceFirst(
              RegExp(r'^(Exception|Error):\s*'),
              '',
            );
    } finally {
      if (playbackId == _playbackId) {
        await _setWakelock(false);
        _isSpeaking = false;
        notifyListeners();
      }
    }
  }

  Future<void> stop() async {
    ++_playbackId;
    try {
      await _tts.stop();
    } catch (_) {
      // The platform may not have initialized a speech session yet.
    }
    await _setWakelock(false);
    _isSpeaking = false;
    notifyListeners();
  }

  Future<String?> _resolveBengaliLocale() async {
    for (var attempt = 0; attempt < 4; attempt++) {
      try {
        if (await _tts.isLanguageAvailable('bn-BD') == true) return 'bn-BD';
      } catch (_) {
        // Continue to browser-specific Bengali locale discovery.
      }

      if (kIsWeb) {
        try {
          final languages = await _tts.getLanguages as List<dynamic>;
          for (final language in languages) {
            final locale = language.toString();
            if (locale.toLowerCase() == 'bn' ||
                locale.toLowerCase().startsWith('bn-')) {
              return locale;
            }
          }
        } catch (_) {
          // Voices can be unavailable briefly while the browser initializes.
        }
        if (attempt < 3) {
          await Future<void>.delayed(const Duration(milliseconds: 150));
        }
      } else {
        return null;
      }
    }
    return null;
  }

  Future<void> _configureSegment(
    SpeechSegment segment, {
    required String? bengaliLocale,
  }) async {
    final isBangla = _containsBengali(segment);
    final candidates = isBangla
        ? [bengaliLocale ?? 'bn-BD']
        : const ['en-US', 'en-GB', 'en-AU', 'en'];
    var selectedLocale = candidates.first;
    for (final locale in candidates) {
      try {
        if (await _tts.isLanguageAvailable(locale) == true) {
          selectedLocale = locale;
          break;
        }
      } catch (_) {
        // Continue through locale fallbacks.
      }
    }
    await _tts.setLanguage(selectedLocale);

    await _setGenderedVoice(selectedLocale, segment.gender);
    await _tts.setPitch(switch (segment.gender) {
      SpeechGender.female => 1.4,
      SpeechGender.male => 0.9,
      SpeechGender.neutral => 1.0,
    });
  }

  Future<void> _setWakelock(bool enabled) async {
    try {
      if (enabled) {
        await WakelockPlus.enable();
      } else {
        await WakelockPlus.disable();
      }
    } catch (_) {
      // Speech should remain available if a platform has no wakelock support.
    }
  }

  bool _containsBengali(SpeechSegment segment) =>
      RegExp(r'[\u0980-\u09FF]').hasMatch(segment.text);

  String _cleanText(String text) => text
      .replaceAll(RegExp(r'[\u0000-\u0008\u000B\u000C\u000E-\u001F]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  Future<bool> _setGenderedVoice(String locale, SpeechGender gender) async {
    if (gender == SpeechGender.neutral || kIsWeb) return false;
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS &&
        defaultTargetPlatform != TargetPlatform.macOS) {
      return false;
    }
    try {
      final voices = await _tts.getVoices as List<dynamic>;
      final wanted = gender == SpeechGender.female ? 'female' : 'male';
      final matches = voices.whereType<Map>().where((voice) {
        final voiceLocale = voice['locale']?.toString().toLowerCase() ?? '';
        final localeMatches = voiceLocale == locale.toLowerCase() ||
            voiceLocale.startsWith('${locale.split('-').first.toLowerCase()}-');
        final voiceGender = voice['gender']?.toString().toLowerCase() ?? '';
        final voiceName = voice['name']?.toString().toLowerCase() ?? '';
        final genderMatches = voiceGender.contains(wanted) ||
            voiceName.contains(wanted) ||
            (gender == SpeechGender.female &&
                voiceName.contains('woman')) ||
            (gender == SpeechGender.male && voiceName.contains('man'));
        return localeMatches && genderMatches;
      }).toList();
      if (matches.isEmpty) return false;

      final voice = matches.first;
      final name = voice['name']?.toString();
      final voiceLocale = voice['locale']?.toString();
      final identifier = voice['identifier']?.toString();
      final config = <String, String>{
        if (name != null && name.isNotEmpty) 'name': name,
        if (voiceLocale != null && voiceLocale.isNotEmpty)
          'locale': voiceLocale,
        if (identifier != null && identifier.isNotEmpty)
          'identifier': identifier,
      };
      if (config.isEmpty) return false;
      await _tts.setVoice(config);
      return true;
    } catch (_) {
      return false;
    }
  }
}