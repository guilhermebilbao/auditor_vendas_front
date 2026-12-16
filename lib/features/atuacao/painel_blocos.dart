import 'dart:async';
import 'dart:math' as math;

import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/cores.dart';
import '../../core/formatos.dart';
import '../../widgets/logo.dart';
import '../leads/curtida.dart';
import '../leads/modelos.dart';
import 'modelos.dart';
import 'partida.dart';

// Blocos visuais do Painel (redesenho do Painel do gerente). Só apresentação:
// os dados chegam prontos da PainelTela.

/// Ícone do velocímetro EmplaKey, na versão do tema.
class IconeEmplaKey extends StatelessWidget {
  const IconeEmplaKey({super.key, this.tamanho = 18});

  final double tamanho;

  @override
  Widget build(BuildContext context) {
    final escuro = Theme.of(context).brightness == Brightness.dark;
    return Image.asset(
      escuro
          ? 'assets/logo/emplakey_icone_escuro.png'
          : 'assets/logo/emplakey_icone.png',
      width: tamanho,
      height: tamanho,
      excludeFromSemantics: true,
    );
  }
}

/// Faixa discreta do topo: "Painel de atendimento · EmplaKey" e a hora da
/// última atualização.
class FaixaMarca extends StatelessWidget {
  const FaixaMarca({super.key, this.atualizadoEm});

  final DateTime? atualizadoEm;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    final estilo = TextStyle(fontSize: 12, color: c.textoSuave);
    final marca = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const IconeEmplaKey(),
        const SizedBox(width: 6),
        Flexible(
          child: Text.rich(
            TextSpan(
              style: estilo,
              children: [
                const TextSpan(text: 'Painel de atendimento · '),
                TextSpan(
                  text: 'Empla',
                  style: TextStyle(
                    color: c.textoPrincipal,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(
                  text: 'Key',
                  style: TextStyle(
                    color: c.marcaTexto,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
    // Lado a lado quando cabe; em tela estreita ou texto grande, a hora
    // desce para a linha de baixo.
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 4,
      children: [
        marca,
        if (atualizadoEm != null)
          Text('Atualizado às ${formatarHora(atualizadoEm!)}', style: estilo),
      ],
    );
  }
}

/// "Bom dia", "Boa tarde" ou "Boa noite", pelo relógio da loja.
String saudacao({DateTime? agora}) {
  final hora = noFusoLoja(agora ?? DateTime.now()).hour;
  if (hora >= 5 && hora < 12) return 'Bom dia';
  if (hora >= 12 && hora < 18) return 'Boa tarde';
  return 'Boa noite';
}

/// Iniciais para avatar: "Auto Center Completta" → "AC".
String iniciais(String nome) {
  final partes = nome
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (partes.isEmpty) return '?';
  final primeira = partes.first.characters.first;
  final segunda = partes.length > 1 ? partes[1].characters.first : '';
  return (primeira + segunda).toUpperCase();
}

class AvatarIniciais extends StatelessWidget {
  const AvatarIniciais(this.nome, {super.key, this.tamanho = 36});

  final String nome;
  final double tamanho;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    return Container(
      width: tamanho,
      height: tamanho,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
      ),
      child: Text(
        iniciais(nome),
        style: TextStyle(
          fontSize: tamanho * 0.36,
          fontWeight: FontWeight.w700,
          color: c.textoApoio,
        ),
      ),
    );
  }
}

/// Logo e nome da loja, com a saudação ao usuário.
class CabecalhoLoja extends StatelessWidget {
  const CabecalhoLoja({
    super.key,
    required this.nomeLoja,
    required this.nomeUsuario,
    this.logoUrl,
  });

  final String nomeLoja;
  final String nomeUsuario;
  final String? logoUrl;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    final primeiroNome = nomeUsuario.trim().split(RegExp(r'\s+')).first;
    final iniciaisLoja = Container(
      color: c.superficieElevada,
      alignment: Alignment.center,
      child: Text(
        iniciais(nomeLoja),
        style: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: c.textoPrincipal,
        ),
      ),
    );
    return Row(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: c.borda, width: 2),
          ),
          child: ClipOval(
            child: logoUrl == null
                ? iniciaisLoja
                : Image.network(
                    logoUrl!,
                    fit: BoxFit.cover,
                    semanticLabel: 'Logo de $nomeLoja',
                    errorBuilder: (_, _, _) => iniciaisLoja,
                  ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                nomeLoja,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                  color: c.textoPrincipal,
                ),
              ),
              if (primeiroNome.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  '${saudacao()}, $primeiroNome',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: c.textoSuave),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Botão cheio da marca (laranja com texto escuro), altura 48.
class BotaoMarca extends StatelessWidget {
  const BotaoMarca({super.key, required this.rotulo, required this.aoTocar});

  final String rotulo;
  final VoidCallback aoTocar;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    return FilledButton(
      onPressed: aoTocar,
      style: FilledButton.styleFrom(
        backgroundColor: c.marca,
        foregroundColor: c.sobreMarca,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Medidas.raioControle),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(rotulo, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 10),
          const Icon(Icons.arrow_forward, size: 20),
        ],
      ),
    );
  }
}

/// Card de destaque: quantos clientes esperam resposta agora.
class CartaoAtencao extends StatelessWidget {
  const CartaoAtencao({
    super.key,
    required this.quantidade,
    required this.aoResponder,
  });

  final int quantidade;
  final VoidCallback aoResponder;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    if (quantidade == 0) return const _CartaoTudoRespondido();

    final numero = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          '$quantidade',
          style: TextStyle(
            fontSize: 48,
            fontWeight: FontWeight.w800,
            height: 1.05,
            color: c.atencao,
          ),
        ),
        const SizedBox(width: 14),
        Flexible(
          child: Text(
            quantidade == 1
                ? 'cliente esperando resposta'
                : 'clientes esperando resposta',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              height: 1.3,
              color: c.textoPrincipal,
            ),
          ),
        ),
      ],
    );
    final botao = BotaoMarca(rotulo: 'Responder agora', aoTocar: aoResponder);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.atencaoSuperficie,
        borderRadius: BorderRadius.circular(Medidas.raioCartaoGrande),
        border: Border.all(color: c.atencaoBorda),
      ),
      child: LayoutBuilder(
        builder: (context, limites) {
          // Em tela estreita, o botão desce para baixo do número e ocupa a
          // largura toda.
          final empilhar = limites.maxWidth < 500;
          final cabecalho = Text(
            'PRECISA DE ATENÇÃO AGORA',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.8,
              color: c.atencao,
            ),
          );
          if (empilhar) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                cabecalho,
                const SizedBox(height: 6),
                numero,
                const SizedBox(height: 16),
                botao,
              ],
            );
          }
          return Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [cabecalho, const SizedBox(height: 6), numero],
                ),
              ),
              const SizedBox(width: 16),
              botao,
            ],
          );
        },
      ),
    );
  }
}

class _CartaoTudoRespondido extends StatelessWidget {
  const _CartaoTudoRespondido();

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    return CartaoBase(
      child: Row(
        children: [
          const IconeEmplaKey(tamanho: 40),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tudo respondido!',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: c.textoPrincipal,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Nenhum cliente esperando resposta agora.',
                  style: TextStyle(fontSize: 13, color: c.textoApoio),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Card com a superfície e a borda padrão.
class CartaoBase extends StatelessWidget {
  const CartaoBase({
    super.key,
    required this.child,
    this.raio = Medidas.raioCartaoGrande,
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final double raio;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(raio),
        border: Border.all(color: c.borda),
      ),
      child: child,
    );
  }
}

/// Variação em pontos percentuais: "▲ +1,2 pts", "▼ -0,8 pts" ou "= 0 pts".
String formatarVariacaoPontos(double pontos) {
  final texto = pontos.abs().toStringAsFixed(1).replaceAll('.', ',');
  if (texto == '0,0') return '= 0 pts';
  return pontos > 0 ? '▲ +$texto pts' : '▼ -$texto pts';
}

/// Medidor de respostas dentro da meta (assinatura visual EmplaKey).
class CartaoMedidor extends StatelessWidget {
  const CartaoMedidor({
    super.key,
    required this.percentualForaSla,
    required this.slaSeg,
    this.variacaoPontos,
    this.aoTocar,
    this.partida = false,
  });

  /// Partida do motor ao abrir o app (spec 39): só o medidor do Painel.
  final bool partida;

  /// `null` = sem respostas no período.
  final double? percentualForaSla;
  final int slaSeg;

  /// Abre o ranking por vendedor (spec 35). Sem respostas no período, o
  /// cartão não é tocável.
  final VoidCallback? aoTocar;

  /// Dentro da meta agora menos dentro da meta no período anterior.
  final double? variacaoPontos;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    final fora = percentualForaSla;
    final dentro = fora == null ? null : (100 - fora).clamp(0.0, 100.0);
    final sla = formatarDuracaoCurta(slaSeg);

    final textos = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Respostas dentro da meta',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: c.textoSuave,
          ),
        ),
        const SizedBox(height: 4),
        if (dentro == null)
          Text(
            'Sem respostas no período',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: c.textoPrincipal,
            ),
          )
        else
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              formatarPercentual(dentro),
              style: TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w800,
                height: 1.1,
                color: c.textoPrincipal,
              ),
            ),
          ),
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(
            style: TextStyle(fontSize: 14, color: c.textoApoio),
            children: [
              const TextSpan(text: 'Meta: responder em até '),
              TextSpan(
                text: sla,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: c.textoPrincipal,
                ),
              ),
            ],
          ),
        ),
        if (fora != null) ...[
          const SizedBox(height: 4),
          Text(
            [
              '${formatarPercentual(fora)} fora da meta',
              if (variacaoPontos != null)
                '${formatarVariacaoPontos(variacaoPontos!)} '
                    'vs. período anterior',
            ].join(' · '),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: fora > 0 ? c.critico : c.textoSuave,
            ),
          ),
        ],
      ],
    );

    final cartao = CartaoBase(
      child: LayoutBuilder(
        builder: (context, limites) {
          // Em tela estreita o medidor vai para cima do texto.
          final empilhar = limites.maxWidth < 360;
          final larguraMedidor = empilhar
              ? math.min(200.0, limites.maxWidth * 0.7)
              : math.min(170.0, limites.maxWidth * 0.36);
          final medidor = Semantics(
            label: dentro == null
                ? 'Medidor sem dados'
                : 'Medidor: ${formatarPercentual(dentro)} dentro da meta',
            child: Medidor(
              fracao: dentro == null ? null : dentro / 100,
              partida: partida,
            ),
          );
          if (empilhar) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: SizedBox(width: larguraMedidor, child: medidor),
                ),
                const SizedBox(height: 16),
                textos,
              ],
            );
          }
          return Row(
            children: [
              SizedBox(width: larguraMedidor, child: medidor),
              const SizedBox(width: 20),
              Expanded(child: textos),
            ],
          );
        },
      ),
    );
    if (aoTocar == null || dentro == null) return cartao;
    return Semantics(
      button: true,
      onTapHint: 'Ver o ranking por vendedor',
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: aoTocar,
          borderRadius: BorderRadius.circular(Medidas.raioCartaoGrande),
          child: cartao,
        ),
      ),
    );
  }
}

/// Velocímetro semicircular: trilho, arco da marca até [fracao] e ponteiro.
/// O ponteiro gira de 0 até o valor ao aparecer (600 ms). Com [partida], a
/// primeira vez depois de abrir o app é a partida do motor (spec 39).
class Medidor extends ConsumerStatefulWidget {
  const Medidor({super.key, required this.fracao, this.partida = false});

  /// De 0 a 1; `null` desenha só o trilho, com o ponteiro em 0.
  final double? fracao;

  /// Faz a partida do motor quando houver uma pendente.
  final bool partida;

  @override
  ConsumerState<Medidor> createState() => _MedidorState();
}

class _MedidorState extends ConsumerState<Medidor>
    with SingleTickerProviderStateMixin {
  static const _curta = Duration(milliseconds: 600);

  late final AnimationController _ctrl = AnimationController(vsync: this)
    ..addStatusListener(_aoTerminar);
  late final TocadorPartida _tocador;
  bool _iniciado = false;
  bool _naPartida = false;
  double _de = 0;
  double _para = 0;
  GoRouter? _roteador;

  double get _alvo => (widget.fracao ?? 0).clamp(0.0, 1.0);

  bool get _animar => !MediaQuery.disableAnimationsOf(context);

  /// O medidor está à vista: aba ativa e Painel no topo da pilha.
  bool get _visivel {
    if (!TickerMode.valuesOf(context).enabled) return false;
    final r = _roteador;
    return r == null || r.routerDelegate.currentConfiguration.uri.path == '/';
  }

  double get _valor => _naPartida
      ? posicaoPartida(_ctrl.duration! * _ctrl.value, _alvo)
      : lerpDouble(_de, _para, Curves.easeOutCubic.transform(_ctrl.value))!;

  @override
  void initState() {
    super.initState();
    // Guardado aqui: no dispose o ref já não pode ser usado.
    _tocador = ref.read(tocadorPartidaProvider);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final roteador = GoRouter.maybeOf(context);
    if (roteador != _roteador) {
      _roteador?.routerDelegate.removeListener(_aoMudarRota);
      _roteador = roteador?..routerDelegate.addListener(_aoMudarRota);
    }
    if (!_iniciado) {
      _iniciado = true;
      // Com a partida pendente, o ponteiro espera no zero pelo próximo quadro.
      if (!(widget.partida && ref.read(partidaProvider) && _visivel)) {
        _irPara(_alvo, de: 0);
      }
    }
    if (_visivel) {
      _agendarPartida();
    } else {
      _cortarSom();
    }
  }

  @override
  void didUpdateWidget(Medidor antigo) {
    super.didUpdateWidget(antigo);
    // Na partida, a descida já segue o valor novo.
    if (antigo.fracao != widget.fracao && !_naPartida) {
      _irPara(_alvo, de: _valor);
    }
  }

  void _irPara(double alvo, {required double de}) {
    _de = de;
    _para = alvo;
    _ctrl.duration = _curta;
    if (_animar) {
      _ctrl.forward(from: 0);
    } else {
      _ctrl.value = 1;
    }
  }

  void _agendarPartida() {
    if (!widget.partida) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _tentarPartida());
  }

  void _tentarPartida() {
    if (!mounted || _naPartida || !_visivel) return;
    if (!ref.read(partidaProvider.notifier).consumir()) return;
    if (!_animar) {
      // "Remover animações": direto no valor, sem som (requisito 6).
      setState(() => _irPara(_alvo, de: _alvo));
      return;
    }
    setState(() {
      _naPartida = true;
      _ctrl.duration = duracaoPartida;
      _ctrl.forward(from: 0);
    });
    tocarSomDaPartida(ref);
  }

  void _aoTerminar(AnimationStatus status) {
    if (status != AnimationStatus.completed || !_naPartida) return;
    setState(() {
      _naPartida = false;
      _de = _para = _alvo;
    });
  }

  void _aoMudarRota() {
    if (!mounted) return;
    if (_visivel) {
      _agendarPartida();
    } else {
      _cortarSom();
    }
  }

  void _cortarSom() {
    if (_naPartida) unawaited(_tocador.cortar());
  }

  @override
  void dispose() {
    _roteador?.routerDelegate.removeListener(_aoMudarRota);
    _cortarSom();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Voltar ao app depois de 30 minutos arma a partida de novo.
    ref.listen(partidaProvider, (_, pendente) {
      if (pendente) _agendarPartida();
    });
    final c = CoresEmplaKey.de(context);
    return AspectRatio(
      aspectRatio: 1.75,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (context, _) => CustomPaint(
          painter: _PintorMedidor(
            fracao: _valor.clamp(0.0, 1.0),
            comArco: widget.fracao != null || _naPartida,
            trilho: c.trilhoMedidor,
            arco: c.marca,
            ponteiro: c.ponteiroMedidor,
          ),
        ),
      ),
    );
  }
}

class _PintorMedidor extends CustomPainter {
  const _PintorMedidor({
    required this.fracao,
    required this.comArco,
    required this.trilho,
    required this.arco,
    required this.ponteiro,
  });

  final double fracao;
  final bool comArco;
  final Color trilho;
  final Color arco;
  final Color ponteiro;

  @override
  void paint(Canvas canvas, Size size) {
    const espessura = 14.0;
    final raio = math.min(size.width / 2, size.height - 10) - espessura / 2;
    final centro = Offset(size.width / 2, espessura / 2 + raio);
    final retangulo = Rect.fromCircle(center: centro, radius: raio);
    Paint traco(Color cor) => Paint()
      ..color = cor
      ..style = PaintingStyle.stroke
      ..strokeWidth = espessura
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(retangulo, math.pi, math.pi, false, traco(trilho));
    if (comArco && fracao > 0) {
      canvas.drawArc(retangulo, math.pi, math.pi * fracao, false, traco(arco));
    }

    final angulo = math.pi + math.pi * fracao;
    final ponta =
        centro +
        Offset(math.cos(angulo), math.sin(angulo)) * (raio - espessura * 1.3);
    canvas.drawLine(
      centro,
      ponta,
      Paint()
        ..color = ponteiro
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(centro, 8, Paint()..color = ponteiro);
  }

  @override
  bool shouldRepaint(_PintorMedidor antigo) =>
      antigo.fracao != fracao ||
      antigo.comArco != comArco ||
      antigo.trilho != trilho ||
      antigo.arco != arco ||
      antigo.ponteiro != ponteiro;
}

/// Os quatro indicadores do período, em grade 2×2 de colunas iguais.
class GradeKpis extends StatelessWidget {
  const GradeKpis(this.metricas, {super.key});

  final MetricasAgregadas metricas;

  @override
  Widget build(BuildContext context) {
    final t = metricas.total;
    final p50 = t.tempoResposta.p50Seg;
    final cartoes = [
      _Kpi(
        rotulo: 'Resposta típica',
        valor: formatarDuracaoCurta(p50),
        apoio: p50 == null
            ? 'Sem respostas no período'
            : 'Metade das respostas sai em até ${formatarDuracaoCurta(p50)}',
      ),
      _Kpi(
        rotulo: 'Respostas mais lentas',
        valor: formatarDuracaoCurta(t.tempoResposta.p90Seg),
        apoio: '1 em cada 10 respostas passa disso',
      ),
      _Kpi(
        rotulo: 'Primeira resposta',
        valor: formatarDuracaoCurta(t.tempoPrimeiraResposta.p50Seg),
        apoio: 'Tempo típico até o 1º contato',
      ),
      _Kpi(
        rotulo: 'Leads com atividade',
        valor: '${t.leads}',
        apoio: 'No período selecionado',
      ),
    ];
    return GradeDoisPorDois(filhos: cartoes);
  }
}

/// Grade 2×2 com a mesma altura em cada linha (sem lacunas).
class GradeDoisPorDois extends StatelessWidget {
  const GradeDoisPorDois({super.key, required this.filhos});

  final List<Widget> filhos;

  @override
  Widget build(BuildContext context) {
    final linhas = <Widget>[];
    for (var i = 0; i < filhos.length; i += 2) {
      if (i > 0) linhas.add(const SizedBox(height: Medidas.espacoGrade));
      linhas.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: filhos[i]),
              const SizedBox(width: Medidas.espacoGrade),
              Expanded(
                child: i + 1 < filhos.length
                    ? filhos[i + 1]
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    }
    return Column(children: linhas);
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi({required this.rotulo, required this.valor, required this.apoio});

  final String rotulo;
  final String valor;
  final String apoio;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    return CartaoBase(
      raio: Medidas.raioCartao,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            rotulo,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: c.textoSuave,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              valor,
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                height: 1.15,
                color: c.textoPrincipal,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(apoio, style: TextStyle(fontSize: 13, color: c.textoApoio)),
        ],
      ),
    );
  }
}

/// Título de seção do Painel (18 / 700), com uma ação à direita.
class TituloPainel extends StatelessWidget {
  const TituloPainel(this.texto, {super.key, this.acao});

  final String texto;
  final Widget? acao;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    final titulo = Text(
      texto,
      style: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w700,
        color: c.textoPrincipal,
      ),
    );
    if (acao == null) return titulo;
    // Quebra em duas linhas quando o título e a ação não cabem lado a lado.
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [titulo, acao!],
    );
  }
}

/// Opções da fila "Sem resposta há mais de".
const limitesEsquecidos = {'30m': '30min', '2h': '2h', '1d': '1d'};

/// Por extenso, para a frase do estado vazio.
const limitesPorExtenso = {'30m': '30 min', '2h': '2 horas', '1d': '1 dia'};

class SeletorLimite extends StatelessWidget {
  const SeletorLimite({super.key, required this.valor, required this.aoMudar});

  final String valor;
  final ValueChanged<String> aoMudar;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<String>(
      showSelectedIcon: false,
      style: const ButtonStyle(
        shape: WidgetStatePropertyAll(StadiumBorder()),
        minimumSize: WidgetStatePropertyAll(Size(56, 44)),
      ),
      segments: [
        for (final e in limitesEsquecidos.entries)
          ButtonSegment(value: e.key, label: Text(e.value)),
      ],
      selected: {valor},
      onSelectionChanged: (s) => aoMudar(s.first),
    );
  }
}

/// Clientes esperando, agrupados por vendedor: grupos e linhas do maior para
/// o menor tempo de espera.
List<(String vendedor, List<Lead> leads)> agruparPorVendedor(List<Lead> leads) {
  int espera(Lead l) =>
      l.ultimaMensagemEm?.millisecondsSinceEpoch ?? 1 << 62; // sem data: fim
  final grupos = <int, List<Lead>>{};
  for (final l in leads) {
    grupos.putIfAbsent(l.vendedorId, () => []).add(l);
  }
  final lista = [
    for (final g in grupos.values)
      (g.first.vendedorNome, g..sort((a, b) => espera(a).compareTo(espera(b)))),
  ];
  lista.sort((a, b) => espera(a.$2.first).compareTo(espera(b.$2.first)));
  return lista;
}

class ListaEsquecidos extends StatelessWidget {
  const ListaEsquecidos({
    super.key,
    required this.leads,
    required this.limite,
    required this.aoAbrir,
    this.aoVerTodos,
    this.aoAvisar,
    this.curtidos = const [],
    this.ehCurtido,
    this.mostrarCurtir = false,
  });

  final List<Lead> leads;
  final String limite;
  final ValueChanged<Lead> aoAbrir;

  /// Curtidos esperando além do limite (spec 34), da consulta própria. Vão
  /// para o grupo "Curtidos", no topo, e saem dos grupos dos vendedores.
  final List<Lead> curtidos;

  /// Se o lead está curtido, contando a curtida feita no aparelho. Sem ela,
  /// vale o que veio do servidor.
  final bool Function(Lead)? ehCurtido;

  /// O olho em cada linha (spec 34).
  final bool mostrarCurtir;

  /// Recado ao vendedor pelo WhatsApp do gerente (spec 31, etapa 3).
  final ValueChanged<Lead>? aoAvisar;

  /// Mostra "Ver todos" quando a fila tem mais que o que veio.
  final VoidCallback? aoVerTodos;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    final fila = separarCurtidos(
      leads,
      curtidos,
      ehCurtido ?? (l) => l.curtido,
    );
    if (fila.curtidos.isEmpty && fila.resto.isEmpty) {
      return CartaoBase(
        child: Row(
          children: [
            const IconeEmplaKey(tamanho: 32),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'Tudo respondido! Nenhum cliente esperando há mais de '
                '${limitesPorExtenso[limite] ?? limite}.',
                style: TextStyle(fontSize: 14, color: c.textoApoio),
              ),
            ),
          ],
        ),
      );
    }

    final filhos = <Widget>[];
    // O grupo "Curtidos" vem primeiro e mistura vendedores: cada linha leva o
    // nome do vendedor.
    final grupos = [
      if (fila.curtidos.isNotEmpty) (null, fila.curtidos),
      ...agruparPorVendedor(fila.resto),
    ];
    for (final (vendedor, doGrupo) in grupos) {
      if (filhos.isNotEmpty) {
        filhos.add(Divider(height: 1, color: c.divisoria));
      }
      filhos.add(_CabecalhoGrupo(vendedor: vendedor, total: doGrupo.length));
      for (final lead in doGrupo) {
        filhos
          ..add(Divider(height: 1, color: c.divisoria))
          ..add(
            _LinhaCliente(
              lead: lead,
              aoAbrir: () => aoAbrir(lead),
              aoAvisar: aoAvisar == null ? null : () => aoAvisar!(lead),
              mostrarVendedor: vendedor == null,
              mostrarCurtir: mostrarCurtir,
            ),
          );
      }
    }
    if (aoVerTodos != null) {
      filhos
        ..add(Divider(height: 1, color: c.divisoria))
        ..add(
          TextButton(
            onPressed: aoVerTodos,
            style: TextButton.styleFrom(
              foregroundColor: c.marcaTexto,
              minimumSize: const Size.fromHeight(48),
            ),
            child: const Text('Ver todos'),
          ),
        );
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(Medidas.raioCartaoGrande),
        border: Border.all(color: c.borda),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: filhos,
        ),
      ),
    );
  }
}

class _CabecalhoGrupo extends StatelessWidget {
  const _CabecalhoGrupo({required this.vendedor, required this.total});

  /// Nulo no grupo "Curtidos" (spec 34): o olho no lugar das iniciais.
  final String? vendedor;
  final int total;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    return Container(
      color: c.superficieElevada,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          if (vendedor == null)
            const SizedBox.square(
              dimension: 36,
              child: Icon(Icons.visibility, color: corCurtido, size: 24),
            )
          else
            AvatarIniciais(vendedor!),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              vendedor ?? 'Curtidos',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: c.textoPrincipal,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              total == 1 ? '1 cliente' : '$total clientes',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, color: c.textoSuave),
            ),
          ),
        ],
      ),
    );
  }
}

class _LinhaCliente extends StatelessWidget {
  const _LinhaCliente({
    required this.lead,
    required this.aoAbrir,
    this.aoAvisar,
    this.mostrarVendedor = false,
    this.mostrarCurtir = false,
  });

  final Lead lead;
  final VoidCallback aoAbrir;
  final VoidCallback? aoAvisar;

  /// No grupo "Curtidos", que mistura vendedores (spec 34).
  final bool mostrarVendedor;
  final bool mostrarCurtir;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    final semNome = lead.pushName.trim().isEmpty;
    final titulo = semNome ? 'Contato sem nome' : lead.pushName.trim();
    final subtitulo = [
      if (mostrarVendedor) lead.vendedorNome,
      semNome ? formatarTelefone(lead.telefone) : 'Aguardando resposta',
    ].join(' · ');
    final instante = lead.ultimaMensagemEm;
    final critico =
        instante != null &&
        DateTime.now().difference(instante) >= const Duration(hours: 24);
    final chip = _ChipEspera(
      texto: formatarRelativo(instante),
      cor: critico ? c.critico : c.atencao,
      fundo: critico ? c.criticoFundo : c.atencaoFundo,
    );
    final letraGrande = MediaQuery.textScalerOf(context).scale(10) > 13;
    // Celular estreito: o olho e o megafone ficam compactos.
    final estreito = MediaQuery.sizeOf(context).width < 360;

    return InkWell(
      onTap: aoAbrir,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: c.textoPrincipal,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: c.textoSuave),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // Com letra grande ou tela estreita, o selo encolhe em vez de
            // estourar a linha.
            if (letraGrande || estreito)
              Flexible(
                child: FittedBox(fit: BoxFit.scaleDown, child: chip),
              )
            else
              chip,
            const SizedBox(width: 6),
            if (mostrarCurtir) BotaoCurtir(lead, compacto: estreito),
            if (aoAvisar != null)
              IconButton(
                onPressed: aoAvisar,
                visualDensity: estreito ? VisualDensity.compact : null,
                tooltip: 'Avisar o vendedor sobre $titulo',
                color: c.atencao,
                icon: const Icon(Icons.campaign_outlined, size: 22),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChipEspera extends StatelessWidget {
  const _ChipEspera({
    required this.texto,
    required this.cor,
    required this.fundo,
  });

  final String texto;
  final Color cor;
  final Color fundo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        texto,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: cor),
      ),
    );
  }
}

/// Assinatura do fim da rolagem: "{loja} · by EmplaKey".
class RodapeAssinatura extends StatelessWidget {
  const RodapeAssinatura({super.key, required this.nomeCurto});

  final String nomeCurto;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            '$nomeCurto · by',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 12, color: c.textoTenue),
          ),
        ),
        const SizedBox(width: 6),
        // O logo tem proporção ~3:1; 16 de altura.
        const LogoApp(largura: 49),
      ],
    );
  }
}

/// Bloco cinza do carregamento.
class Esqueleto extends StatelessWidget {
  const Esqueleto({super.key, required this.altura, this.raio = 16});

  final double altura;
  final double raio;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    return Semantics(
      label: 'Carregando',
      child: Container(
        height: altura,
        decoration: BoxDecoration(
          color: c.superficie,
          borderRadius: BorderRadius.circular(raio),
          border: Border.all(color: c.borda),
        ),
      ),
    );
  }
}

/// Faixa de erro discreta: "Não foi possível atualizar · Tentar novamente".
class AvisoFalhaAtualizar extends StatelessWidget {
  const AvisoFalhaAtualizar({super.key, required this.aoTentar});

  final VoidCallback aoTentar;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    return Container(
      padding: const EdgeInsets.only(left: 14, right: 4),
      decoration: BoxDecoration(
        color: c.criticoFundo,
        borderRadius: BorderRadius.circular(Medidas.raioControle),
      ),
      child: Row(
        children: [
          Icon(Icons.cloud_off_outlined, size: 18, color: c.critico),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Não foi possível atualizar',
              style: TextStyle(fontSize: 13, color: c.critico),
            ),
          ),
          TextButton(
            onPressed: aoTentar,
            style: TextButton.styleFrom(foregroundColor: c.critico),
            child: const Text('Tentar novamente'),
          ),
        ],
      ),
    );
  }
}
