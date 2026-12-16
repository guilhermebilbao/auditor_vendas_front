// Telas de leads (F03): lista com filtros e detalhe do lead, com o app inteiro
// rodando contra um backend falso.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:auditor_vendas_front/widgets/navegacao.dart';

import '../apoio.dart';

String _ha(Duration d) => DateTime.now().subtract(d).toUtc().toIso8601String();

Map<String, dynamic> _lead(
  int id,
  String nome, {
  bool aguardando = false,
  int? prob,
  String temperatura = '',
  bool pessoal = false,
  String? origem,
  bool sucesso = false,
}) => {
  'id': id,
  'vendedor_id': 1,
  'vendedor_nome': 'Bruno Alves',
  'telefone': '554899990000$id',
  'push_name': nome,
  'temperatura': temperatura,
  'ultima_mensagem_em': _ha(const Duration(minutes: 12)),
  'ultima_mensagem': 'Mensagem de $nome',
  'aguardando_resposta': aguardando,
  'total_mensagens': 5,
  'probabilidade_conversao': prob,
  'pessoal': pessoal,
  'pessoal_origem': origem,
  'sucesso': sucesso,
};

Map<String, dynamic> _pagina(List<Map<String, dynamic>> itens) => {
  'itens': itens,
  'proximo_cursor': null,
};

/// Servidor com dois leads na lista e o detalhe do lead 1.
ServidorFalso _servidor({Map<String, dynamic>? detalhe}) {
  final s = ServidorFalso()
    ..quando(
      'GET /leads',
      _pagina([
        _lead(1, 'Ricardo Almeida', aguardando: true, prob: 78),
        _lead(2, 'Fernanda Costa', temperatura: 'Quente'),
      ]),
    )
    ..quando(
      'GET /leads/1',
      detalhe ??
          {
            ..._lead(1, 'Ricardo Almeida', aguardando: true, prob: 78),
            'telefone': '5548999990001',
            'ultima_auditoria': {'id': 9, 'nota_geral': 7.5},
            'outros_leads_mesmo_contato': [
              {'id': 5, 'vendedor_id': 2, 'vendedor_nome': 'Camila Rocha'},
            ],
          },
    )
    ..quando('GET /leads/1/mensagens', {
      'itens': [],
      'proximo_cursor': null,
      'ultimo_cursor': null,
    })
    ..quando('GET /leads/1/metricas', {
      'tempo_primeira_resposta_seg': 240,
      'tempo_medio_resposta_seg': 1800,
      'tempo_max_resposta_seg': 3600,
      'respostas': 3,
      'respostas_fora_sla': 1,
      'aguardando_resposta': true,
      'tempo_sem_resposta_seg': 720,
      'total_mensagens_lead': 4,
      'total_mensagens_vendedor': 3,
      'vendedor_fez_followup': false,
      'sla_resposta_seg': 900,
    });
  return s;
}

/// Query da última chamada a `GET /leads`.
Map<String, String> _ultimaBusca(ServidorFalso s) =>
    s.chamadas('GET /leads').last.uri.queryParameters;

Map<String, dynamic> _corpo(ServidorFalso s, String rota) {
  final dados = s.chamadas(rota).single.data;
  return dados is String ? jsonDecode(dados) : dados as Map<String, dynamic>;
}

Future<void> _tocarNoMenu(WidgetTester tester, String item) async {
  await tester.tap(find.byTooltip('Mais opções'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item));
  await tester.pumpAndSettle();
}

void main() {
  group('lista de leads', () {
    testWidgets('mostra nome, vendedor, última mensagem e selos', (
      tester,
    ) async {
      await abrirAppEm(tester, _servidor(), '/leads');

      expect(find.text('Ricardo Almeida'), findsOneWidget);
      expect(find.text('Mensagem de Ricardo Almeida'), findsOneWidget);
      expect(find.text('Vendedor: Bruno Alves'), findsNWidgets(2));
      expect(find.text('Sem resposta'), findsWidgets);
      expect(find.text('78% de conversão'), findsOneWidget);
      expect(find.text('Fernanda Costa'), findsOneWidget);
    });

    testWidgets('atalho "Sem resposta" vai para a URL e para a consulta', (
      tester,
    ) async {
      final s = _servidor();
      final roteador = await abrirAppEm(tester, s, '/leads');

      await tester.tap(find.widgetWithText(ChoiceChip, 'Sem resposta'));
      await tester.pumpAndSettle();

      expect(roteador.state.uri.queryParameters['aguardando_resposta'], 'true');
      expect(_ultimaBusca(s)['aguardando_resposta'], 'true');
    });

    testWidgets('a busca espera o usuário parar de digitar', (tester) async {
      final s = _servidor();
      await abrirAppEm(tester, s, '/leads');
      final antes = s.chamadas('GET /leads').length;

      await tester.enterText(find.byType(TextField), 'Ric');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.enterText(find.byType(TextField), 'Ricardo');
      await tester.pump(const Duration(milliseconds: 300));
      expect(s.chamadas('GET /leads').length, antes);

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(s.chamadas('GET /leads').length, antes + 1);
      expect(_ultimaBusca(s)['q'], 'Ricardo');
    });

    testWidgets('filtro de temperatura pela folha de filtros', (tester) async {
      final s = _servidor();
      final roteador = await abrirAppEm(tester, s, '/leads');

      await tester.tap(find.byTooltip('Filtros'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Quente'));
      await tester.pump();
      await tester.tap(find.text('Aplicar'));
      await tester.pumpAndSettle();

      expect(roteador.state.uri.queryParameters['temperatura'], 'Quente');
      expect(_ultimaBusca(s)['temperatura'], 'Quente');
      // Selo com a quantidade de filtros avançados ligados.
      expect(
        find.descendant(of: find.byType(Badge), matching: find.text('1')),
        findsOneWidget,
      );
    });

    testWidgets('nada encontrado com filtro oferece limpar', (tester) async {
      final s = _servidor()..quando('GET /leads', _pagina([]));
      final roteador = await abrirAppEm(tester, s, '/leads?q=ninguem');

      expect(
        find.text('Nenhum lead encontrado com esses filtros'),
        findsOneWidget,
      );
      await tester.tap(find.text('Limpar filtros'));
      await tester.pumpAndSettle();

      expect(roteador.state.uri.toString(), '/leads');
      expect(_ultimaBusca(s).containsKey('q'), isFalse);
    });

    testWidgets('atalho Casos de sucesso (spec 37)', (tester) async {
      final s = _servidor();
      final roteador = await abrirAppEm(tester, s, '/leads?q=Ri');

      final atalho = find.widgetWithText(ChoiceChip, 'Casos de sucesso');
      await tester.ensureVisible(atalho);
      await tester.tap(atalho);
      await tester.pumpAndSettle();
      expect(roteador.state.uri.queryParameters, {
        'q': 'Ri',
        'sucesso': 'true',
      });
      expect(_ultimaBusca(s)['sucesso'], 'true');
      // Backend sem a spec 37 devolve os dois leads: só o caso aparece.
      expect(find.text('Fernanda Costa'), findsNothing);
      expect(find.text('Ricardo Almeida'), findsNothing);
      final ligado = tester.widget<ChoiceChip>(atalho);
      expect(ligado.selected, isTrue);

      final todos = find.widgetWithText(ChoiceChip, 'Todos');
      await tester.ensureVisible(todos);
      await tester.tap(todos);
      await tester.pumpAndSettle();
      expect(roteador.state.uri.queryParameters, {'q': 'Ri'});
    });

    testWidgets('casos de sucesso: vazio e caso desmarcado na conversa', (
      tester,
    ) async {
      final s = _servidor()
        ..quando(
          'GET /leads',
          _pagina([
            _lead(1, 'Ricardo Almeida', sucesso: true),
            _lead(2, 'Fernanda Costa'),
          ]),
        );
      await abrirAppEm(tester, s, '/leads?sucesso=true');
      expect(find.text('Ricardo Almeida'), findsOneWidget);
      expect(find.text('Fernanda Costa'), findsNothing);

      await tester.tap(find.text('Ricardo Almeida'));
      await tester.pumpAndSettle();
      // Desmarcado na conversa: ao voltar, a lista é recarregada.
      s.quando('GET /leads', _pagina([]));
      await tester.tap(find.byType(BotaoVoltar));
      await tester.pumpAndSettle();

      expect(find.text('Ricardo Almeida'), findsNothing);
      expect(
        find.text('Nenhum caso de sucesso com esses filtros.'),
        findsOneWidget,
      );
      expect(find.text('Limpar filtros'), findsOneWidget);
    });

    testWidgets('erro na consulta oferece tentar de novo', (tester) async {
      final s = _servidor()..quandoErro('GET /leads', 500, 'ERRO_INTERNO');
      await abrirAppEm(tester, s, '/leads');
      expect(find.text('Tentar de novo'), findsOneWidget);

      s.quando('GET /leads', _pagina([_lead(1, 'Ricardo Almeida')]));
      await tester.tap(find.text('Tentar de novo'));
      await tester.pumpAndSettle();
      expect(find.text('Ricardo Almeida'), findsOneWidget);
    });
  });

  group('detalhe do lead', () {
    testWidgets('cabeçalho, abas e métricas', (tester) async {
      await abrirAppEm(tester, _servidor(), '/leads/1');

      expect(find.text('Ricardo Almeida'), findsOneWidget);
      expect(find.text('Vendedor: Bruno Alves'), findsOneWidget);
      expect(find.text('+55 (48) 99999-0001'), findsOneWidget);
      expect(find.text('nota 7,5'), findsOneWidget);
      expect(find.text('78% de conversão'), findsOneWidget);
      expect(find.text('Camila Rocha (ver)'), findsOneWidget);

      await tester.tap(find.widgetWithText(Tab, 'Métricas'));
      await tester.pumpAndSettle();
      expect(find.text('SLA de resposta: 15min'), findsOneWidget);
      expect(find.text('Sem resposta há 12min'), findsOneWidget);
      expect(find.text('4min'), findsOneWidget);
      expect(find.text('dentro do SLA'), findsOneWidget);
      expect(find.text('fora do SLA'), findsNWidgets(2));
      expect(find.text('1 de 3'), findsOneWidget);
      expect(find.text('4 do cliente · 3 do vendedor'), findsOneWidget);
    });

    testWidgets('admin pode exportar e excluir; gerente não', (tester) async {
      await abrirAppEm(tester, _servidor(), '/leads/1');
      await tester.tap(find.byTooltip('Mais opções'));
      await tester.pumpAndSettle();
      expect(find.text('Exportar dados do cliente'), findsOneWidget);
      expect(find.text('Excluir dados do cliente'), findsOneWidget);
      expect(find.text('Marcar como contato pessoal'), findsOneWidget);
    });

    testWidgets('gerente não vê exportar nem excluir', (tester) async {
      final s = _servidor();
      s.sessao['usuario'] = {
        ...s.sessao['usuario'] as Map<String, dynamic>,
        'papel': 'gerente',
      };
      await abrirAppEm(tester, s, '/leads/1');
      await tester.tap(find.byTooltip('Mais opções'));
      await tester.pumpAndSettle();
      expect(find.text('Exportar dados do cliente'), findsNothing);
      expect(find.text('Excluir dados do cliente'), findsNothing);
      expect(find.text('Marcar como contato pessoal'), findsOneWidget);
    });

    testWidgets('excluir exige digitar EXCLUIR e tira o lead da lista', (
      tester,
    ) async {
      final s = _servidor()..quando('DELETE /leads/1', null, status: 204);
      await abrirAppEm(tester, s, '/leads');
      await tester.tap(find.text('Ricardo Almeida'));
      await tester.pumpAndSettle();

      await _tocarNoMenu(tester, 'Excluir dados do cliente');
      // Avisa que o outro lead do mesmo cliente não é apagado.
      expect(find.textContaining('também negocia com Camila Rocha'), findsOne);
      final botao = find.widgetWithText(
        FilledButton,
        'Excluir definitivamente',
      );
      expect(tester.widget<FilledButton>(botao).onPressed, isNull);

      await tester.enterText(find.byType(TextField).last, 'excluir');
      await tester.pump();
      expect(tester.widget<FilledButton>(botao).onPressed, isNull);
      await tester.enterText(find.byType(TextField).last, 'EXCLUIR');
      await tester.pump();
      await tester.tap(botao);
      await tester.pumpAndSettle();

      expect(s.chamadas('DELETE /leads/1'), hasLength(1));
      expect(find.text('Dados do cliente excluídos.'), findsOneWidget);
      expect(find.text('Ricardo Almeida'), findsNothing);
      expect(find.text('Fernanda Costa'), findsOneWidget);
    });

    testWidgets('marcar como pessoal confirma e tira o lead da lista', (
      tester,
    ) async {
      final s = _servidor()
        ..quando('PATCH /leads/1', _lead(1, 'Ricardo Almeida', pessoal: true));
      await abrirAppEm(tester, s, '/leads');
      await tester.tap(find.text('Ricardo Almeida'));
      await tester.pumpAndSettle();

      await _tocarNoMenu(tester, 'Marcar como contato pessoal');
      expect(find.text('Marcar como contato pessoal?'), findsOneWidget);
      await tester.tap(find.text('Marcar como pessoal'));
      await tester.pumpAndSettle();

      expect(_corpo(s, 'PATCH /leads/1'), {'pessoal': true});
      expect(find.text('Marcado como contato pessoal.'), findsOneWidget);
      expect(find.text('Ricardo Almeida'), findsNothing);
    });

    testWidgets('contato pessoal não abre a conversa e pode ser desmarcado', (
      tester,
    ) async {
      final s = _servidor(
        detalhe: _lead(1, 'Ricardo Almeida', pessoal: true, origem: 'manual'),
      )..quando('PATCH /leads/1', _lead(1, 'Ricardo Almeida'));
      await abrirAppEm(tester, s, '/leads/1');

      expect(find.text('Contato pessoal do vendedor'), findsOneWidget);
      expect(find.widgetWithText(Tab, 'Conversa'), findsNothing);
      // A leitura da conversa é registrada (LGPD): não pode acontecer aqui.
      expect(s.chamadas('GET /leads/1/mensagens'), isEmpty);

      await tester.tap(find.text('Desmarcar contato pessoal'));
      await tester.pumpAndSettle();
      expect(_corpo(s, 'PATCH /leads/1'), {'pessoal': false});
      expect(find.text('Contato de volta à lista de leads.'), findsOneWidget);
    });

    testWidgets('pessoal pela etiqueta: só o vendedor desmarca', (
      tester,
    ) async {
      final s = _servidor(
        detalhe: _lead(1, 'Ricardo Almeida', pessoal: true, origem: 'etiqueta'),
      );
      await abrirAppEm(tester, s, '/leads/1');

      expect(find.textContaining('pela etiqueta no WhatsApp'), findsOneWidget);
      expect(find.text('Desmarcar contato pessoal'), findsNothing);
      await tester.tap(find.byTooltip('Mais opções'));
      await tester.pumpAndSettle();
      expect(find.text('Desmarcar contato pessoal'), findsNothing);
    });

    testWidgets('lead que não existe avisa, sem oferecer tentar de novo', (
      tester,
    ) async {
      final s = _servidor()
        ..quandoErro('GET /leads/1', 404, 'LEAD_NAO_ENCONTRADO');
      await abrirAppEm(tester, s, '/leads/1');
      expect(
        find.text('Este lead não existe mais (pode ter sido excluído).'),
        findsOneWidget,
      );
      expect(find.text('Tentar de novo'), findsNothing);
      expect(s.chamadas('GET /leads/1/mensagens'), isEmpty);
    });
  });
}
