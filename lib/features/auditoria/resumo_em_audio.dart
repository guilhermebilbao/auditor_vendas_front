import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/erros.dart';
import 'auditoria_repo.dart';
import 'voz.dart';

/// Botão "Ouvir resumo" do Plano de ação, ligado ao repositório e à voz do
/// aparelho (spec 27, etapa 2).
class BotaoResumoEmAudio extends ConsumerWidget {
  const BotaoResumoEmAudio({
    super.key,
    required this.auditoriaId,
    this.roteiro,
  });

  final int auditoriaId;

  /// `roteiro_audio` da auditoria: com ele, o áudio toca sem rede.
  final String? roteiro;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(auditoriaRepoProvider);
    return ResumoEmAudio(
      roteiroInicial: roteiro,
      buscarRoteiro: () => repo.roteiroAudio(auditoriaId),
      voz: ref.watch(vozProvider),
    );
  }
}

enum _Estado { parado, preparando, falando, pausado }

/// Controles do resumo em áudio. O roteiro vem do servidor no primeiro toque
/// e fica guardado; a fala para ao sair da tela, ao trocar de aba e quando o
/// app vai para o segundo plano. Ouvir não marca o feedback como entregue.
class ResumoEmAudio extends StatefulWidget {
  const ResumoEmAudio({
    super.key,
    required this.buscarRoteiro,
    required this.voz,
    this.roteiroInicial,
  });

  final Future<String> Function() buscarRoteiro;
  final Voz voz;
  final String? roteiroInicial;

  @override
  State<ResumoEmAudio> createState() => _ResumoEmAudioState();
}

class _ResumoEmAudioState extends State<ResumoEmAudio> {
  late String? _roteiro = widget.roteiroInicial;
  var _estado = _Estado.parado;
  Object? _erro;
  bool _indisponivel = false;
  bool _semVoz = false;
  bool _textoAberto = false;
  late final AppLifecycleListener _ciclo;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(onHide: _parar);
  }

  @override
  void dispose() {
    _ciclo.dispose();
    widget.voz.aoTerminar = null;
    if (_estado == _Estado.falando || _estado == _Estado.pausado) {
      widget.voz.parar();
    }
    super.dispose();
  }

  Future<void> _ouvir() async {
    setState(() => _erro = null);
    var roteiro = _roteiro;
    if (roteiro == null) {
      setState(() => _estado = _Estado.preparando);
      try {
        roteiro = await widget.buscarRoteiro();
      } catch (e) {
        if (!mounted) return;
        setState(() {
          _estado = _Estado.parado;
          if (e is ApiException && e.codigo == 'IA_INDISPONIVEL') {
            _indisponivel = true; // volta na próxima abertura da tela
          } else {
            _erro = e;
          }
        });
        return;
      }
      if (!mounted) return;
      _roteiro = roteiro;
    }

    final temVoz = await widget.voz.preparar();
    if (!mounted) return;
    if (!temVoz) {
      setState(() {
        _estado = _Estado.parado;
        _semVoz = true;
        _textoAberto = true;
      });
      return;
    }
    await _falar(roteiro);
  }

  Future<void> _falar(String roteiro) async {
    widget.voz.aoTerminar = () {
      if (mounted) setState(() => _estado = _Estado.parado);
    };
    setState(() => _estado = _Estado.falando);
    await widget.voz.falar(roteiro);
  }

  Future<void> _pausar() async {
    setState(() => _estado = _Estado.pausado);
    await widget.voz.pausar();
  }

  void _parar() {
    if (_estado != _Estado.falando && _estado != _Estado.pausado) return;
    widget.voz.parar();
    if (mounted) setState(() => _estado = _Estado.parado);
  }

  @override
  Widget build(BuildContext context) {
    if (_indisponivel) return const SizedBox.shrink();
    final tema = Theme.of(context);
    final roteiro = _roteiro;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _controles(tema),
          if (_erro case final erro?) _avisoDeErro(tema, erro),
          if (_semVoz) _avisoSemVoz(tema),
          if (roteiro != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => setState(() => _textoAberto = !_textoAberto),
                icon: Icon(
                  _textoAberto ? Icons.expand_less : Icons.expand_more,
                  size: 18,
                ),
                label: Text(
                  _textoAberto
                      ? 'Esconder o texto do resumo'
                      : 'Ver o texto do resumo',
                ),
              ),
            ),
          if (roteiro != null && _textoAberto)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tema.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(roteiro),
            ),
        ],
      ),
    );
  }

  Widget _controles(ThemeData tema) {
    switch (_estado) {
      case _Estado.parado:
        return FilledButton.icon(
          onPressed: _ouvir,
          icon: const Icon(Icons.play_arrow),
          label: const Text('Ouvir resumo'),
        );
      case _Estado.preparando:
        return const FilledButton(
          onPressed: null,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 10),
              Text('Preparando o resumo…'),
            ],
          ),
        );
      case _Estado.falando:
      case _Estado.pausado:
        final falando = _estado == _Estado.falando;
        return Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: falando ? _pausar : () => _falar(_roteiro!),
                icon: Icon(falando ? Icons.pause : Icons.play_arrow),
                label: Text(falando ? 'Pausar' : 'Continuar'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: _parar,
              icon: const Icon(Icons.stop),
              label: const Text('Parar'),
            ),
            const SizedBox(width: 12),
            Text(
              '~${duracaoEstimada(_roteiro!)} s',
              style: tema.textTheme.bodySmall,
            ),
          ],
        );
    }
  }

  Widget _avisoDeErro(ThemeData tema, Object erro) {
    final codigo = erro is ApiException ? erro.codigo : null;
    // As mensagens vêm do código, nunca do texto do servidor (F01, item 10).
    final mensagem = switch (codigo) {
      'LIMITE_EXCEDIDO' || 'AUDITORIA_SEM_PLANO' => mensagemDoErro(erro),
      _ => 'Não consegui preparar o resumo agora.',
    };
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              mensagem,
              style: TextStyle(color: tema.colorScheme.error),
            ),
          ),
          if (codigo != 'AUDITORIA_SEM_PLANO')
            TextButton(onPressed: _ouvir, child: const Text('Tentar de novo')),
        ],
      ),
    );
  }

  Widget _avisoSemVoz(ThemeData tema) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Este aparelho não tem voz em português instalada.',
          style: TextStyle(color: tema.colorScheme.error),
        ),
        TextButton.icon(
          onPressed: () {
            setState(() => _semVoz = false);
            widget.voz.abrirConfiguracoes();
          },
          icon: const Icon(Icons.settings_voice, size: 18),
          label: const Text('Abrir configurações de voz'),
        ),
      ],
    ),
  );
}

/// Segundos aproximados de fala, de 5 em 5, a cerca de 2,6 palavras por
/// segundo na velocidade usada.
int duracaoEstimada(String texto) {
  final palavras = texto.split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
  final segundos = palavras.length / 2.6;
  return ((segundos / 5).round() * 5).clamp(5, 600);
}
