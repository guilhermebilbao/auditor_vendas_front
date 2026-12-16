import 'package:auditor_vendas_front/core/formatos.dart';
import 'package:auditor_vendas_front/features/atuacao/modelos.dart';
import 'package:auditor_vendas_front/features/atuacao/ranking_meta.dart';
import 'package:flutter_test/flutter_test.dart';

MetricasGrupo _vendedor(String nome, int respostas, int fora, {int id = 1}) {
  double? percentual;
  if (respostas > 0) {
    // A mesma conta do backend: uma casa, arredondando o meio para cima.
    final p = fora / respostas * 100;
    percentual = (p * 10 + 0.5).floor() / 10;
  }
  return MetricasGrupo(
    vendedorId: id,
    vendedorNome: nome,
    leads: 1,
    respostas: respostas,
    respostasForaSla: fora,
    percentualForaSla: percentual,
    tempoPrimeiraResposta: const Distribuicao(),
    tempoResposta: const Distribuicao(p50Seg: 120, mediaSeg: 240, p90Seg: 540),
    leadsAguardandoResposta: 0,
  );
}

void main() {
  group('ranking da meta de resposta (spec 35)', () {
    test(
      'ordem: % dentro, depois volume, depois nome; sem respostas no fim',
      () {
        final r = calcularRankingMeta([
          _vendedor('Juliana', 0, 0),
          _vendedor('Bruno', 10, 1), // 90%, 10 respostas
          _vendedor('Camila', 20, 2), // 90%, 20 respostas
          _vendedor('Ana', 20, 2), // 90%, 20 respostas: empate com a Camila
          _vendedor('Rafael', 140, 6), // 95,7%
          _vendedor('Diego', 0, 0),
        ]);
        expect(r.linhas.map((l) => l.grupo.vendedorNome), [
          'Rafael',
          'Ana',
          'Camila',
          'Bruno',
          'Diego',
          'Juliana',
        ]);
        expect(r.linhas.map((l) => l.posicao), [1, 2, 3, 4, null, null]);
        expect(r.linhas.first.respostasDentro, 134);
        expect(formatarPercentual(r.linhas.first.percentualDentro), '95,7%');
      },
    );

    test('total ponderado pelas respostas, igual ao cartão', () {
      final r = calcularRankingMeta([
        _vendedor('Rafael', 140, 6),
        _vendedor('Camila', 10, 1),
      ]);
      expect(r.respostas, 150);
      expect(r.respostasDentro, 143);
      // Média simples daria (95,7 + 90) / 2 = 92,9%.
      expect(formatarPercentual(r.percentualDentro), '95,3%');
    });

    test('o total bate com o cartão em todos os casos de arredondamento', () {
      for (var respostas = 1; respostas <= 400; respostas++) {
        for (var fora = 0; fora <= respostas; fora++) {
          final loja = _vendedor('Loja', respostas, fora);
          final cartao = formatarPercentual(100 - loja.percentualForaSla!);
          final r = calcularRankingMeta([_vendedor('A', respostas, fora)]);
          if (formatarPercentual(r.percentualDentro) != cartao) {
            fail(
              '$fora de $respostas: janela '
              '${formatarPercentual(r.percentualDentro)}, cartão $cartao',
            );
          }
        }
      }
    });

    test('sem vendedores com respostas, o total fica vazio', () {
      final r = calcularRankingMeta([_vendedor('Juliana', 0, 0)]);
      expect(r.percentualDentro, isNull);
      expect(r.linhas.single.posicao, isNull);
    });

    test('período e duração falada', () {
      expect(descreverPeriodo(const Periodo('30d', '', '')), 'Últimos 30 dias');
      expect(descreverPeriodo(const Periodo('hoje', '', '')), 'Hoje');
      expect(
        descreverPeriodo(
          const Periodo('personalizado', '2026-12-01', '2026-12-15'),
        ),
        '01/12/2026 a 15/12/2026',
      );
      expect(duracaoFalada(120), '2 minutos');
      expect(duracaoFalada(60), '1 minuto');
      expect(duracaoFalada(20), 'menos de 1 minuto');
      expect(duracaoFalada(84 * 60), '1 hora e 24 minutos');
      expect(duracaoFalada(null), 'sem dado');
    });
  });
}
