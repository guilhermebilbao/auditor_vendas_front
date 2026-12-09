import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Onde fica guardada a escolha de tema (claro, escuro ou do sistema).
abstract class ArmazenamentoTema {
  Future<ThemeMode> ler();
  Future<void> gravar(ThemeMode modo);
}

class ArmazenamentoTemaSeguro implements ArmazenamentoTema {
  const ArmazenamentoTemaSeguro([this._storage = const FlutterSecureStorage()]);

  static const _chave = 'tema';
  final FlutterSecureStorage _storage;

  @override
  Future<ThemeMode> ler() async {
    try {
      final valor = await _storage.read(key: _chave);
      return ThemeMode.values.firstWhere(
        (m) => m.name == valor,
        orElse: () => ThemeMode.system,
      );
    } catch (_) {
      return ThemeMode.system;
    }
  }

  @override
  Future<void> gravar(ThemeMode modo) async {
    try {
      await _storage.write(key: _chave, value: modo.name);
    } catch (_) {}
  }
}

class ArmazenamentoTemaMemoria implements ArmazenamentoTema {
  ArmazenamentoTemaMemoria([this.valor = ThemeMode.system]);

  ThemeMode valor;

  @override
  Future<ThemeMode> ler() async => valor;

  @override
  Future<void> gravar(ThemeMode modo) async => valor = modo;
}

final armazenamentoTemaProvider = Provider<ArmazenamentoTema>(
  (ref) => const ArmazenamentoTemaSeguro(),
);

/// Tema lido antes do `runApp` (o `main` sobrescreve), para a primeira tela já
/// abrir no tema escolhido, sem piscar.
final temaInicialProvider = Provider<ThemeMode>((ref) => ThemeMode.system);

final temaProvider = NotifierProvider<TemaNotifier, ThemeMode>(
  TemaNotifier.new,
);

class TemaNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.watch(temaInicialProvider);

  Future<void> escolher(ThemeMode modo) async {
    state = modo;
    await ref.read(armazenamentoTemaProvider).gravar(modo);
  }
}

/// Seletor da aba "Mais": Automático (segue o aparelho), Claro ou Escuro.
class SeletorTema extends ConsumerWidget {
  const SeletorTema({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final modo = ref.watch(temaProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: SizedBox(
        width: double.infinity,
        child: SegmentedButton<ThemeMode>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
              value: ThemeMode.system,
              icon: Icon(Icons.brightness_auto_outlined),
              label: Text('Automático'),
            ),
            ButtonSegment(
              value: ThemeMode.light,
              icon: Icon(Icons.light_mode_outlined),
              label: Text('Claro'),
            ),
            ButtonSegment(
              value: ThemeMode.dark,
              icon: Icon(Icons.dark_mode_outlined),
              label: Text('Escuro'),
            ),
          ],
          selected: {modo},
          onSelectionChanged: (s) =>
              ref.read(temaProvider.notifier).escolher(s.first),
        ),
      ),
    );
  }
}
