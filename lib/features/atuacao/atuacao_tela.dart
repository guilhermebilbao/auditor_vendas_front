import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/formatos.dart';
import '../../widgets/barra_pilula.dart';
import '../../widgets/estados.dart';
import '../../widgets/hexagono_notas.dart';
import '../../widgets/selos.dart';
import 'componentes.dart';
import 'atuacao_repo.dart';
import 'modelos.dart';

/// Ranking da equipe (F05, itens 6 a 8).
class AtuacaoTela extends ConsumerStatefulWidget {
  const AtuacaoTela({super.key, required this.periodo});

  final Periodo periodo;

  @override
  ConsumerState<AtuacaoTela> createState() => _AtuacaoTelaState();
}

class _AtuacaoTelaState extends ConsumerState<AtuacaoTela> {
  /// Barras ou hexágono nos cartões abertos (spec 40). Vale para todos os
  /// cartões enquanto a tela estiver aberta; não é salvo.
  bool _hexagono = false;

  @override
  Widget build(BuildContext context) {
    final periodo = widget.periodo;
    final consulta = (desde: periodo.desde, ate: periodo.ate);
    final ranking = ref.watch(rankingProvider(consulta));
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Atuação')),
      body: RefreshIndicator(
        onRefresh: () => ref
            .refresh(rankingProvider(consulta).future)
            .then((_) {}, onError: (_) {}),
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            16,
            0,
            16,
            24 + BarraPilula.folgaInferior(context),
          ),
          children: [
            SeletorPeriodo(
              periodo: periodo,
              aoMudar: (p) => context.go(
                Uri(
                  path: '/atuacao',
                  queryParameters: p.paraQuery(),
                ).toString(),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tema.colorScheme.secondaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'O ranking considera a última auditoria de cada negociação '
                'no período. Negociações sem auditoria não entram: audite '
                'para incluí-las.',
                style: TextStyle(color: tema.colorScheme.onSecondaryContainer),
              ),
            ),
            const SizedBox(height: 12),
            ValorAssincrono(
              valor: ranking,
              aoTentarDeNovo: () => ref.invalidate(rankingProvider(consulta)),
              construir: (itens) {
                if (itens.isEmpty) {
                  return const Vazio('Nenhum vendedor cadastrado.');
                }
                final media = mediaDaEquipe(itens);
                return Column(
                  children: [
                    for (final item in itens)
                      ItemRankingCartao(
                        item,
                        mediaEquipe: media,
                        hexagono: _hexagono,
                        aoMudarModo: (h) => setState(() => _hexagono = h),
                        aoTocar: () => context.push(
                          Uri(
                            path: '/vendedores/${item.vendedorId}',
                            queryParameters: periodo.paraQuery(),
                          ).toString(),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class ItemRankingCartao extends StatefulWidget {
  const ItemRankingCartao(
    this.item, {
    super.key,
    this.aoTocar,
    this.mediaEquipe,
    this.hexagono,
    this.aoMudarModo,
  });

  final ItemRanking item;
  final VoidCallback? aoTocar;

  /// Contorno de referência do hexágono (spec 40); nulo, sem contorno.
  final Map<String, double?>? mediaEquipe;

  /// Modo controlado pela tela, para valer em todos os cartões. Nulo: o
  /// cartão guarda o próprio modo.
  final bool? hexagono;
  final ValueChanged<bool>? aoMudarModo;

  @override
  State<ItemRankingCartao> createState() => _ItemRankingCartaoState();
}

class _ItemRankingCartaoState extends State<ItemRankingCartao> {
  bool _aberto = false;
  bool _hexagonoLocal = false;

  bool get _hexagono => widget.hexagono ?? _hexagonoLocal;

  void _mudarModo(bool hexagono) {
    final aoMudar = widget.aoMudarModo;
    if (aoMudar != null) {
      aoMudar(hexagono);
    } else {
      setState(() => _hexagonoLocal = hexagono);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final tema = Theme.of(context);
    final atendimento = item.atendimento;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            InkWell(
              onTap: widget.aoTocar,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                child: Row(
                  children: [
                    SizedBox(
                      width: 36,
                      child: Text(
                        // Sem auditoria com nota no período: sem posição.
                        item.posicao == null ? '—' : '${item.posicao}º',
                        style: tema.textTheme.titleLarge,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                item.vendedorNome,
                                style: tema.textTheme.titleSmall,
                              ),
                              if (!item.ativo)
                                const Selo('inativo', cor: Colors.grey),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${item.leadsAuditados} lead(s) auditado(s) · '
                            'conversão média '
                            '${formatarProbabilidade(item.probabilidadeMedia)}',
                            style: tema.textTheme.bodySmall,
                          ),
                          if (atendimento != null && atendimento.respostas > 0)
                            Text(
                              'resposta típica '
                              '${formatarDuracao(atendimento.tempoResposta.p50Seg)}'
                              ' · ${formatarPercentual(atendimento.percentualForaSla)}'
                              ' fora do SLA',
                              style: tema.textTheme.bodySmall,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    NotaDestaque(item.notaMedia),
                    IconButton(
                      tooltip: _aberto
                          ? 'Ocultar os critérios'
                          : 'Mostrar os critérios',
                      icon: Icon(
                        _aberto ? Icons.expand_less : Icons.expand_more,
                      ),
                      onPressed: () => setState(() => _aberto = !_aberto),
                    ),
                  ],
                ),
              ),
            ),
            if (_aberto)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Column(
                  children: [
                    // Sem nota no período, não há o que desenhar: só as barras
                    // vazias, como antes.
                    if (item.notaMedia != null) ...[
                      SegmentedButton<bool>(
                        segments: const [
                          ButtonSegment(
                            value: false,
                            label: Text('Barras'),
                            icon: Icon(Icons.bar_chart),
                          ),
                          ButtonSegment(
                            value: true,
                            label: Text('Hexágono'),
                            icon: Icon(Icons.hexagon_outlined),
                          ),
                        ],
                        selected: {_hexagono},
                        showSelectedIcon: false,
                        onSelectionChanged: (s) => _mudarModo(s.first),
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (item.notaMedia != null && _hexagono)
                      HexagonoNotas(
                        notas: item.notasCriterios,
                        nome: item.vendedorNome,
                        referencia: widget.mediaEquipe,
                      )
                    else
                      for (final c in criterios.entries)
                        BarraNota(
                          rotulo: c.value,
                          nota: item.notasCriterios[c.key],
                        ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
