// Partida do motor no medidor do Painel (spec 39): ao abrir o app, o ponteiro
// acelera até perto do fim da escala e volta devagar até o valor, com o som do
// motor junto.
import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/preferencia_som.dart';

/// Duração total da partida, igual à do som (`tool/gerar_som_partida.py`).
const duracaoPartida = Duration(milliseconds: 2200);

/// Até onde o ponteiro sobe: perto do fim, sem bater no batente (decisão 1).
const picoPartida = 0.92;

/// Fora do app por mais que isso, a volta conta como abertura (requisito 2).
const ausenciaParaPartida = Duration(minutes: 30);

/// Posição do ponteiro (0 a 1) no instante [t] da partida, terminando em
/// [alvo]. As fases seguem a tabela da spec 39 e a curva de giro do som.
double posicaoPartida(Duration t, double alvo) {
  final s = t.inMicroseconds / Duration.microsecondsPerSecond;
  final fim = alvo.clamp(0.0, 1.0);
  if (s <= 0) return 0;
  // Ignição: o ponteiro treme perto do zero.
  if (s < 0.2) return 0.02 + 0.015 * _tremor(s, 25);
  // Acelera até o pico.
  if (s < 0.9) {
    final x = Curves.easeInOut.transform((s - 0.2) / 0.7);
    return 0.02 + (picoPartida - 0.02) * x;
  }
  // Segura no alto, batendo no corte de giro.
  if (s < 1.0) return picoPartida + 0.008 * _tremor(s, 30);
  // Desce devagar até o valor.
  if (s < 2.2) {
    final x = Curves.easeInOutCubic.transform((s - 1.0) / 1.2);
    return picoPartida + (fim - picoPartida) * x;
  }
  return fim;
}

double _tremor(double s, double hz) => math.sin(2 * math.pi * hz * s);

/// Relógio da regra dos 30 minutos; os testes trocam.
final relogioPartidaProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
);

/// `true` quando a próxima vez que o medidor aparecer deve ter a partida.
///
/// Fica pendente na abertura do app, no login e na volta depois de 30 minutos
/// fora. O medidor do Painel consome com [consumir].
final partidaProvider = NotifierProvider<ControlePartida, bool>(
  ControlePartida.new,
);

class ControlePartida extends Notifier<bool> with WidgetsBindingObserver {
  DateTime? _saiuEm;

  @override
  bool build() {
    final binding = WidgetsBinding.instance;
    binding.addObserver(this);
    ref.onDispose(() => binding.removeObserver(this));
    // Pré-carrega o som para tocar junto com o ponteiro (requisito 12).
    unawaited(ref.read(tocadorPartidaProvider).preparar());
    return true;
  }

  /// Devolve se havia partida pendente e a marca como feita.
  bool consumir() {
    final havia = state;
    if (havia) state = false;
    return havia;
  }

  /// Login: a primeira tela depois dele tem a partida (requisito 1).
  void armar() => state = true;

  @override
  // `state` já é o do Notifier.
  // ignore: avoid_renaming_method_parameters
  void didChangeAppLifecycleState(AppLifecycleState fase) {
    final agora = ref.read(relogioPartidaProvider)();
    switch (fase) {
      case AppLifecycleState.paused || AppLifecycleState.hidden:
        _saiuEm ??= agora;
        // Sair do app durante a partida corta o som.
        unawaited(ref.read(tocadorPartidaProvider).cortar());
      case AppLifecycleState.resumed:
        final saiu = _saiuEm;
        _saiuEm = null;
        if (saiu != null && agora.difference(saiu) >= ausenciaParaPartida) {
          state = true;
        }
      case _:
    }
  }
}

/// Toca o som da partida. Falhas nunca chegam à tela (requisito 14).
abstract class TocadorPartida {
  Future<void> preparar();
  Future<void> tocar();

  /// Para o som com uma redução de volume de 150 ms.
  Future<void> cortar();
}

/// Sem som: testes e plataformas sem áudio.
class TocadorMudo implements TocadorPartida {
  const TocadorMudo();
  @override
  Future<void> preparar() async {}
  @override
  Future<void> tocar() async {}
  @override
  Future<void> cortar() async {}
}

final tocadorPartidaProvider = Provider<TocadorPartida>((ref) {
  if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) {
    return const TocadorMudo();
  }
  final tocador = TocadorPartidaAudio();
  ref.onDispose(tocador.descartar);
  return tocador;
});

class TocadorPartidaAudio implements TocadorPartida {
  static const _arquivo = 'sons/partida.m4a';
  static const _volume = 0.6; // moderado (requisito 9)
  static const _canal = MethodChannel('com.emplakey.app/audio');

  AudioPlayer? _player;
  Future<void>? _preparo;
  bool _tocando = false;
  int _geracao = 0;

  // Sem tirar a música do usuário e respeitando o silencioso (requisitos 10
  // e 11): no iOS a categoria ambient obedece à chave de silencioso e mistura
  // com o que estiver tocando; no Android, o uso "sonificação" vai pelo fluxo
  // de sons do sistema, mudo no silencioso e no vibrar, sem pedir foco.
  static final _contexto = AudioContext(
    iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
    android: const AudioContextAndroid(
      contentType: AndroidContentType.sonification,
      usageType: AndroidUsageType.assistanceSonification,
      audioFocus: AndroidAudioFocus.none,
    ),
  );

  @override
  Future<void> preparar() => _preparo ??= _preparar();

  Future<void> _preparar() async {
    try {
      final player = AudioPlayer();
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setAudioContext(_contexto);
      await player.setVolume(_volume);
      await player.setSource(AssetSource(_arquivo));
      _player = player;
    } catch (e) {
      debugPrint('Som da partida indisponível: $e');
    }
  }

  @override
  Future<void> tocar() async {
    try {
      await preparar();
      final player = _player;
      if (player == null || await _emLigacao()) return;
      _geracao++;
      await player.setAudioContext(_contexto);
      await player.setVolume(_volume);
      await player.seek(Duration.zero);
      await player.resume();
      _tocando = true;
    } catch (e) {
      debugPrint('Som da partida não tocou: $e');
    }
  }

  @override
  Future<void> cortar() async {
    final player = _player;
    if (player == null || !_tocando) return;
    _tocando = false;
    final geracao = _geracao;
    try {
      for (var i = 5; i >= 0; i--) {
        // Um novo toque durante a redução assume o volume.
        if (geracao != _geracao) return;
        await player.setVolume(_volume * i / 6);
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      if (geracao != _geracao) return;
      await player.stop();
      await player.setVolume(_volume);
    } catch (e) {
      debugPrint('Som da partida não parou: $e');
    }
  }

  /// No Android, o fluxo de sons do sistema tocaria durante uma ligação.
  Future<bool> _emLigacao() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _canal.invokeMethod<bool>('emLigacao') ?? false;
    } catch (_) {
      return false;
    }
  }

  void descartar() => _player?.dispose();
}

/// Toca o som se a chave "Som do motor ao abrir o app" estiver ligada.
void tocarSomDaPartida(WidgetRef ref) {
  if (!ref.read(somPartidaProvider)) return;
  unawaited(ref.read(tocadorPartidaProvider).tocar());
}

/// Chave da aba "Mais", seção "Som" (requisito 15). Ligar toca uma amostra.
class ChaveSomPartida extends ConsumerWidget {
  const ChaveSomPartida({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ligado = ref.watch(somPartidaProvider);
    return SwitchListTile(
      secondary: const Icon(Icons.volume_up_outlined),
      title: const Text('Som do motor ao abrir o app'),
      subtitle: const Text(
        'O medidor do Painel acelera com som quando você abre o app.',
      ),
      value: ligado,
      onChanged: (novo) async {
        await ref.read(somPartidaProvider.notifier).escolher(novo);
        final tocador = ref.read(tocadorPartidaProvider);
        unawaited(novo ? tocador.tocar() : tocador.cortar());
      },
    );
  }
}
