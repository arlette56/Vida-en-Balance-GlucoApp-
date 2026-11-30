import 'package:flutter_tts/flutter_tts.dart';

/// Lectura en voz alta (asistente de voz) en español.
class Voz {
  static final _tts = FlutterTts();
  static bool _listo = false;

  static Future<void> _preparar() async {
    if (_listo) return;
    await _tts.setLanguage('es-MX');
    await _tts.setSpeechRate(0.45); // un poco más lento que lo normal
    await _tts.setVolume(1.0);
    _listo = true;
  }

  /// Lee el texto en voz alta (si ya estaba hablando, empieza de nuevo).
  static Future<void> decir(String texto) async {
    try {
      await _preparar();
      await _tts.stop();
      await _tts.speak(texto);
    } catch (_) {
      // Si el teléfono no tiene voz instalada, simplemente no habla.
    }
  }

  static Future<void> parar() => _tts.stop();
}
