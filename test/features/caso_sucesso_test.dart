import 'package:auditor_vendas_front/core/api/api_exception.dart';
import 'package:auditor_vendas_front/core/api/pagina.dart';
import 'package:auditor_vendas_front/core/formatos.dart';
import 'package:auditor_vendas_front/features/admin/admin_repo.dart';
import 'package:auditor_vendas_front/features/admin/modelos.dart';
import 'package:auditor_vendas_front/features/conversa/conversa_view.dart';
import 'package:auditor_vendas_front/features/leads/caso_sucesso.dart';
import 'package:auditor_vendas_front/features/leads/casos_tela.dart';
import 'package:auditor_vendas_front/features/leads/leads_repo.dart';
import 'package:auditor_vendas_front/features/leads/modelos.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Só o que a marcação e a tela dos casos chamam.
class _RepoCasos implements LeadsRepo {
  final marcados = <(int, String, String)>[];
  final consultas = <FiltrosCasos>[];
  List<ItemCasoSucesso> itens = const [];
  Object? erro;

  @override
  Future<CasoSucesso> marcarCaso(
    int id, {
    required String motivo,
    String comentario = '',
  }) async {
    marcados.add((id, motivo, comentario));
    return CasoSucesso(
      id: 1,
      leadId: id,
      motivo: motivo,
      marcadoEm: DateTime(2026, 12, 12),
    );
  }

  @override
  Future<Pagina<ItemCasoSucesso>> casos(
    FiltrosCasos filtros, {
    String? cursor,
    int limite = 30,
  }) async {
    consultas.add(filtros);
    if (erro != null) throw erro!;
    return Pagina(itens, null);
  }

  @override
  Future<String> exportarCaso(int id) async =>
      'Caso de sucesso — Venda fechada\n[10/12 14:32] Cliente: Oi';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ItemCasoSucesso _item({String? disponivelAte, String? comentario}) =>
    ItemCasoSucesso.deJson({
      'id': 3,
      'lead_id': 7,
      'vendedor_id': 2,
      'motivo': 'venda',
      'comentario': comentario,
      'marcado_por_nome': 'Marcos Ferreira',
      'marcado_em': '2026-12-12T10:00:00-03:00',
      'lead': {
        'id': 7,
        'nome': 'Ricardo Almeida',
        'telefone': '5548999991234',
        'vendedor_id': 2,
        'vendedor_nome': 'Rafael Lima',
      },
      'nota_auditoria': 9.1,
      'disponivel_ate': disponivelAte,
    });

Future<_RepoCasos> _abrirCasos(
  WidgetTester tester, {
  FiltrosCasos filtros = const FiltrosCasos(),
  List<ItemCasoSucesso> itens = const [],
  Object? erro,
}) async {
  final repo = _RepoCasos()
    ..itens = itens
    ..erro = erro;
  final roteador = GoRouter(
    initialLocation: filtros.paraRota(),
    routes: [
      GoRoute(
        path: '/casos-sucesso',
        builder: (_, estado) =>
            CasosTela(filtros: FiltrosCasos.daUrl(estado.uri.queryParameters)),
      ),
      GoRoute(
        path: '/leads/:id',
        builder: (_, estado) =>
            Scaffold(body: Text('Conversa ${estado.pathParameters['id']}')),
      ),
    ],
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        leadsRepoProvider.overrideWithValue(repo),
        vendedoresProvider.overrideWith(
          (ref) async => const [
            Vendedor(
              id: 2,
              nome: 'Rafael Lima',
              telefone: '',
              email: '',
              ativo: true,
            ),
          ],
        ),
      ],
      child: MaterialApp.router(
        locale: const Locale('pt', 'BR'),
        supportedLocales: const [Locale('pt', 'BR')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        routerConfig: roteador,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  group('casos de sucesso: modelos (spec 36)', () {
    test('lista: sucesso booleano; detalhe: o caso inteiro ou nulo', () {
      expect(Lead.deJson({'id': 1, 'sucesso': true}).sucesso, isTrue);
      expect(Lead.deJson({'id': 1}).sucesso, isFalse);

      final comCaso = LeadDetalhe.deJson({
        'id': 1,
        'sucesso': {
          'id': 9,
          'lead_id': 1,
          'motivo': 'negociacao',
          'comentario': '  ',
          'marcado_por_nome': 'Marcos',
          'marcado_em': '2026-12-12T10:00:00-03:00',
        },
      });
      expect(comCaso.casosDisponiveis, isTrue);
      expect(comCaso.lead.sucesso, isTrue);
      expect(comCaso.caso!.motivo, 'negociacao');
      expect(comCaso.caso!.comentario, isNull);

      final semCaso = LeadDetalhe.deJson({'id': 1, 'sucesso': null});
      expect(semCaso.casosDisponiveis, isTrue);
      expect(semCaso.caso, isNull);

      // Backend sem a spec: a marcação fica escondida.
      expect(LeadDetalhe.deJson({'id': 1}).casosDisponiveis, isFalse);
    });

    test('item da tela e filtros na URL', () {
      final item = _item(disponivelAte: '2027-03-10');
      expect(item.clienteNome, 'Ricardo Almeida');
      expect(item.vendedorNome, 'Rafael Lima');
      expect(item.notaAuditoria, 9.1);
      expect(formatarDiaCalendario(item.disponivelAte!), '10/03/2027');
      expect(_item().disponivelAte, isNull);

      const f = FiltrosCasos(vendedorId: 2, motivo: 'venda');
      expect(f.paraRota(), '/casos-sucesso?vendedor_id=2&motivo=venda');
      expect(FiltrosCasos.daUrl(f.paraQuery()), f);
      expect(FiltrosCasos.daUrl({'motivo': 'bonito'}).motivo, '');
    });

    test('o marcador entra na linha do tempo no ponto em que foi marcado', () {
      Mensagem msg(int id, DateTime em) => Mensagem(
        id: id,
        autor: 'lead',
        tipo: 'texto',
        conteudo: 'oi',
        transcricao: false,
        enviadaEm: em,
      );
      final mensagens = [
        msg(1, DateTime(2026, 12, 10, 14)),
        msg(2, DateTime(2026, 12, 10, 16)),
      ];
      final caso = CasoSucesso(
        id: 1,
        leadId: 1,
        motivo: 'venda',
        marcadoEm: DateTime(2026, 12, 10, 15),
      );
      final linha = linhaDoTempo(
        mensagens,
        const [],
        completa: true,
        caso: caso,
      );
      expect(linha.map((e) => e.mensagem?.id ?? 'caso'), [1, 'caso', 2]);

      // Marcado antes do trecho carregado: aparece ao rolar para cima.
      final antigo = CasoSucesso(
        id: 1,
        leadId: 1,
        motivo: 'venda',
        marcadoEm: DateTime(2026, 12, 1),
      );
      expect(
        linhaDoTempo(mensagens, const [], completa: false, caso: antigo),
        hasLength(2),
      );
    });
  });

  group('casos de sucesso: telas (spec 36)', () {
    testWidgets('folha: motivo obrigatório, comentário opcional', (
      tester,
    ) async {
      final repo = _RepoCasos();
      CasoSucesso? salvo;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [leadsRepoProvider.overrideWithValue(repo)],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async =>
                      salvo = await abrirFolhaCaso(context, leadId: 7),
                  child: const Text('abrir'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();

      final salvar = find.widgetWithText(FilledButton, 'Salvar');
      expect(tester.widget<FilledButton>(salvar).onPressed, isNull);

      await tester.tap(find.text('Ótima negociação'));
      await tester.enterText(find.byType(TextField), 'Contornou o preço.');
      await tester.pump();
      await tester.tap(salvar);
      await tester.pumpAndSettle();
      expect(repo.marcados, [(7, 'negociacao', 'Contornou o preço.')]);
      expect(salvo?.motivo, 'negociacao');
    });

    testWidgets('marcador mostra quem marcou e o comentário no toque', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MarcadorCaso(
              CasoSucesso(
                id: 1,
                leadId: 1,
                motivo: 'venda',
                comentario: 'Simulou o financiamento.',
                marcadoPorNome: 'Marcos Ferreira',
                marcadoEm: DateTime.utc(2026, 12, 12, 17, 32),
              ),
            ),
          ),
        ),
      );
      expect(
        find.text('Marcos marcou como caso de sucesso: Venda fechada · 14:32'),
        findsOneWidget,
      );
      await tester.tap(find.byType(MarcadorCaso));
      await tester.pumpAndSettle();
      expect(find.textContaining('Simulou o financiamento.'), findsOneWidget);
    });

    testWidgets('tela: cartão, filtros na URL e abrir a conversa', (
      tester,
    ) async {
      final repo = await _abrirCasos(
        tester,
        itens: [
          _item(disponivelAte: '2099-01-01', comentario: 'Simulou tudo.'),
        ],
      );
      expect(find.text('Venda fechada'), findsWidgets);
      expect(
        find.text('Ricardo Almeida · vendedor Rafael Lima'),
        findsOneWidget,
      );
      expect(find.text('“Simulou tudo.” — Marcos'), findsOneWidget);
      expect(find.text('nota da auditoria 9,1'), findsOneWidget);
      expect(find.text('Conversa disponível até 01/01/2099'), findsOneWidget);

      // O filtro vai para a URL e refaz a consulta.
      final chip = find.widgetWithText(ChoiceChip, 'Ótimo atendimento');
      await tester.ensureVisible(chip);
      await tester.pumpAndSettle();
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(repo.consultas.last, const FiltrosCasos(motivo: 'atendimento'));

      await tester.tap(find.text('Abrir conversa'));
      await tester.pumpAndSettle();
      expect(find.text('Conversa 7'), findsOneWidget);
    });

    testWidgets('perto do fim da retenção, o aviso fica em alerta', (
      tester,
    ) async {
      final perto = dataIso(hojeNaLoja().add(const Duration(days: 10)));
      await _abrirCasos(tester, itens: [_item(disponivelAte: perto)]);
      final texto = tester.widget<Text>(
        find.textContaining('Conversa disponível até'),
      );
      expect(texto.style?.color, corAlerta);
    });

    testWidgets('vazio e backend sem a spec', (tester) async {
      await _abrirCasos(tester);
      expect(
        find.textContaining('Nenhum caso de sucesso ainda.'),
        findsOneWidget,
      );

      await _abrirCasos(
        tester,
        erro: const ApiException(codigo: 'ROTA_NAO_ENCONTRADA', status: 404),
      );
      expect(
        find.text(
          'Os casos de sucesso ainda não estão disponíveis neste servidor.',
        ),
        findsOneWidget,
      );
    });
  });

  group('compartilhar sem dados do cliente (spec 36, etapa 3)', () {
    test('nome do arquivo sem acentos nem espaços', () {
      expect(
        nomeArquivoCaso('Rafael Lima', DateTime.utc(2026, 12, 12, 13)),
        'caso-rafael-lima-2026-12-12.txt',
      );
      expect(
        nomeArquivoCaso('João  Conceição', DateTime.utc(2026, 12, 12, 13)),
        'caso-joao-conceicao-2026-12-12.txt',
      );
      expect(
        nomeArquivoCaso('', DateTime.utc(2026, 1, 2, 13)),
        'caso-vendedor-2026-01-02.txt',
      );
    });

    testWidgets('avisa para conferir e só compartilha depois de confirmar', (
      tester,
    ) async {
      final enviados = <(String, String)>[];
      Future<void> falso({
        required String nome,
        required String conteudo,
        required String tipo,
        String? assunto,
      }) async => enviados.add((nome, conteudo));

      await tester.pumpWidget(
        ProviderScope(
          overrides: [leadsRepoProvider.overrideWithValue(_RepoCasos())],
          child: MaterialApp(
            home: Scaffold(
              body: Consumer(
                builder: (context, ref, _) => TextButton(
                  onPressed: () => compartilharCaso(
                    context,
                    ref,
                    leadId: 7,
                    vendedorNome: 'Rafael Lima',
                    marcadoEm: DateTime.utc(2026, 12, 12, 13),
                    compartilhar: falso,
                  ),
                  child: const Text('compartilhar'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('compartilhar'));
      await tester.pumpAndSettle();
      expect(find.text(avisoConferirCaso), findsOneWidget);
      expect(find.textContaining('Cliente: Oi'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(enviados, isEmpty);

      await tester.tap(find.text('compartilhar'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Compartilhar'));
      await tester.pumpAndSettle();
      expect(enviados, hasLength(1));
      expect(enviados.single.$1, 'caso-rafael-lima-2026-12-12.txt');
      expect(enviados.single.$2, startsWith('Caso de sucesso — Venda fechada'));
    });
  });
}
