import 'package:flutter/material.dart';

import '../../app/cores.dart';
import '../../app/tema.dart';
import '../../core/formatos.dart';
import 'modelos.dart';

// ==================================================================
// Ranking da meta de resposta por vendedor (spec 35)
//
// Abre ao tocar no cartão "Respostas dentro da meta" do Painel. Usa as métricas
// que o Painel já carregou, sem consulta nova.
// ==================================================================

/// Um vendedor no ranking. [posicao] é nula para quem não respondeu no período.
class LinhaRankingMeta {
  const LinhaRankingMeta({
    required this.grupo,
    required this.posicao,
    required this.percentualDentro,
    required this.respostasDentro,
  });

  final MetricasGrupo grupo;
  final int? posicao;
  final double? percentualDentro;
  final int respostasDentro;

  bool get semRespostas => posicao == null;
}

/// O ranking e o total da loja, ponderado pelas respostas de cada vendedor.
class RankingMetaCalculado {
  const RankingMetaCalculado({
    required this.linhas,
    required this.respostas,
    required this.respostasDentro,
  });

  final List<LinhaRankingMeta> linhas;
  final int respostas;
  final int respostasDentro;

  /// Total de respostas dentro da meta sobre o total de respostas da loja.
  /// Não é a média simples das porcentagens dos vendedores.
  ///
  /// Repete a conta do backend (`fechar`, em `api/metricas.go`): arredonda a
  /// porcentagem fora da meta para uma casa e tira de 100. Assim o total bate
  /// com o cartão até nos casos de meio, como 12,25% fora.
  double? get percentualDentro {
    if (respostas == 0) return null;
    final fora = (respostas - respostasDentro) / respostas * 100;
    return 100 - (fora * 10 + 0.5).floor() / 10;
  }
}

/// Ordem: maior % dentro da meta; no empate, mais respostas; depois o nome.
/// Quem não respondeu no período fica no fim, sem posição.
RankingMetaCalculado calcularRankingMeta(List<MetricasGrupo> porVendedor) {
  final comRespostas = <LinhaRankingMeta>[];
  final semRespostas = <MetricasGrupo>[];
  var respostas = 0;
  var dentro = 0;
  for (final g in porVendedor) {
    if (g.respostas <= 0 || g.percentualForaSla == null) {
      semRespostas.add(g);
      continue;
    }
    final d = (g.respostas - g.respostasForaSla).clamp(0, g.respostas);
    respostas += g.respostas;
    dentro += d;
    comRespostas.add(
      LinhaRankingMeta(
        grupo: g,
        posicao: 0,
        percentualDentro: (100 - g.percentualForaSla!).clamp(0.0, 100.0),
        respostasDentro: d,
      ),
    );
  }
  int porNome(MetricasGrupo a, MetricasGrupo b) =>
      a.vendedorNome.toLowerCase().compareTo(b.vendedorNome.toLowerCase());
  comRespostas.sort((a, b) {
    final porMeta = b.percentualDentro!.compareTo(a.percentualDentro!);
    if (porMeta != 0) return porMeta;
    final porVolume = b.grupo.respostas.compareTo(a.grupo.respostas);
    return porVolume != 0 ? porVolume : porNome(a.grupo, b.grupo);
  });
  semRespostas.sort(porNome);
  return RankingMetaCalculado(
    linhas: [
      for (var i = 0; i < comRespostas.length; i++)
        LinhaRankingMeta(
          grupo: comRespostas[i].grupo,
          posicao: i + 1,
          percentualDentro: comRespostas[i].percentualDentro,
          respostasDentro: comRespostas[i].respostasDentro,
        ),
      for (final g in semRespostas)
        LinhaRankingMeta(
          grupo: g,
          posicao: null,
          percentualDentro: null,
          respostasDentro: 0,
        ),
    ],
    respostas: respostas,
    respostasDentro: dentro,
  );
}

/// "Últimos 30 dias", "Hoje" ou "01/12/2026 a 15/12/2026".
String descreverPeriodo(Periodo p) => switch (p.tipo) {
  'hoje' => 'Hoje',
  '7d' => 'Últimos 7 dias',
  '30d' => 'Últimos 30 dias',
  _ => p.rotulo,
};

/// A duração como o leitor de tela fala: "2 minutos", "1 hora e 24 minutos".
String duracaoFalada(int? segundos) {
  if (segundos == null) return 'sem dado';
  final minutos = (segundos / 60).round();
  if (minutos < 1) return 'menos de 1 minuto';
  String unidade(int n, String um, String varios) =>
      n == 1 ? '1 $um' : '$n $varios';
  if (minutos < 60) return unidade(minutos, 'minuto', 'minutos');
  final horas = minutos ~/ 60;
  if (horas < 24) {
    final resto = minutos % 60;
    final h = unidade(horas, 'hora', 'horas');
    return resto == 0 ? h : '$h e ${unidade(resto, 'minuto', 'minutos')}';
  }
  return unidade(horas ~/ 24, 'dia', 'dias');
}

/// Abre o ranking: folha que sobe de baixo no celular e no tablet, diálogo no
/// desktop. [aoAbrirVendedor] recebe o id do vendedor tocado, já com a janela
/// fechada.
Future<void> abrirRankingMeta(
  BuildContext context, {
  required MetricasAgregadas metricas,
  required Periodo periodo,
  required ValueChanged<int> aoAbrirVendedor,
}) async {
  int? escolhido;
  RankingMeta janela(BuildContext context, {required bool folha}) =>
      RankingMeta(
        metricas: metricas,
        periodo: periodo,
        folha: folha,
        aoTocarVendedor: (id) {
          escolhido = id;
          Navigator.pop(context);
        },
      );
  if (MediaQuery.sizeOf(context).width >= larguraDesktop) {
    await showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
          child: janela(context, folha: false),
        ),
      ),
    );
  } else {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (context, rolagem) =>
            janela(context, folha: true).comRolagem(rolagem),
      ),
    );
  }
  if (escolhido != null) aoAbrirVendedor(escolhido!);
}

class RankingMeta extends StatelessWidget {
  const RankingMeta({
    super.key,
    required this.metricas,
    required this.periodo,
    required this.aoTocarVendedor,
    this.folha = true,
    this.rolagem,
  });

  final MetricasAgregadas metricas;
  final Periodo periodo;
  final ValueChanged<int> aoTocarVendedor;
  final bool folha;
  final ScrollController? rolagem;

  RankingMeta comRolagem(ScrollController controle) => RankingMeta(
    metricas: metricas,
    periodo: periodo,
    aoTocarVendedor: aoTocarVendedor,
    folha: folha,
    rolagem: controle,
  );

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    final ranking = calcularRankingMeta(metricas.porVendedor);
    final sla = formatarDuracaoCurta(metricas.slaRespostaSeg);

    final cabecalho = Padding(
      padding: EdgeInsets.fromLTRB(20, folha ? 0 : 20, 8, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'Ranking da meta de resposta',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: c.textoPrincipal,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${descreverPeriodo(periodo)} · meta: responder em até $sla',
                  style: TextStyle(fontSize: 13, color: c.textoApoio),
                ),
              ],
            ),
          ),
          Tooltip(
            triggerMode: TooltipTriggerMode.tap,
            showDuration: const Duration(seconds: 8),
            message:
                'Mediana: metade das respostas saiu mais rápido que isso.\n'
                'Média: a soma dos tempos dividida pelo número de respostas.\n'
                'p90: o maior tempo entre os 90% mais rápidos. Só 1 em cada '
                '10 respostas demorou mais.',
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Icon(Icons.help_outline, size: 22, color: c.textoSuave),
            ),
          ),
        ],
      ),
    );

    final itens = <Widget>[
      cabecalho,
      if (ranking.linhas.isEmpty)
        Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'Sem atividade de vendedores no período.',
            style: TextStyle(color: c.textoApoio),
          ),
        ),
      for (final linha in ranking.linhas) ...[
        Divider(height: 1, color: c.divisoria),
        _LinhaVendedor(
          linha,
          aoTocar: linha.grupo.vendedorId == null
              ? null
              : () => aoTocarVendedor(linha.grupo.vendedorId!),
        ),
      ],
      Divider(height: 1, color: c.divisoria),
      _TotalLoja(ranking),
      const SizedBox(height: 16),
    ];

    return Material(
      type: MaterialType.transparency,
      child: ListView(
        controller: rolagem,
        shrinkWrap: !folha,
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        children: itens,
      ),
    );
  }
}

class _LinhaVendedor extends StatelessWidget {
  const _LinhaVendedor(this.linha, {this.aoTocar});

  final LinhaRankingMeta linha;
  final VoidCallback? aoTocar;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    final g = linha.grupo;
    final t = g.tempoResposta;
    final detalhes = linha.semRespostas
        ? null
        : '${linha.respostasDentro} de ${g.respostas} '
              '${g.respostas == 1 ? 'resposta' : 'respostas'} · '
              'mediana ${formatarDuracaoCurta(t.p50Seg)} · '
              'média ${formatarDuracaoCurta(t.mediaSeg)} · '
              'p90 ${formatarDuracaoCurta(t.p90Seg)}';
    final falado = linha.semRespostas
        ? '${g.vendedorNome}, sem respostas no período'
        : '${linha.posicao}º, ${g.vendedorNome}, '
              '${formatarPercentual(linha.percentualDentro)} dentro da meta, '
              '${linha.respostasDentro} de ${g.respostas} respostas, '
              'mediana ${duracaoFalada(t.p50Seg)}, '
              'média ${duracaoFalada(t.mediaSeg)}, '
              'p90 ${duracaoFalada(t.p90Seg)}';

    return Semantics(
      button: aoTocar != null,
      label: falado,
      excludeSemantics: true,
      child: InkWell(
        onTap: aoTocar,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  linha.posicao?.toString() ?? '—',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: linha.semRespostas ? c.textoSuave : c.marcaTexto,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            g.vendedorNome,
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
                        // Com letra grande, quebra a linha em vez de estourar.
                        Flexible(
                          child: Text(
                            linha.semRespostas
                                ? 'Sem respostas no período'
                                : formatarPercentual(linha.percentualDentro),
                            textAlign: TextAlign.end,
                            style: TextStyle(
                              fontSize: linha.semRespostas ? 13 : 15,
                              fontWeight: linha.semRespostas
                                  ? FontWeight.w400
                                  : FontWeight.w700,
                              color: linha.semRespostas
                                  ? c.textoSuave
                                  : c.textoPrincipal,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (detalhes != null) ...[
                      const SizedBox(height: 6),
                      _Barra(linha.percentualDentro! / 100),
                      const SizedBox(height: 6),
                      Text(
                        detalhes,
                        style: TextStyle(fontSize: 13, color: c.textoApoio),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Barra no estilo do medidor: dentro da meta na cor da marca, o resto no
/// cinza do trilho.
class _Barra extends StatelessWidget {
  const _Barra(this.fracao);

  final double fracao;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: LinearProgressIndicator(
        value: fracao.clamp(0.0, 1.0),
        minHeight: 8,
        color: c.marca,
        backgroundColor: c.trilhoMedidor,
      ),
    );
  }
}

class _TotalLoja extends StatelessWidget {
  const _TotalLoja(this.ranking);

  final RankingMetaCalculado ranking;

  @override
  Widget build(BuildContext context) {
    final c = CoresEmplaKey.de(context);
    final percentual = ranking.percentualDentro;
    return Container(
      color: c.superficieElevada,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Total da loja',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: c.textoPrincipal,
                    ),
                  ),
                ),
                Text(
                  percentual == null ? '—' : formatarPercentual(percentual),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: c.textoPrincipal,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              percentual == null
                  ? 'Sem respostas no período'
                  : '${ranking.respostasDentro} de ${ranking.respostas} '
                        'respostas dentro da meta',
              style: TextStyle(fontSize: 13, color: c.textoApoio),
            ),
            const SizedBox(height: 4),
            Text(
              'Cada vendedor pesa na média pelo número de respostas que deu.',
              style: TextStyle(fontSize: 12, color: c.textoSuave),
            ),
          ],
        ),
      ),
    );
  }
}
