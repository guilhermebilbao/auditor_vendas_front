import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Síntese de fala do aparelho para o resumo em áudio (spec 27, etapa 2,
/// item 4). Uma interface para os testes não dependerem do motor real.
abstract class Voz {
  /// Prepara o motor e diz se o aparelho tem voz em português do Brasil.
  Future<bool> preparar();

  /// Começa a falar o texto, ou continua de onde pausou.
  Future<void> falar(String texto);

  Future<void> pausar();

  Future<void> parar();

  /// Chamado quando a fala termina sozinha ou dá erro.
  set aoTerminar(VoidCallback? callback);

  /// Abre as configurações de voz do Android, para instalar o português.
  Future<void> abrirConfiguracoes();
}

final vozProvider = Provider<Voz>((ref) {
  final voz = VozDoAparelho();
  ref.onDispose(voz.parar);
  return voz;
});

/// Motor do Google: fala sem internet quando a voz está baixada.
const motorGoogle = 'com.google.android.tts';

/// Velocidade um pouco acima da normal (0,5 = normal no Android).
const velocidadeDaFala = 0.55;

class VozDoAparelho implements Voz {
  VozDoAparelho() {
    _tts.setCompletionHandler(() => _aoTerminar?.call());
    _tts.setErrorHandler((_) => _aoTerminar?.call());
  }

  final _tts = FlutterTts();
  static const _canal = MethodChannel('com.emplakey.app/voz');
  VoidCallback? _aoTerminar;
  bool? _temVoz;

  @override
  set aoTerminar(VoidCallback? callback) => _aoTerminar = callback;

  @override
  Future<bool> preparar() async {
    if (_temVoz == true) return true;
    try {
      final motores = await _tts.getEngines;
      if (motores is List && motores.contains(motorGoogle)) {
        await _tts.setEngine(motorGoogle);
      }
      final disponivel = await _tts.isLanguageAvailable('pt-BR');
      if (disponivel != true && disponivel != 1) return _temVoz = false;
      await _tts.setLanguage('pt-BR');
      await _tts.setSpeechRate(velocidadeDaFala);
      await _tts.awaitSpeakCompletion(false);
      return _temVoz = true;
    } catch (e) {
      debugPrint('Voz do aparelho indisponível: $e');
      return _temVoz = false;
    }
  }

  // No Android, falar o mesmo texto depois do pause continua de onde parou.
  @override
  Future<void> falar(String texto) => _tts.speak(texto);

  @override
  Future<void> pausar() => _tts.pause();

  @override
  Future<void> parar() => _tts.stop();

  @override
  Future<void> abrirConfiguracoes() async {
    // Depois de instalar a voz, verifica de novo.
    _temVoz = null;
    try {
      await _canal.invokeMethod<void>('abrirConfiguracoes');
    } on PlatformException catch (e) {
      debugPrint('Não abriu as configurações de voz: $e');
    } on MissingPluginException {
      // Fora do Android.
    }
  }
}
