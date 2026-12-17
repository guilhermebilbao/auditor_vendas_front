import 'package:auditor_vendas_front/features/atuacao/atuacao_tela.dart';
import 'package:auditor_vendas_front/features/atuacao/modelos.dart';
import 'package:auditor_vendas_front/widgets/hexagono_notas.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../apoio.dart';

ItemRanking _item(
  String nome, {
  int id = 1,
  int leads = 1,
  double? nota = 7,
  Map<String, double?> criterios = const {},
}) => ItemRanking(
  posicao: nota == null ? null : id,
  vendedorId: id,
  vendedorNome: nome,
  ativo: true,
  leadsAuditados: leads,
  notaMedia: nota,
  notasCriterios: criterios,
);

const _notasAna = <String, double?>{
  'agilidade': 7.3,
  'rapport': 4.5,
  'qualificacao': 3.5,
  'contorno_objecoes': 4.0,
  'conducao_fechamento': 3.5,
  'comunicacao': 5.0,
};

void main() {
  group('média da equipe (spec 40)', () {
    test('ponderada pelos leads auditados, sem quem não tem nota', () {
      final m = mediaDaEquipe([
        _item('Ana', leads: 3, criterios: {'agilidade': 8, 'rapport': 6}),
        _item('Bia', id: 2, leads: 1, criterios: {'agilidade': 4}),
        _item('Caio', id: 3, leads: 0, nota: null),
      ])!;
      expect(m['agilidade'], closeTo((8 * 3 + 4) / 4, 1e-9));
      // Bia não tem nota em rapport: só a Ana entra.
      expect(m['rapport'], 6);
      expect(m['comunicacao'], isNull);
    });

    test('nula quando só um vendedor tem nota', () {
      expect(
        mediaDaEquipe([
          _item('Ana', criterios: _notasAna),
          _item('Caio', id: 2, nota: null),
        ]),
        isNull,
      );
    });
  });

  group('hexágono das notas (spec 40)', () {
    testWidgets('critério sem nota aparece como "—" e o leitor lê a lista', (
      tester,
    ) async {
      final notas = {..._notasAna, 'comunicacao': null};
      const ref = {'agilidade': 6.1};
      await tester.pumpWidget(
        app(
          SingleChildScrollView(
            child: HexagonoNotas(notas: notas, nome: 'Ana', referencia: ref),
          ),
        ),
      );
      expect(find.text('Comunicação —', findRichText: true), findsOneWidget);
      expect(find.text('Agilidade 7,3', findRichText: true), findsOneWidget);
      expect(find.text('Média da equipe'), findsOneWidget);
      expect(
        const HexagonoNotas(
          notas: _notasAna,
          nome: 'Ana',
          referencia: ref,
        ).descricao(),
        startsWith(
          'Gráfico hexagonal das notas. Agilidade 7,3, média da equipe 6,1. '
          'Rapport 4,5, média da equipe —.',
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('sem referência, sem item da equipe na legenda', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(const HexagonoNotas(notas: _notasAna, nome: 'Ana')),
      );
      expect(find.text('Média da equipe'), findsNothing);
      expect(
        const HexagonoNotas(notas: _notasAna, nome: 'Ana').descricao(),
        isNot(contains('média da equipe')),
      );
    });

    testWidgets('a escolha do seletor vale para os outros cartões', (
      tester,
    ) async {
      final itens = [
        _item('Ana', leads: 3, criterios: _notasAna),
        _item('Bia', id: 2, criterios: _notasAna),
        _item('Caio', id: 3, nota: null),
      ];
      final media = mediaDaEquipe(itens);
      var hexagono = false;
      tester.view.physicalSize = const Size(800, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        app(
          StatefulBuilder(
            builder: (context, setState) => ListView(
              children: [
                for (final i in itens)
                  ItemRankingCartao(
                    i,
                    mediaEquipe: media,
                    hexagono: hexagono,
                    aoMudarModo: (h) => setState(() => hexagono = h),
                  ),
              ],
            ),
          ),
        ),
      );

      for (var k = 0; k < 3; k++) {
        await tester.tap(find.byTooltip('Mostrar os critérios').first);
        await tester.pump();
      }
      // Caio não tem nota: só dois seletores.
      expect(find.byType(SegmentedButton<bool>), findsNWidgets(2));
      expect(find.byType(HexagonoNotas), findsNothing);

      await tester.tap(find.text('Hexágono').first);
      await tester.pump();
      expect(find.byType(HexagonoNotas), findsNWidgets(2));
      expect(find.text('Média da equipe'), findsNWidgets(2));

      await tester.tap(find.text('Barras').last);
      await tester.pump();
      expect(find.byType(HexagonoNotas), findsNothing);
    });

    for (final brilho in Brightness.values) {
      testWidgets(
        'celular de 320 px com letra grande, tema ${brilho.name}: sem estouro',
        (tester) async {
          tester.view.physicalSize = const Size(320, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          tester.platformDispatcher.textScaleFactorTestValue = 1.6;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

          await tester.pumpWidget(
            MaterialApp(
              theme: ThemeData(brightness: brilho),
              home: Scaffold(
                body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    ItemRankingCartao(
                      _item(
                        'Guilherme Vendedor de Nome Comprido',
                        criterios: _notasAna,
                      ),
                      mediaEquipe: _notasAna,
                      hexagono: true,
                      aoMudarModo: (_) {},
                    ),
                  ],
                ),
              ),
            ),
          );
          await tester.tap(find.byTooltip('Mostrar os critérios'));
          await tester.pump();
          expect(find.byType(HexagonoNotas), findsOneWidget);
          expect(tester.takeException(), isNull);
        },
      );
    }
  });
}
