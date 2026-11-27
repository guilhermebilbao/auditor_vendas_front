import 'package:auditor_vendas_front/core/api/api_exception.dart';
import 'package:auditor_vendas_front/features/fipe/fipe_repo.dart';
import 'package:auditor_vendas_front/features/fipe/modelos.dart';
import 'package:auditor_vendas_front/features/fipe/painel_fipe.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../apoio.dart';

const _valor = {
  'centavos': 11234500,
  'texto': 'R\$ 112.345,00',
  'codigo_fipe': '014094-1',
  'marca': 'Honda',
  'modelo': 'Civic Sedan Touring 1.5 Turbo 16V Aut.',
  'ano_modelo': 2020,
  'combustivel': 'Gasolina',
  'mes_referencia': 'novembro de 2026',
  'desatualizado': false,
};

Map<String, dynamic> _resolucao({
  String situacao = 'incompleto',
  String dica = '',
  Map<String, dynamic> conhecido = const {},
  String? falta,
  List<Map<String, String>> candidatos = const [],
  Map<String, dynamic>? valor,
}) => {
  'situacao': situacao,
  'dica': dica,
  'conhecido': {
    'tipo': null,
    'marca': null,
    'versao': null,
    'ano_modelo': null,
    'combustivel': null,
    'ano': null,
    ...conhecido,
  },
  'falta': falta,
  'candidatos': candidatos,
  'valor': valor,
};

const _honda = {'codigo': '25', 'nome': 'Honda'};
const _touring = {
  'codigo': '9001',
  'nome': 'Civic Sedan Touring 1.5 Turbo 16V Aut.',
};
const _exl = {'codigo': '9002', 'nome': 'Civic Sedan EXL 2.0 Flex 16V Aut.'};

/// Repositório falso: [resolucoes] responde as chamadas de `resolver` na
/// ordem (um [ApiException] é lançado); as listas do modo manual vêm fixas.
class _RepoFipe implements FipeRepo {
  _RepoFipe(this.resolucoes);

  final List<Object> resolucoes;
  final chamadas = <String>[];

  @override
  Future<ResolucaoFipe> resolver(
    int leadId, {
    String? tipo,
    String? marca,
    String? modelo,
    String? ano,
  }) async {
    chamadas.add('resolver $tipo $marca $modelo $ano');
    final r = resolucoes.removeAt(0);
    if (r is ApiException) throw r;
    return ResolucaoFipe.deJson(r as Map<String, dynamic>);
  }

  @override
  Future<List<ItemFipe>> marcas(String tipo) async {
    chamadas.add('marcas $tipo');
    return const [ItemFipe('25', 'Honda'), ItemFipe('59', 'VW - VolksWagen')];
  }

  @override
  Future<List<ItemFipe>> modelos(String tipo, String marca) async {
    chamadas.add('modelos $tipo $marca');
    return const [ItemFipe('5585', 'AMAROK CD2.0 16V TDI 4x2 Die')];
  }

  @override
  Future<List<ItemFipe>> anos(String tipo, String marca, String modelo) async {
    chamadas.add('anos $tipo $marca $modelo');
    return const [ItemFipe('2011-3', '2011 Diesel')];
  }

  @override
  Future<ValorFipe> valor(
    String tipo,
    String marca,
    String modelo,
    String ano,
  ) async {
    chamadas.add('valor $tipo $marca $modelo $ano');
    return ValorFipe.deJson({
      ..._valor,
      'texto': 'R\$ 59.777,00',
      'marca': 'VW - VolksWagen',
      'modelo': 'AMAROK CD2.0 16V TDI 4x2 Die',
      'ano_modelo': 2011,
    });
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Future<void> _abrir(WidgetTester tester, _RepoFipe repo) async {
  tester.view.physicalSize = const Size(800, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app(PainelFipe(repo: repo, leadId: 7)));
  await tester.pumpAndSettle();
}

void main() {
  test('modelos: lê a resolução e o valor, e tolera campos ausentes', () {
    final r = ResolucaoFipe.deJson(
      _resolucao(
        conhecido: {'tipo': 'carros', 'marca': _honda, 'ano_modelo': 2020},
        falta: 'versao',
        candidatos: [_touring],
      ),
    );
    expect(r.tipo, 'carros');
    expect(r.marca?.nome, 'Honda');
    expect(r.anoModelo, 2020);
    expect(r.falta, PassoFipe.versao);
    expect(r.candidatos.single.codigo, '9001');
    expect(r.completo, isFalse);

    final vazio = ResolucaoFipe.deJson(const {});
    expect(vazio.tipo, isNull);
    expect(vazio.candidatos, isEmpty);
    expect(vazio.valor, isNull);

    final v = ValorFipe.deJson(_valor);
    expect(v.centavos, 11234500);
    expect(v.texto, 'R\$ 112.345,00');
    expect(ValorFipe.deJson({..._valor, 'ano_modelo': 32000}).zeroKm, isTrue);
  });

  test('busca sem acentos nem maiúsculas', () {
    expect(semAcentos(' Caminhão Elétrico '), 'caminhao eletrico');
  });

  testWidgets('completo: mostra o valor direto', (tester) async {
    final repo = _RepoFipe([
      _resolucao(
        situacao: 'completo',
        dica: 'Civic Touring 2020',
        conhecido: {
          'tipo': 'carros',
          'marca': _honda,
          'versao': _touring,
          'ano': {'codigo': '2020-1', 'nome': '2020 Gasolina'},
        },
        valor: _valor,
      ),
    ]);
    await _abrir(tester, repo);

    expect(find.text('R\$ 112.345,00'), findsOneWidget);
    expect(find.text('Código FIPE 014094-1'), findsOneWidget);
    expect(find.text('Tabela FIPE de novembro de 2026'), findsOneWidget);
    expect(find.text('2020 · Gasolina'), findsOneWidget);
    expect(find.text('Na conversa: Civic Touring 2020'), findsOneWidget);
    expect(find.textContaining('não respondeu agora'), findsNothing);
    expect(find.text('Trocar'), findsNWidgets(4));
    expect(repo.chamadas, ['resolver null null null null']);
  });

  testWidgets('valor do cache vencido: aviso de desatualizado', (tester) async {
    final repo = _RepoFipe([
      _resolucao(
        situacao: 'completo',
        valor: {..._valor, 'desatualizado': true},
      ),
    ]);
    await _abrir(tester, repo);
    expect(
      find.text('Valor da última consulta; a FIPE não respondeu agora.'),
      findsOneWidget,
    );
  });

  testWidgets('incompleto: pergunta a versão e segue com a escolha', (
    tester,
  ) async {
    final repo = _RepoFipe([
      _resolucao(
        dica: 'Civic 2020',
        conhecido: {'tipo': 'carros', 'marca': _honda, 'ano_modelo': 2020},
        falta: 'versao',
        candidatos: [_touring, _exl],
      ),
      _resolucao(
        situacao: 'completo',
        conhecido: {
          'tipo': 'carros',
          'marca': _honda,
          'versao': _touring,
          'ano': {'codigo': '2020-1', 'nome': '2020 Gasolina'},
        },
        valor: _valor,
      ),
    ]);
    await _abrir(tester, repo);

    expect(find.text('Qual a versão?'), findsOneWidget);
    expect(find.text('Honda'), findsOneWidget);
    expect(find.text('Ano na conversa: 2020'), findsOneWidget);
    // Duas opções: sem campo de busca.
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.text(_touring['nome']!));
    await tester.pumpAndSettle();

    // A escolha vai junto com as anteriores; o ano sai da conversa.
    expect(repo.chamadas.last, 'resolver carros 25 9001 null');
    expect(find.text('R\$ 112.345,00'), findsOneWidget);
  });

  testWidgets('sem dados: dica em destaque e começa pelo tipo', (tester) async {
    final repo = _RepoFipe([
      _resolucao(
        situacao: 'sem_dados',
        dica: 'SUV até 100 mil',
        falta: 'tipo',
        candidatos: [
          {'codigo': 'carros', 'nome': 'Carro'},
          {'codigo': 'motos', 'nome': 'Moto'},
          {'codigo': 'caminhoes', 'nome': 'Caminhão'},
        ],
      ),
      _resolucao(
        dica: 'SUV até 100 mil',
        conhecido: {'tipo': 'carros'},
        falta: 'marca',
        candidatos: [_honda],
      ),
    ]);
    await _abrir(tester, repo);

    expect(find.text('Na conversa: SUV até 100 mil'), findsOneWidget);
    expect(find.text('Carro, moto ou caminhão?'), findsOneWidget);

    await tester.tap(find.text('Carro'));
    await tester.pumpAndSettle();
    expect(repo.chamadas.last, 'resolver carros null null null');
    expect(find.text('Qual a marca?'), findsOneWidget);
  });

  testWidgets('"Trocar" passa ao modo manual, sem a auditoria', (tester) async {
    final repo = _RepoFipe([
      _resolucao(
        conhecido: {'tipo': 'carros', 'marca': _honda},
        falta: 'versao',
        candidatos: [_touring],
      ),
    ]);
    await _abrir(tester, repo);

    // Trocar a marca: a lista vem de /fipe/marcas, não da auditoria.
    await tester.tap(find.text('Trocar').at(1));
    await tester.pumpAndSettle();
    expect(repo.chamadas.last, 'marcas carros');
    expect(find.text('Qual a marca?'), findsOneWidget);

    await tester.tap(find.text('VW - VolksWagen'));
    await tester.pumpAndSettle();
    expect(repo.chamadas.last, 'modelos carros 59');

    await tester.tap(find.text('AMAROK CD2.0 16V TDI 4x2 Die'));
    await tester.pumpAndSettle();
    expect(repo.chamadas.last, 'anos carros 59 5585');

    await tester.tap(find.text('2011 Diesel'));
    await tester.pumpAndSettle();
    expect(repo.chamadas.last, 'valor carros 59 5585 2011-3');
    expect(find.text('R\$ 59.777,00'), findsOneWidget);
    expect(
      repo.chamadas.where((c) => c.startsWith('resolver')).length,
      1,
      reason: 'a auditoria só é usada na abertura',
    );

    // Consultar outro veículo: volta ao tipo.
    await tester.tap(find.text('Consultar outro veículo'));
    await tester.pumpAndSettle();
    expect(find.text('Carro, moto ou caminhão?'), findsOneWidget);
  });

  testWidgets('lista longa: busca sem acento', (tester) async {
    final repo = _RepoFipe([
      _resolucao(
        conhecido: {'tipo': 'carros'},
        falta: 'marca',
        candidatos: [
          for (final n in [
            'Citroën',
            'Fiat',
            'Ford',
            'GM - Chevrolet',
            'Honda',
            'Hyundai',
            'Jeep',
            'Renault',
            'VW - VolksWagen',
          ])
            {'codigo': n, 'nome': n},
        ],
      ),
    ]);
    await _abrir(tester, repo);

    await tester.enterText(find.byType(TextField), 'citroen');
    await tester.pump();
    expect(find.text('Citroën'), findsOneWidget);
    expect(find.text('Fiat'), findsNothing);
  });

  testWidgets('FIPE fora do ar: mensagem e "Tentar de novo"', (tester) async {
    final repo = _RepoFipe([
      const ApiException(status: 503, codigo: 'FIPE_INDISPONIVEL'),
      _resolucao(situacao: 'completo', valor: _valor),
    ]);
    await _abrir(tester, repo);

    expect(
      find.text(
        'A consulta FIPE está fora do ar agora. Tente de novo em alguns '
        'minutos.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Tentar de novo'));
    await tester.pumpAndSettle();
    expect(find.text('R\$ 112.345,00'), findsOneWidget);
  });
}
