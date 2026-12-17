import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/formatos.dart';

/// Gráfico de radar das notas médias por critério (spec 40). Com os 6
/// critérios do vendedor, é um hexágono. Escala fixa de 0 a 10, para que os
/// gráficos de vendedores diferentes possam ser comparados.
///
/// Desenhado à mão, e não com o `RadarChart` do fl_chart, porque ele ajusta a
/// escala pelos dados e não tem linha tracejada para a [referencia].
class HexagonoNotas extends StatelessWidget {
  const HexagonoNotas({
    super.key,
    required this.notas,
    required this.nome,
    this.referencia,
    this.rotuloReferencia = 'Média da equipe',
    this.eixos = criterios,
    this.alturaMaxima = 280,
  });

  /// Notas do vendedor por critério; nula fica no centro e aparece como "—".
  final Map<String, double?> notas;

  /// Nome do vendedor, para a legenda.
  final String nome;

  /// Notas de comparação (a média da equipe), desenhadas só como contorno
  /// tracejado. Nula: sem contorno e sem item na legenda.
  final Map<String, double?>? referencia;
  final String rotuloReferencia;

  /// Critérios na ordem dos vértices, o primeiro no topo e o resto no
  /// sentido horário.
  final Map<String, String> eixos;
  final double alturaMaxima;

  static const notaMaxima = 10.0;
  static const aneis = 5;
  static const _linhas = 3;
  static const escalaMaximaRotulos = 1.2;

  /// Texto do leitor de tela: o gráfico lido como uma lista.
  String descricao() {
    final partes = <String>[
      for (final e in eixos.entries)
        [
          '${e.value} ${formatarNota(notas[e.key])}',
          if (referencia != null)
            '${rotuloReferencia.toLowerCase()} '
                '${formatarNota(referencia![e.key])}',
        ].join(', '),
    ];
    return 'Gráfico hexagonal das notas. ${partes.join('. ')}.';
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final ref = referencia;
    return Semantics(
      container: true,
      label: descricao(),
      child: ExcludeSemantics(
        child: Column(
          children: [
            LayoutBuilder(
              builder: (context, restricoes) =>
                  _grafico(context, restricoes.maxWidth),
            ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 4,
              children: [
                _ItemLegenda(
                  rotulo: nome,
                  amostra: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: cores.primary.withValues(alpha: 0.35),
                      border: Border.all(color: cores.primary, width: 1.5),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                if (ref != null)
                  _ItemLegenda(
                    rotulo: rotuloReferencia,
                    amostra: CustomPaint(
                      size: const Size(16, 12),
                      painter: _PintorTraco(cores.outline),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _grafico(BuildContext context, double largura) {
    final tema = Theme.of(context);
    final cores = tema.colorScheme;
    // Os rótulos em volta do gráfico crescem só até 1,2x: com mais, os da
    // mesma lateral se sobrepõem no celular. A legenda segue a letra do
    // aparelho, e o leitor de tela lê o gráfico inteiro pela [descricao].
    final escala = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: escalaMaximaRotulos);
    final estilo = tema.textTheme.bodySmall ?? const TextStyle(fontSize: 12);

    final chaves = eixos.keys.toList();
    final n = chaves.length;
    TextSpan rotulo(int i) => TextSpan(
      style: estilo,
      children: [
        TextSpan(text: '${eixos[chaves[i]]} '),
        TextSpan(
          text: formatarNota(notas[chaves[i]]),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    );

    // Espaço dos rótulos: ao lado dos vértices laterais, e acima e abaixo dos
    // vértices do topo e da base, medidos com a letra do aparelho.
    // Os laterais têm ao menos a largura da palavra mais longa, para não
    // quebrar no meio de "Qualificação".
    final palavra = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: escala,
    );
    var maiorPalavra = 0.0;
    for (final nome in eixos.values) {
      for (final p in nome.split(' ')) {
        palavra
          ..text = TextSpan(text: p, style: estilo)
          ..layout();
        maiorPalavra = math.max(maiorPalavra, palavra.width);
      }
    }
    palavra.dispose();
    final larguraRotulo = math
        .max(largura * 0.28, maiorPalavra + 2)
        .clamp(60.0, math.max(60.0, largura * 0.36))
        .toDouble();
    final larguraCentral = math.min(largura, larguraRotulo * 1.6);
    double alturaDe(int i) {
      final p = TextPainter(
        text: rotulo(i),
        textDirection: Directionality.of(context),
        textScaler: escala,
        maxLines: _linhas,
        ellipsis: '…',
      )..layout(maxWidth: larguraCentral);
      final h = p.height;
      p.dispose();
      return h + 6;
    }

    // Com 6 eixos, o topo é o 0 e a base é o 3; com outro número ímpar não há
    // vértice na base.
    final alturaTopo = alturaDe(0);
    final alturaBase = n.isEven ? alturaDe(n ~/ 2) : alturaTopo;
    final raioPelaLargura =
        (largura / 2 - larguraRotulo - 6) / math.cos(math.pi / 6);
    final raioPelaAltura = (alturaMaxima - alturaTopo - alturaBase) / 2;
    final raio = math.max(
      40.0,
      math.min(raioPelaLargura, math.min(raioPelaAltura, 110.0)),
    );
    final altura = 2 * raio + alturaTopo + alturaBase;
    final centro = Offset(largura / 2, alturaTopo + raio);

    Offset vertice(int i, double fracao) {
      final angulo = -math.pi / 2 + 2 * math.pi * i / n;
      return centro +
          Offset(math.cos(angulo), math.sin(angulo)) * (raio * fracao);
    }

    final rotulos = <Widget>[];
    for (var i = 0; i < n; i++) {
      final v = vertice(i, 1);
      final texto = Text.rich(
        rotulo(i),
        textScaler: escala,
        maxLines: _linhas,
        overflow: TextOverflow.ellipsis,
        textAlign: _alinhamento(v.dx - centro.dx),
      );
      final dx = v.dx - centro.dx;
      final dy = v.dy - centro.dy;
      if (dx.abs() < 1) {
        // Topo ou base: centralizado, acima ou abaixo do vértice.
        rotulos.add(
          Positioned(
            left: v.dx - larguraCentral / 2,
            width: larguraCentral,
            top: dy < 0 ? v.dy - 4 : v.dy + 4,
            child: FractionalTranslation(
              translation: Offset(0, dy < 0 ? -1 : 0),
              child: texto,
            ),
          ),
        );
      } else {
        rotulos.add(
          Positioned(
            left: dx > 0 ? v.dx + 6 : v.dx - 6 - larguraRotulo,
            width: larguraRotulo,
            top: v.dy,
            child: FractionalTranslation(
              translation: const Offset(0, -0.5),
              child: texto,
            ),
          ),
        );
      }
    }

    return SizedBox(
      width: largura,
      height: altura,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _PintorHexagono(
                vertice: vertice,
                lados: n,
                notas: [for (final k in chaves) notas[k]],
                referencia: referencia == null
                    ? null
                    : [for (final k in chaves) referencia![k]],
                corGrade: cores.outlineVariant,
                corArea: cores.primary,
                corReferencia: cores.outline,
              ),
            ),
          ),
          ...rotulos,
        ],
      ),
    );
  }

  static TextAlign _alinhamento(double dx) {
    if (dx.abs() < 1) return TextAlign.center;
    return dx > 0 ? TextAlign.start : TextAlign.end;
  }
}

class _ItemLegenda extends StatelessWidget {
  const _ItemLegenda({required this.rotulo, required this.amostra});

  final String rotulo;
  final Widget amostra;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      amostra,
      const SizedBox(width: 6),
      Flexible(
        child: Text(rotulo, style: Theme.of(context).textTheme.bodySmall),
      ),
    ],
  );
}

class _PintorHexagono extends CustomPainter {
  _PintorHexagono({
    required this.vertice,
    required this.lados,
    required this.notas,
    required this.referencia,
    required this.corGrade,
    required this.corArea,
    required this.corReferencia,
  });

  final Offset Function(int i, double fracao) vertice;
  final int lados;
  final List<double?> notas;
  final List<double?>? referencia;
  final Color corGrade;
  final Color corArea;
  final Color corReferencia;

  Path _poligono(List<double> fracoes) {
    final p = Path();
    for (var i = 0; i < lados; i++) {
      final v = vertice(i, fracoes[i]);
      i == 0 ? p.moveTo(v.dx, v.dy) : p.lineTo(v.dx, v.dy);
    }
    return p..close();
  }

  static double _fracao(double? nota) =>
      ((nota ?? 0) / HexagonoNotas.notaMaxima).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final grade = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = corGrade;
    for (var a = 1; a <= HexagonoNotas.aneis; a++) {
      canvas.drawPath(
        _poligono(List.filled(lados, a / HexagonoNotas.aneis)),
        grade,
      );
    }
    final centro = vertice(0, 0);
    for (var i = 0; i < lados; i++) {
      canvas.drawLine(centro, vertice(i, 1), grade);
    }

    final area = _poligono([for (final n in notas) _fracao(n)]);
    canvas.drawPath(
      area,
      Paint()
        ..style = PaintingStyle.fill
        ..color = corArea.withValues(alpha: 0.35),
    );
    canvas.drawPath(
      area,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..color = corArea,
    );
    final ponto = Paint()..color = corArea;
    for (var i = 0; i < lados; i++) {
      canvas.drawCircle(vertice(i, _fracao(notas[i])), 3, ponto);
    }

    final ref = referencia;
    if (ref != null) {
      _tracejar(
        canvas,
        _poligono([for (final n in ref) _fracao(n)]),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = corReferencia,
      );
    }
  }

  @override
  bool shouldRepaint(_PintorHexagono antigo) =>
      antigo.lados != lados ||
      antigo.corGrade != corGrade ||
      antigo.corArea != corArea ||
      antigo.corReferencia != corReferencia ||
      !_iguais(antigo.notas, notas) ||
      !_iguais(antigo.referencia, referencia) ||
      antigo.vertice(1, 1) != vertice(1, 1);

  static bool _iguais(List<double?>? a, List<double?>? b) {
    if (a == null || b == null) return a == b;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// Desenha [caminho] tracejado: traços de 5 e vãos de 4.
void _tracejar(Canvas canvas, Path caminho, Paint tinta) {
  for (final m in caminho.computeMetrics()) {
    var d = 0.0;
    while (d < m.length) {
      canvas.drawPath(m.extractPath(d, math.min(d + 5, m.length)), tinta);
      d += 9;
    }
  }
}

class _PintorTraco extends CustomPainter {
  _PintorTraco(this.cor);

  final Color cor;

  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    _tracejar(
      canvas,
      Path()
        ..moveTo(0, y)
        ..lineTo(size.width, y),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = cor,
    );
  }

  @override
  bool shouldRepaint(_PintorTraco antigo) => antigo.cor != cor;
}
