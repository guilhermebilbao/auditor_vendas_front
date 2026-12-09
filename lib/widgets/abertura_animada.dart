import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/cores.dart';
import 'logo.dart';

/// Tela de abertura enquanto o app descobre se há sessão.
///
/// A logo fica no mesmo lugar da abertura nativa do Android (centro, 240 de
/// largura), para a troca não dar salto. Embaixo, um medidor da marca acelera
/// e volta em loop. Sem conexão, o medidor dá lugar ao aviso e ao botão.
class AberturaAnimada extends StatelessWidget {
  const AberturaAnimada({super.key, this.aoTentarDeNovo});

  /// Preenchido quando a sessão não pôde ser restaurada por falta de conexão.
  final VoidCallback? aoTentarDeNovo;

  /// Altura reservada acima e abaixo da logo: mantém a logo no centro exato.
  static const _faixa = 120.0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: _faixa),
            const LogoApp(largura: 240),
            SizedBox(
              height: _faixa,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: aoTentarDeNovo == null
                    ? const Padding(
                        key: ValueKey('carregando'),
                        padding: EdgeInsets.only(top: 32),
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: MedidorCarregando(),
                        ),
                      )
                    : Column(
                        key: const ValueKey('sem-conexao'),
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(height: 24),
                          const Text('Sem conexão com o servidor.'),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: aoTentarDeNovo,
                            child: const Text('Tentar de novo'),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Medidor que "acelera" até perto do fim e volta, em loop, como indicador de
/// carregamento. Aparece com um leve atraso, para não piscar em aberturas
/// rápidas. Com animações desligadas no aparelho, fica parado no meio.
class MedidorCarregando extends StatefulWidget {
  const MedidorCarregando({super.key, this.tamanho = 56});

  final double tamanho;

  @override
  State<MedidorCarregando> createState() => _MedidorCarregandoState();
}

class _MedidorCarregandoState extends State<MedidorCarregando>
    with TickerProviderStateMixin {
  late final _giro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  late final _entrada = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
  );

  /// Sobe rápido até 90% e desce devagar até 10%: parece um motor acelerando.
  late final Animation<double> _fracao = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 0.1,
        end: 0.9,
      ).chain(CurveTween(curve: Curves.easeOutCubic)),
      weight: 45,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 0.9,
        end: 0.1,
      ).chain(CurveTween(curve: Curves.easeInOutCubic)),
      weight: 55,
    ),
  ]).animate(_giro);

  bool _parado = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _parado = MediaQuery.disableAnimationsOf(context);
    if (_parado) {
      _giro.stop();
      _entrada.value = 1;
    } else if (!_giro.isAnimating) {
      _giro.repeat();
      Future.delayed(const Duration(milliseconds: 250), () {
        if (mounted) _entrada.forward();
      });
    }
  }

  @override
  void dispose() {
    _giro.dispose();
    _entrada.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    return Semantics(
      label: 'Carregando',
      child: FadeTransition(
        opacity: _entrada,
        child: SizedBox.square(
          dimension: widget.tamanho,
          child: AnimatedBuilder(
            animation: _fracao,
            builder: (context, _) => CustomPaint(
              painter: _PintorMedidorCarregando(
                fracao: _parado ? 0.5 : _fracao.value,
                trilho: c.trilhoMedidor,
                arco: c.marca,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Anel em segmentos, aberto embaixo (240°), como o medidor do ícone da marca.
/// Os segmentos até o ponteiro acendem em laranja.
class _PintorMedidorCarregando extends CustomPainter {
  const _PintorMedidorCarregando({
    required this.fracao,
    required this.trilho,
    required this.arco,
  });

  final double fracao;
  final Color trilho;
  final Color arco;

  static const _inicio = math.pi * 5 / 6; // 150°: canto inferior esquerdo
  static const _varredura = math.pi * 4 / 3; // 240°
  static const _segmentos = 5;
  static const _folga = 0.12; // radianos entre segmentos

  @override
  void paint(Canvas canvas, Size size) {
    final espessura = size.width * 0.11;
    final raio = size.width / 2 - espessura / 2;
    final centro = Offset(size.width / 2, size.height / 2);
    final retangulo = Rect.fromCircle(center: centro, radius: raio);
    final tamanhoSegmento =
        (_varredura - _folga * (_segmentos - 1)) / _segmentos;
    final pintura = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = espessura
      ..strokeCap = StrokeCap.butt;

    for (var i = 0; i < _segmentos; i++) {
      final comeco = _inicio + i * (tamanhoSegmento + _folga);
      final posicao = (comeco - _inicio) / _varredura;
      // O segmento acende quando o ponteiro passa do seu começo; o último
      // trecho acende proporcionalmente, para o laranja acompanhar o ponteiro.
      canvas.drawArc(
        retangulo,
        comeco,
        tamanhoSegmento,
        false,
        pintura..color = trilho,
      );
      final aceso = ((fracao - posicao) * _varredura / tamanhoSegmento).clamp(
        0.0,
        1.0,
      );
      if (aceso > 0) {
        canvas.drawArc(
          retangulo,
          comeco,
          tamanhoSegmento * aceso,
          false,
          pintura..color = arco,
        );
      }
    }

    final angulo = _inicio + _varredura * fracao;
    final ponta =
        centro +
        Offset(math.cos(angulo), math.sin(angulo)) * (raio - espessura * 1.4);
    canvas.drawLine(
      centro,
      ponta,
      Paint()
        ..color = arco
        ..strokeWidth = espessura * 0.55
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(centro, espessura * 0.8, Paint()..color = arco);
  }

  @override
  bool shouldRepaint(_PintorMedidorCarregando antigo) =>
      antigo.fracao != fracao || antigo.trilho != trilho || antigo.arco != arco;
}
