import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/cores.dart';
import '../../core/api/pagina.dart';
import '../../core/ciclo.dart';
import '../../core/formatos.dart';
import '../../core/sessao/sessao.dart';
import '../../widgets/barra_pilula.dart';
import '../../widgets/estados.dart';
import '../../widgets/navegacao.dart';
import '../leads/curtida.dart';
import '../leads/leads_repo.dart';
import '../leads/modelos.dart';
import '../leads/recado.dart';
import 'atuacao_repo.dart';
import 'componentes.dart';
import 'contador_icone.dart';
import 'modelos.dart';
import 'painel_blocos.dart';
import 'partida.dart';
import 'ranking_meta.dart';

/// Painel inicial (F05, itens 1 a 5), no layout do redesenho: identidade da
/// loja no topo, o que precisa de ação primeiro, e a marca EmplaKey na
/// interface. Nenhuma chamada daqui usa IA.
class PainelTela extends ConsumerStatefulWidget {
  const PainelTela({super.key, required this.periodo});

  final Periodo periodo;

  @override
  ConsumerState<PainelTela> createState() => _PainelTelaState();
}

class _PainelTelaState extends ConsumerState<PainelTela> {
  String _limiteEsquecidos = '2h';
  final _chaveFila = GlobalKey();

  MetricasAgregadas? _ultimasMetricas;
  DateTime? _atualizadoEm;

  ConsultaMetricas get _consulta =>
      (desde: widget.periodo.desde, ate: widget.periodo.ate, vendedorId: null);

  ConsultaMetricas get _consultaAnterior {
    final anterior = widget.periodo.anterior();
    return (desde: anterior.desde, ate: anterior.ate, vendedorId: null);
  }

  late final _ciclo = Ciclo(
    intervalo: const Duration(seconds: 60),
    ativo: () => mounted && rotaNoTopo(context, '/'),
    tarefa: _recarregar,
  );

  Future<void> _recarregar() async {
    await Future.wait([
      ref.refresh(metricasProvider(_consulta).future),
      ref.refresh(esquecidosProvider(_limiteEsquecidos).future),
      // O grupo "Curtidos" (spec 34). Se falhar, a fila segue sem ele.
      ref
          .refresh(esquecidosCurtidosProvider(_limiteEsquecidos).future)
          .catchError((_) => const Pagina<Lead>([], null)),
    ]);
  }

  @override
  void initState() {
    super.initState();
    _ciclo.iniciar();
  }

  @override
  void dispose() {
    _ciclo.parar();
    super.dispose();
  }

  // O período fica na URL e vale para todos os blocos da tela.
  void _mudarPeriodo(Periodo periodo) => context.go(
    Uri(path: '/', queryParameters: periodo.paraQuery()).toString(),
  );

  void _abrirVendedor(int id) => context.push(
    Uri(
      path: '/vendedores/$id',
      queryParameters: widget.periodo.paraQuery(),
    ).toString(),
  );

  void _abrirLead(Lead lead) => context.push('/leads/${lead.id}');

  /// Recado ao vendedor direto da fila (spec 31, etapa 3): busca o detalhe
  /// (número do vendedor e espera em horário comercial) e abre a folha.
  Future<void> _avisarVendedor(Lead lead) async {
    try {
      final detalhe = await ref.read(leadsRepoProvider).detalhe(lead.id);
      if (!mounted) return;
      detalhe.vendedorWhatsapp.isEmpty
          ? await explicarSemWhatsapp(context, detalhe.lead.vendedorNome)
          : await abrirRecado(context, detalhe);
    } catch (e) {
      if (mounted) snackErro(context, e);
    }
  }

  /// "Responder agora": rola até a fila; se ela estiver vazia no limite
  /// escolhido, abre a lista de todos os clientes sem resposta.
  void _responderAgora(Pagina<Lead>? fila) {
    final alvo = _chaveFila.currentContext;
    if (fila != null && fila.itens.isNotEmpty && alvo != null) {
      Scrollable.ensureVisible(
        alvo,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOutCubic,
      );
      return;
    }
    context.go(const FiltrosLeads(aguardandoResposta: true).paraRota());
  }

  @override
  Widget build(BuildContext context) {
    final sessao = ref.watch(sessaoProvider);
    final loja = sessao.loja;
    final metricas = ref.watch(metricasProvider(_consulta));
    final anteriores = ref.watch(metricasProvider(_consultaAnterior));
    final esquecidos = ref.watch(esquecidosProvider(_limiteEsquecidos));
    final curtidos =
        ref.watch(esquecidosCurtidosProvider(_limiteEsquecidos)).value?.itens ??
        const <Lead>[];
    // Curtir ou descurtir na fila move o cliente de grupo na hora.
    ref.watch(curtidasProvider);
    final curtidas = ref.read(curtidasProvider.notifier);
    final c = CoresEmplaKey.de(context);

    // "Atualizado às": a hora em que chegou a última resposta do servidor.
    if (metricas.hasValue &&
        !identical(metricas.requireValue, _ultimasMetricas)) {
      _ultimasMetricas = metricas.requireValue;
      _atualizadoEm = DateTime.now();
      // Com o app aberto, o ícone acompanha o Painel (spec 30). Só no
      // período padrão, o mesmo que a consulta em segundo plano usa.
      if (widget.periodo.tipo == '30d') {
        ref
            .read(contadorIconeProvider)
            .mostrar(_ultimasMetricas!.total.leadsAguardandoResposta);
      }
    }

    final m = metricas.hasValue ? metricas.requireValue : null;
    final fila = esquecidos.hasValue ? esquecidos.requireValue : null;
    final falhou =
        (metricas.hasError && m != null) ||
        (esquecidos.hasError && fila != null);

    double? variacao;
    final foraAgora = m?.total.percentualForaSla;
    final foraAntes = anteriores.hasValue && !anteriores.hasError
        ? anteriores.requireValue.total.percentualForaSla
        : null;
    if (foraAgora != null && foraAntes != null) {
      // Dentro da meta = 100 - fora; a diferença de "dentro" é a de "fora"
      // com o sinal trocado.
      variacao = foraAntes - foraAgora;
    }

    const espaco = SizedBox(height: Medidas.espacoBlocos);

    // Card de destaque, medidor, KPIs e tabela por vendedor.
    List<Widget> indicadores() {
      if (m == null) {
        if (metricas.hasError) {
          return [
            ErroTela(
              metricas.error!,
              aoTentarDeNovo: () => ref.invalidate(metricasProvider(_consulta)),
            ),
          ];
        }
        return const [
          Esqueleto(altura: 130, raio: Medidas.raioCartaoGrande),
          espaco,
          Esqueleto(altura: 150, raio: Medidas.raioCartaoGrande),
          espaco,
          Esqueleto(altura: 260),
        ];
      }
      return [
        CartaoAtencao(
          quantidade: m.total.leadsAguardandoResposta,
          aoResponder: () => _responderAgora(fila),
        ),
        espaco,
        CartaoMedidor(
          percentualForaSla: m.total.percentualForaSla,
          slaSeg: m.slaRespostaSeg,
          variacaoPontos: variacao,
          partida: true,
          // Ranking por vendedor no mesmo período (spec 35). O toque corta o
          // som da partida (spec 39, requisito 4).
          aoTocar: () {
            unawaited(ref.read(tocadorPartidaProvider).cortar());
            abrirRankingMeta(
              context,
              metricas: m,
              periodo: widget.periodo,
              aoAbrirVendedor: _abrirVendedor,
            );
          },
        ),
        espaco,
        GradeKpis(m),
      ];
    }

    List<Widget> porVendedor() => [
      const TituloPainel('Por vendedor'),
      const SizedBox(height: 12),
      if (m == null)
        const Esqueleto(altura: 120)
      else
        TabelaVendedores(m.porVendedor, aoTocar: _abrirVendedor),
    ];

    List<Widget> semResposta() => [
      TituloPainel(
        key: _chaveFila,
        'Sem resposta há mais de',
        acao: SeletorLimite(
          valor: _limiteEsquecidos,
          aoMudar: (v) => setState(() => _limiteEsquecidos = v),
        ),
      ),
      const SizedBox(height: 12),
      if (fila != null)
        ListaEsquecidos(
          leads: fila.itens,
          limite: _limiteEsquecidos,
          aoAbrir: _abrirLead,
          aoAvisar: _avisarVendedor,
          curtidos: curtidos,
          ehCurtido: curtidas.curtido,
          mostrarCurtir: true,
          aoVerTodos: fila.acabou
              ? null
              : () => context.go(
                  FiltrosLeads(haMaisDe: _limiteEsquecidos).paraRota(),
                ),
        )
      else if (esquecidos.hasError)
        ErroTela(
          esquecidos.error!,
          aoTentarDeNovo: () =>
              ref.invalidate(esquecidosProvider(_limiteEsquecidos)),
        )
      else
        const Esqueleto(altura: 220, raio: Medidas.raioCartaoGrande),
    ];

    return Scaffold(
      backgroundColor: c.fundo,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () => _recarregar().catchError((_) {}),
          child: LayoutBuilder(
            builder: (context, limites) {
              // Tablet deitado e desktop: indicadores à esquerda, fila à
              // direita.
              final duasColunas = limites.maxWidth >= 900;
              final margem = limites.maxWidth < 360 ? 16.0 : Medidas.margemTela;
              return ListView(
                padding: EdgeInsets.fromLTRB(
                  margem,
                  12,
                  margem,
                  24 + BarraPilula.folgaInferior(context),
                ),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1200),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FaixaMarca(atualizadoEm: _atualizadoEm),
                          const SizedBox(height: 16),
                          CabecalhoLoja(
                            nomeLoja: loja?.nome ?? 'Painel',
                            nomeUsuario: sessao.usuario?.nome ?? '',
                            logoUrl: loja?.logoUrl,
                          ),
                          const SizedBox(height: 16),
                          if (falhou) ...[
                            AvisoFalhaAtualizar(
                              aoTentar: () => _recarregar().catchError((_) {}),
                            ),
                            const SizedBox(height: 12),
                          ],
                          SeletorPeriodo(
                            periodo: widget.periodo,
                            aoMudar: _mudarPeriodo,
                          ),
                          espaco,
                          if (duasColunas)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      ...indicadores(),
                                      const SizedBox(height: 28),
                                      ...porVendedor(),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 24),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: semResposta(),
                                  ),
                                ),
                              ],
                            )
                          else ...[
                            ...indicadores(),
                            const SizedBox(height: 28),
                            ...semResposta(),
                            const SizedBox(height: 28),
                            ...porVendedor(),
                          ],
                          const SizedBox(height: 28),
                          RodapeAssinatura(nomeCurto: loja?.nomeCurto ?? ''),
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Métricas por vendedor, ordenável por coluna (F05, item 4).
class TabelaVendedores extends StatefulWidget {
  const TabelaVendedores(this.linhas, {super.key, this.aoTocar});

  final List<MetricasGrupo> linhas;
  final ValueChanged<int>? aoTocar;

  @override
  State<TabelaVendedores> createState() => _TabelaVendedoresState();
}

class _TabelaVendedoresState extends State<TabelaVendedores> {
  int _coluna = 0;
  bool _crescente = true;

  static const _colunas = [
    'Vendedor',
    'Leads',
    'Resposta',
    'Fora SLA',
    'Aguard.',
  ];

  Comparable<dynamic> _valor(MetricasGrupo g) => switch (_coluna) {
    0 => g.vendedorNome.toLowerCase(),
    1 => g.leads,
    // Sem dado vai para o fim, em qualquer ordem.
    2 => g.tempoResposta.p50Seg ?? (_crescente ? 1 << 40 : -1),
    3 => g.percentualForaSla ?? (_crescente ? double.infinity : -1.0),
    _ => g.leadsAguardandoResposta,
  };

  @override
  Widget build(BuildContext context) {
    if (widget.linhas.isEmpty) {
      return Text(
        'Sem atividade de vendedores no período.',
        style: TextStyle(color: CoresEmplaKey.de(context).textoApoio),
      );
    }
    final tema = Theme.of(context);
    final c = CoresEmplaKey.de(context);
    final linhas = [...widget.linhas]
      ..sort((a, b) {
        final ordem = Comparable.compare(_valor(a), _valor(b));
        return _crescente ? ordem : -ordem;
      });
    final pequeno = TextStyle(fontSize: 13, color: c.textoPrincipal);

    Widget cabecalho(int i) => InkWell(
      onTap: () => setState(() {
        _crescente = _coluna == i ? !_crescente : i == 0;
        _coluna = i;
      }),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          mainAxisAlignment: i == 0
              ? MainAxisAlignment.start
              : MainAxisAlignment.end,
          children: [
            Flexible(
              child: Text(
                _colunas[i],
                overflow: TextOverflow.ellipsis,
                style: tema.textTheme.labelSmall?.copyWith(color: c.textoSuave),
              ),
            ),
            if (_coluna == i)
              Icon(
                _crescente ? Icons.arrow_drop_up : Icons.arrow_drop_down,
                size: 16,
              ),
          ],
        ),
      ),
    );

    Widget celula(String texto, {Color? cor}) => Text(
      texto,
      textAlign: TextAlign.end,
      style: pequeno.copyWith(color: cor),
    );

    return CartaoBase(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Material(
        type: MaterialType.transparency,
        child: Table(
          columnWidths: const {
            0: FlexColumnWidth(3),
            1: FlexColumnWidth(1.4),
            2: FlexColumnWidth(2.2),
            3: FlexColumnWidth(2),
            4: FlexColumnWidth(1.8),
          },
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            TableRow(children: [for (var i = 0; i < 5; i++) cabecalho(i)]),
            for (final g in linhas)
              TableRow(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: c.divisoria)),
                ),
                children: [
                  InkWell(
                    onTap: g.vendedorId == null
                        ? null
                        : () => widget.aoTocar?.call(g.vendedorId!),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        g.vendedorNome,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: pequeno.copyWith(
                          color: c.marcaTexto,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  celula('${g.leads}'),
                  celula(formatarDuracao(g.tempoResposta.p50Seg)),
                  celula(
                    formatarPercentual(g.percentualForaSla),
                    cor: (g.percentualForaSla ?? 0) > 0 ? c.critico : null,
                  ),
                  celula(
                    '${g.leadsAguardandoResposta}',
                    cor: g.leadsAguardandoResposta > 0 ? c.atencao : null,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
