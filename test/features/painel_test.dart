import 'package:auditor_vendas_front/app/tema.dart';
import 'package:auditor_vendas_front/core/api/pagina.dart';
import 'package:auditor_vendas_front/core/formatos.dart';
import 'package:auditor_vendas_front/core/sessao/modelos.dart';
import 'package:auditor_vendas_front/core/sessao/sessao.dart';
import 'package:auditor_vendas_front/features/atuacao/atuacao_repo.dart';
import 'package:auditor_vendas_front/features/atuacao/modelos.dart';
import 'package:auditor_vendas_front/features/atuacao/painel_blocos.dart';
import 'package:auditor_vendas_front/features/atuacao/painel_tela.dart';
import 'package:auditor_vendas_front/features/leads/curtida.dart';
import 'package:auditor_vendas_front/features/leads/leads_repo.dart';
import 'package:auditor_vendas_front/features/leads/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _SessaoFixa extends SessaoNotifier {
  @override
  EstadoSessao build() => const EstadoSessao(
    StatusSessao.logado,
    usuario: Usuario(
      id: 1,
      nome: 'Mariana Souza',
      email: 'm@loja.com',
      papel: 'gerente',
      ativo: true,
      senhaDefinida: true,
    ),
    loja: Loja(
      id: 'l1',
      nome: 'Auto Center Exemplo de Nome Bem Comprido',
      retencaoMeses: 12,
      slaRespostaMin: 15,
      horarioComercial: {},
      pesosCriterios: {},
      nomeCurtoInformado: 'Exemplo',
    ),
  );
}

MetricasGrupo _grupo({
  int? vendedorId,
  String nome = '',
  double? foraSla = 20.9,
  int aguardando = 18,
  int respostas = 100,
  int respostasForaSla = 21,
}) => MetricasGrupo(
  vendedorId: vendedorId,
  vendedorNome: nome,
  leads: 27,
  respostas: respostas,
  respostasForaSla: respostasForaSla,
  percentualForaSla: foraSla,
  tempoPrimeiraResposta: const Distribuicao(p50Seg: 60),
  tempoResposta: const Distribuicao(p50Seg: 60, p90Seg: 5040),
  leadsAguardandoResposta: aguardando,
);

/// Só o que a fila do Painel chama ao curtir (spec 34).
class _RepoCurtidas implements LeadsRepo {
  final chamadas = <(int, bool)>[];
  bool falhar = false;

  @override
  Future<void> curtir(int id, {required bool curtido}) async {
    chamadas.add((id, curtido));
    if (falhar) throw Exception('sem conexão');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Lead _lead(
  int id,
  String nome,
  Duration espera, {
  int vendedor = 1,
  bool curtido = false,
}) => Lead(
  id: id,
  vendedorId: vendedor,
  vendedorNome: vendedor == 1 ? 'Guilherme Vendedor' : 'Ana Vendedora',
  telefone: '554891141595',
  pushName: nome,
  temperatura: '',
  ultimaMensagemEm: DateTime.now().subtract(espera),
  ultimaMensagem: '',
  aguardandoResposta: true,
  totalMensagens: 3,
  curtido: curtido,
);

Future<void> _abrirPainel(
  WidgetTester tester, {
  required Size tamanho,
  required Brightness brilho,
  int aguardando = 18,
  List<Lead>? fila,
  List<Lead> curtidos = const [],
  LeadsRepo? repo,
  MetricasAgregadas? metricasFixas,
}) async {
  tester.view.physicalSize = tamanho;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  final metricas =
      metricasFixas ??
      MetricasAgregadas(
        slaRespostaSeg: 900,
        total: _grupo(aguardando: aguardando),
        porVendedor: [_grupo(vendedorId: 1, nome: 'Guilherme Vendedor')],
      );
  final roteador = GoRouter(
    routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => PainelTela(periodo: Periodo.deTipo('30d')),
      ),
      GoRoute(
        path: '/vendedores/:id',
        builder: (_, estado) => Scaffold(
          body: Text(
            'Tela do vendedor ${estado.pathParameters['id']} '
            '${estado.uri.queryParameters['periodo']}',
          ),
        ),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessaoProvider.overrideWith(_SessaoFixa.new),
        metricasProvider.overrideWith((ref, _) async => metricas),
        esquecidosCurtidosProvider.overrideWith(
          (ref, _) async => Pagina(curtidos, null),
        ),
        if (repo != null) leadsRepoProvider.overrideWithValue(repo),
        esquecidosProvider.overrideWith(
          (ref, _) async => Pagina(
            fila ??
                [
                  _lead(1, 'Davi', const Duration(hours: 5)),
                  _lead(2, '', const Duration(days: 4)),
                  _lead(3, 'Carla', const Duration(hours: 9), vendedor: 2),
                ],
            null,
          ),
        ),
      ],
      child: MaterialApp.router(
        theme: tema(brilho),
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: roteador,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('Painel em várias telas e nos dois temas', () {
    const tamanhos = {
      'celular pequeno': Size(320, 640),
      'celular': Size(412, 915),
      'tablet retrato': Size(600, 1000),
      'tablet deitado': Size(1000, 700),
    };
    for (final brilho in Brightness.values) {
      for (final t in tamanhos.entries) {
        testWidgets('${t.key}, tema ${brilho.name}: sem estouro de layout', (
          tester,
        ) async {
          await _abrirPainel(tester, tamanho: t.value, brilho: brilho);
          // Um overflow faria o teste falhar com exceção de renderização.
          expect(tester.takeException(), isNull);
          expect(find.text('PRECISA DE ATENÇÃO AGORA'), findsOneWidget);
          expect(find.text('79,1%'), findsOneWidget);
          expect(find.textContaining('Mariana'), findsOneWidget);
        });
      }
    }

    testWidgets('texto grande (acessibilidade) no celular não estoura', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _abrirPainel(
        tester,
        tamanho: const Size(360, 780),
        brilho: Brightness.light,
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('lista agrupa por vendedor, sem "Vendedor:" em cada linha', (
    tester,
  ) async {
    await _abrirPainel(
      tester,
      tamanho: const Size(600, 3000),
      brilho: Brightness.dark,
    );
    expect(find.text('Guilherme Vendedor'), findsWidgets);
    expect(find.text('2 clientes'), findsOneWidget);
    expect(find.text('1 cliente'), findsOneWidget);
    expect(find.textContaining('Vendedor:'), findsNothing);
    expect(find.text('Contato sem nome'), findsOneWidget);
    expect(find.text('+55 (48) 9114-1595'), findsOneWidget);
    expect(find.text('Exemplo · by'), findsOneWidget);
  });

  testWidgets('sem ninguém esperando: card "Tudo respondido!"', (tester) async {
    await _abrirPainel(
      tester,
      tamanho: const Size(600, 3000),
      brilho: Brightness.light,
      aguardando: 0,
      fila: const [],
    );
    expect(find.text('Tudo respondido!'), findsOneWidget);
    expect(find.text('Responder agora'), findsNothing);
    expect(
      find.textContaining('Nenhum cliente esperando há mais de 2 horas'),
      findsOneWidget,
    );
  });

  group('regras do Painel', () {
    test('período anterior tem o mesmo tamanho e termina na véspera', () {
      final p = const Periodo('personalizado', '2026-11-09', '2026-12-08');
      final a = p.anterior();
      expect(a.desde, '2026-10-10');
      expect(a.ate, '2026-11-08');
      final hoje = const Periodo('hoje', '2026-12-08', '2026-12-08').anterior();
      expect((hoje.desde, hoje.ate), ('2026-12-07', '2026-12-07'));
    });

    test('duração curta', () {
      expect(formatarDuracaoCurta(null), '—');
      expect(formatarDuracaoCurta(20), '< 1 min');
      expect(formatarDuracaoCurta(60), '1 min');
      expect(formatarDuracaoCurta(5040), '1h24');
      expect(formatarDuracaoCurta(3600), '1h00');
      expect(formatarDuracaoCurta(86400), '1 dia');
      expect(formatarDuracaoCurta(3 * 86400 + 100), '3 dias');
    });

    test('saudação pelo relógio da loja (UTC-3)', () {
      DateTime loja(int hora) => DateTime.utc(2026, 12, 8, hora + 3);
      expect(saudacao(agora: loja(5)), 'Bom dia');
      expect(saudacao(agora: loja(11)), 'Bom dia');
      expect(saudacao(agora: loja(12)), 'Boa tarde');
      expect(saudacao(agora: loja(17)), 'Boa tarde');
      expect(saudacao(agora: loja(18)), 'Boa noite');
      expect(saudacao(agora: loja(4)), 'Boa noite');
    });

    test('iniciais', () {
      expect(iniciais('Auto Center Completta'), 'AC');
      expect(iniciais('guilherme'), 'G');
      expect(iniciais('  '), '?');
    });

    test('variação em pontos', () {
      expect(formatarVariacaoPontos(1.25), '▲ +1,3 pts');
      expect(formatarVariacaoPontos(-0.8), '▼ -0,8 pts');
      expect(formatarVariacaoPontos(0.01), '= 0 pts');
    });

    test('grupos e linhas do maior para o menor tempo de espera', () {
      final grupos = agruparPorVendedor([
        _lead(1, 'a', const Duration(hours: 3)),
        _lead(2, 'b', const Duration(hours: 9), vendedor: 2),
        _lead(3, 'c', const Duration(hours: 5)),
      ]);
      expect(grupos.map((g) => g.$1), ['Ana Vendedora', 'Guilherme Vendedor']);
      expect(grupos[1].$2.map((l) => l.pushName), ['c', 'a']);
    });
  });

  group('leads curtidos na fila (spec 34)', () {
    testWidgets('grupo Curtidos no topo, com o vendedor, sem repetir', (
      tester,
    ) async {
      final fernanda = _lead(
        5,
        'Fernanda Costa',
        const Duration(hours: 2),
        vendedor: 2,
        curtido: true,
      );
      final ricardo = _lead(
        4,
        'Ricardo Almeida',
        const Duration(hours: 3),
        curtido: true,
      );
      await _abrirPainel(
        tester,
        tamanho: const Size(412, 2400),
        brilho: Brightness.light,
        // A Fernanda veio nas duas consultas; o Ricardo ficou de fora da
        // página da fila geral, mas aparece pela consulta dos curtidos.
        fila: [_lead(1, 'Davi', const Duration(hours: 5)), fernanda],
        curtidos: [fernanda, ricardo],
      );
      expect(tester.takeException(), isNull);

      final curtidos = tester.getTopLeft(find.text('Curtidos'));
      final grupoVendedor = tester.getTopLeft(
        find.text('Guilherme Vendedor').first,
      );
      expect(curtidos.dy, lessThan(grupoVendedor.dy));
      // Quem espera há mais tempo primeiro, com o nome do vendedor na linha.
      expect(
        tester.getTopLeft(find.text('Ricardo Almeida')).dy,
        lessThan(tester.getTopLeft(find.text('Fernanda Costa')).dy),
      );
      expect(
        find.text('Guilherme Vendedor · Aguardando resposta'),
        findsOneWidget,
      );
      expect(find.text('Ana Vendedora · Aguardando resposta'), findsOneWidget);
      // A Fernanda não se repete no grupo da Ana, que fica vazio e some.
      expect(find.text('Fernanda Costa'), findsOneWidget);
      expect(find.text('Ana Vendedora'), findsNothing);
    });

    testWidgets('sem curtidos esperando, o grupo não aparece', (tester) async {
      await _abrirPainel(
        tester,
        tamanho: const Size(412, 2400),
        brilho: Brightness.dark,
      );
      expect(find.text('Curtidos'), findsNothing);
      expect(find.byTooltip('Curtir'), findsNWidgets(3));
    });

    testWidgets('descurtir e curtir na fila mudam o grupo na hora', (
      tester,
    ) async {
      final repo = _RepoCurtidas();
      final ricardo = _lead(
        4,
        'Ricardo Almeida',
        const Duration(hours: 3),
        curtido: true,
      );
      await _abrirPainel(
        tester,
        tamanho: const Size(412, 2400),
        brilho: Brightness.light,
        fila: [_lead(1, 'Davi', const Duration(hours: 5)), ricardo],
        curtidos: [ricardo],
        repo: repo,
      );
      expect(find.text('Curtidos'), findsOneWidget);

      await tester.tap(find.byTooltip('Descurtir'));
      await tester.pump();
      expect(repo.chamadas, [(4, false)]);
      expect(find.text('Curtidos'), findsNothing);
      expect(
        find.text('Guilherme Vendedor'),
        findsNWidgets(2),
      ); // grupo e tabela

      // Curtir o Davi o leva para o grupo, com o nome do vendedor.
      await tester.tap(find.byTooltip('Curtir').first);
      await tester.pump();
      expect(repo.chamadas.last.$2, isTrue);
      expect(find.text('Curtidos'), findsOneWidget);
      expect(find.textContaining('Guilherme Vendedor · '), findsOneWidget);
    });

    testWidgets('se a chamada falhar, o coração volta e o erro aparece', (
      tester,
    ) async {
      final repo = _RepoCurtidas()..falhar = true;
      await _abrirPainel(
        tester,
        tamanho: const Size(412, 2400),
        brilho: Brightness.light,
        fila: [_lead(1, 'Davi', const Duration(hours: 5))],
        repo: repo,
      );
      await tester.tap(find.byTooltip('Curtir'));
      await tester.pumpAndSettle();
      expect(find.text('Curtidos'), findsNothing);
      expect(find.byTooltip('Curtir'), findsOneWidget);
      expect(find.byType(SnackBar), findsOneWidget);
    });

    test('separarCurtidos: um lead num grupo só, pela curtida do aparelho', () {
      final a = _lead(1, 'a', const Duration(hours: 1), curtido: true);
      final b = _lead(2, 'b', const Duration(hours: 4));
      final c = _lead(3, 'c', const Duration(hours: 6), curtido: true);
      final r = separarCurtidos([a, b], [a, c], (l) => l.curtido || l.id == 2);
      expect(r.curtidos.map((l) => l.id), [3, 2, 1]);
      expect(r.resto, isEmpty);
      final s = separarCurtidos([a, b], [a], (l) => l.id != 1 && l.curtido);
      expect(s.curtidos, isEmpty);
      expect(s.resto.map((l) => l.id), [1, 2]);
    });
  });

  group('ranking da meta de resposta (spec 35)', () {
    // Rafael: 134 de 140 (4,3% fora); Camila: 9 de 10 (10% fora); Bruno sem
    // respostas. Loja: 143 de 150, 4,7% fora.
    final metricas = MetricasAgregadas(
      slaRespostaSeg: 900,
      total: _grupo(foraSla: 4.7, respostas: 150, respostasForaSla: 7),
      porVendedor: [
        _grupo(
          vendedorId: 2,
          nome: 'Camila Rocha',
          foraSla: 10,
          respostas: 10,
          respostasForaSla: 1,
        ),
        _grupo(
          vendedorId: 3,
          nome: 'Bruno Alves',
          foraSla: null,
          respostas: 0,
          respostasForaSla: 0,
        ),
        _grupo(
          vendedorId: 1,
          nome: 'Rafael Lima',
          foraSla: 4.3,
          respostas: 140,
          respostasForaSla: 6,
        ),
      ],
    );

    testWidgets('tocar no cartão abre o ranking; tocar no vendedor abre a '
        'tela dele', (tester) async {
      await _abrirPainel(
        tester,
        tamanho: const Size(412, 2400),
        brilho: Brightness.light,
        metricasFixas: metricas,
      );
      expect(find.text('95,3%'), findsOneWidget); // o cartão
      await tester.tap(find.text('Respostas dentro da meta'));
      await tester.pumpAndSettle();

      expect(find.text('Ranking da meta de resposta'), findsOneWidget);
      expect(
        find.text('Últimos 30 dias · meta: responder em até 15 min'),
        findsOneWidget,
      );
      expect(find.text('143 de 150 respostas dentro da meta'), findsOneWidget);
      expect(find.text('95,3%'), findsNWidgets(2)); // cartão e total iguais
      expect(find.text('Sem respostas no período'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Rafael Lima').last).dy,
        lessThan(tester.getTopLeft(find.text('Camila Rocha').last).dy),
      );
      expect(
        find.textContaining('134 de 140 respostas · mediana 1 min'),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(
          RegExp(r'^1º, Rafael Lima, 95,7% dentro da meta, 134 de 140'),
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Camila Rocha').last);
      await tester.pumpAndSettle();
      expect(find.text('Tela do vendedor 2 30d'), findsOneWidget);
    });

    testWidgets('sem respostas no período, o cartão não abre o ranking', (
      tester,
    ) async {
      await _abrirPainel(
        tester,
        tamanho: const Size(412, 2400),
        brilho: Brightness.dark,
        metricasFixas: MetricasAgregadas(
          slaRespostaSeg: 900,
          total: _grupo(foraSla: null, respostas: 0, respostasForaSla: 0),
          porVendedor: const [],
        ),
      );
      expect(find.text('Sem respostas no período'), findsOneWidget);
      await tester.tap(find.text('Respostas dentro da meta'));
      await tester.pumpAndSettle();
      expect(find.text('Ranking da meta de resposta'), findsNothing);
    });

    testWidgets('celular pequeno com letra grande: sem estouro de layout', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 1.6;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _abrirPainel(
        tester,
        tamanho: const Size(320, 3000),
        brilho: Brightness.dark,
        metricasFixas: metricas,
      );
      await tester.tap(find.text('Respostas dentro da meta'));
      await tester.pumpAndSettle();
      expect(find.text('Ranking da meta de resposta'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no desktop, abre como diálogo', (tester) async {
      await _abrirPainel(
        tester,
        tamanho: const Size(1280, 1600),
        brilho: Brightness.light,
        metricasFixas: metricas,
      );
      await tester.tap(find.text('Respostas dentro da meta'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
