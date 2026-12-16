import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Onde fica guardada a chave "Som do motor ao abrir o app" (spec 39). Fica
/// no aparelho, como o tema: cada aparelho tem a sua (decisão 6).
abstract class ArmazenamentoSom {
  Future<bool> ler();
  Future<void> gravar(bool ligado);
}

class ArmazenamentoSomSeguro implements ArmazenamentoSom {
  const ArmazenamentoSomSeguro([this._storage = const FlutterSecureStorage()]);

  static const _chave = 'som_partida';
  final FlutterSecureStorage _storage;

  @override
  Future<bool> ler() async {
    try {
      // Ligada por padrão (requisito 16).
      return await _storage.read(key: _chave) != 'desligado';
    } catch (_) {
      return true;
    }
  }

  @override
  Future<void> gravar(bool ligado) async {
    try {
      await _storage.write(key: _chave, value: ligado ? 'ligado' : 'desligado');
    } catch (_) {}
  }
}

class ArmazenamentoSomMemoria implements ArmazenamentoSom {
  ArmazenamentoSomMemoria([this.valor = true]);

  bool valor;

  @override
  Future<bool> ler() async => valor;

  @override
  Future<void> gravar(bool ligado) async => valor = ligado;
}

final armazenamentoSomProvider = Provider<ArmazenamentoSom>(
  (ref) => const ArmazenamentoSomSeguro(),
);

/// Lida antes do `runApp` (o `main` sobrescreve), para a partida da abertura
/// já saber se toca o som.
final somInicialProvider = Provider<bool>((ref) => true);

final somPartidaProvider = NotifierProvider<SomPartidaNotifier, bool>(
  SomPartidaNotifier.new,
);

class SomPartidaNotifier extends Notifier<bool> {
  @override
  bool build() => ref.watch(somInicialProvider);

  Future<void> escolher(bool ligado) async {
    state = ligado;
    await ref.read(armazenamentoSomProvider).gravar(ligado);
  }
}
