import 'package:auditor_vendas_front/core/api/cliente_api.dart';
import 'package:auditor_vendas_front/core/sessao/armazenamento_token.dart';
import 'package:auditor_vendas_front/core/sessao/sessao.dart';
import 'package:auditor_vendas_front/features/leads/modelos.dart';
import 'package:auditor_vendas_front/features/leads/recado.dart';
import 'package:auditor_vendas_front/widgets/abrir_link.dart';
import 'package:auditor_vendas_front/features/conversa/conversa_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../apoio.dart';

LeadDetalhe _detalhe({int? espera, String whatsapp = '5548999990000'}) =>
    LeadDetalhe.deJson({
      'id': 7,
      'vendedor_id': 2,
      'vendedor_nome': 'Rafael Lima',
      'telefone': '5548999991234',
      'push_name': 'Ricardo Almeida',
      'aguardando_resposta': espera != null,
      'outros_leads_mesmo_contato': [],
      'vendedor_whatsapp': whatsapp,
      'espera_util_min': espera,
      'sla_resposta_min': 15,
    });

void main() {
  group('mensagem do recado (spec 31)', () {
    test('cliente esperando, com recado e assinatura', () {
      expect(
        montarRecado(
          vendedor: 'Rafael Lima',
          cliente: 'Ricardo Almeida',
          telefoneCliente: '5548999991234',
          esperaMin: 42,
          recado: '  Ele quer financiar metade.  ',
          assinatura: 'Marcos Ferreira',
        ),
        'Oi, Rafael! O cliente Ricardo Almeida está esperando sua resposta há '
        '42 min (horário comercial).\n'
        'Contato: +55 (48) 99999-1234 — wa.me/5548999991234\n'
        '\n'
        'Recado: Ele quer financiar metade.\n'
        '\n'
        '— Marcos, pelo EmplaKey',
      );
    });

    test('sem espera, sem recado, sem telefone e sem assinatura', () {
      expect(
        montarRecado(
          vendedor: 'Rafael Lima',
          cliente: 'Ricardo',
          telefoneCliente: '',
        ),
        'Oi, Rafael! Sobre o cliente Ricardo:',
      );
    });

    test('espera longa no formato curto', () {
      expect(
        montarRecado(
          vendedor: 'Ana',
          cliente: 'Ricardo',
          telefoneCliente: '',
          esperaMin: 84,
        ),
        contains('há 1h24 (horário comercial)'),
      );
    });

    test('link do WhatsApp com o texto codificado', () {
      final uri = linkWhatsApp('+55 48 99999-0000', 'Oi, Rafael!\nRecado: já');
      expect(uri.host, 'wa.me');
      expect(uri.path, '/5548999990000');
      expect(uri.queryParameters['text'], 'Oi, Rafael!\nRecado: já');
    });

    test('destaque só a partir do SLA', () {
      expect(_detalhe(espera: 14).esperaAlemDoSla, isFalse);
      expect(_detalhe(espera: 15).esperaAlemDoSla, isTrue);
      expect(_detalhe().esperaAlemDoSla, isFalse);
    });

    test('detalhe de backend sem a spec 31', () {
      final d = LeadDetalhe.deJson({'id': 1});
      expect(d.vendedorWhatsapp, '');
      expect(d.esperaUtilMin, isNull);
      expect(d.esperaAlemDoSla, isFalse);
    });
  });

  group('folha do recado', () {
    late AdaptadorFalso adaptador;
    Map<String, dynamic>? corpoPatch;
    Map<String, dynamic>? corpoRecado;

    Future<void> abrir(
      WidgetTester tester,
      LeadDetalhe detalhe, {
      String telefone = '',
      bool assinatura = true,
    }) async {
      final sessao = sessaoJson(
        '1',
        DateTime.now().add(const Duration(hours: 1)),
      );
      sessao['usuario'] = {
        ...sessao['usuario'] as Map<String, dynamic>,
        'nome': 'Marcos Ferreira',
        'telefone': telefone,
      };
      sessao['loja'] = {
        ...sessao['loja'] as Map<String, dynamic>,
        'recado_assinatura': assinatura,
      };
      adaptador = AdaptadorFalso((req) {
        if (req.method == 'POST' && req.uri.path.endsWith('/recados')) {
          corpoRecado = req.data as Map<String, dynamic>;
          return respostaJson(201, {
            'id': 1,
            'usuario_nome': 'Marcos Ferreira',
            'vendedor_nome': 'Rafael Lima',
            'criado_em': '2026-12-09T14:32:00-03:00',
          });
        }
        if (req.method == 'PATCH' && req.uri.path.endsWith('/me')) {
          corpoPatch = req.data as Map<String, dynamic>;
          return respostaJson(200, {
            ...sessao['usuario'] as Map<String, dynamic>,
            'telefone': '5548988887777',
          });
        }
        return respostaJson(200, sessao);
      });
      final api = ClienteApi(
        armazenamento: ArmazenamentoMemoria('refresh-0'),
        urlBase: 'http://teste',
        adaptador: adaptador,
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [clienteApiProvider.overrideWithValue(api)],
          child: MaterialApp(
            locale: const Locale('pt', 'BR'),
            supportedLocales: const [Locale('pt', 'BR')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: Scaffold(appBar: AppBar(actions: [BotaoRecado(detalhe)])),
          ),
        ),
      );
      // A sessão se restaura pelo refresh token.
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    Future<void> tocarBotao(WidgetTester tester) async {
      await tester.tap(find.byType(BotaoRecado));
      await tester.pumpAndSettle();
    }

    String previa(WidgetTester tester) => tester
        .widget<SelectableText>(
          find.descendant(
            of: find.byKey(const Key('previa-recado')),
            matching: find.byType(SelectableText),
          ),
        )
        .data!;

    testWidgets('em destaque com o tempo quando passa do SLA', (tester) async {
      await abrir(tester, _detalhe(espera: 42));
      expect(find.text('42 min'), findsOneWidget);
    });

    testWidgets('sem destaque abaixo do SLA', (tester) async {
      await abrir(tester, _detalhe(espera: 5));
      expect(find.text('5 min'), findsNothing);
      expect(find.byTooltip('Avisar o vendedor'), findsOneWidget);
    });

    testWidgets('recado pronto entra na prévia, com a assinatura', (
      tester,
    ) async {
      await abrir(tester, _detalhe(espera: 42), telefone: '5548988887777');
      await tocarBotao(tester);
      expect(find.text('Avisar Rafael'), findsOneWidget);
      expect(find.text('Seu WhatsApp'), findsNothing);
      expect(previa(tester), contains('há 42 min'));
      expect(previa(tester), endsWith('— Marcos, pelo EmplaKey'));

      await tester.tap(find.text('Ofereça um test drive.'));
      await tester.pump();
      expect(previa(tester), contains('Recado: Ofereça um test drive.'));
    });

    testWidgets('loja sem assinatura', (tester) async {
      await abrir(
        tester,
        _detalhe(),
        telefone: '5548988887777',
        assinatura: false,
      );
      await tocarBotao(tester);
      expect(previa(tester), isNot(contains('EmplaKey')));
      expect(previa(tester), startsWith('Oi, Rafael! Sobre o cliente'));
    });

    testWidgets('primeiro uso pede o WhatsApp do gerente', (tester) async {
      await abrir(tester, _detalhe());
      await tocarBotao(tester);
      expect(find.text('Seu WhatsApp'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'DDD e número'),
        '(48) 98888-7777',
      );
      await tester.tap(find.text('Salvar'));
      await tester.pumpAndSettle();
      expect(corpoPatch, {'telefone': '(48) 98888-7777'});
      expect(find.text('Seu WhatsApp'), findsNothing);
    });

    testWidgets('sem WhatsApp do vendedor, explica onde conectar', (
      tester,
    ) async {
      await abrir(tester, _detalhe(whatsapp: ''));
      await tocarBotao(tester);
      expect(find.textContaining('tela Vendedores'), findsOneWidget);
      expect(find.text('Abrir no WhatsApp'), findsNothing);
    });

    testWidgets('abrir o WhatsApp registra o recado (etapa 3)', (tester) async {
      final abertos = <String>[];
      final original = abridorDeLinks;
      abridorDeLinks = (uri) async {
        abertos.add(uri.toString());
        return true;
      };
      addTearDown(() => abridorDeLinks = original);
      corpoRecado = null;
      await abrir(tester, _detalhe(espera: 42), telefone: '5548988887777');
      await tocarBotao(tester);
      await tester.tap(find.text('Ligue para ele.'));
      await tester.pump();
      await tester.ensureVisible(find.text('Abrir no WhatsApp'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abrir no WhatsApp'));
      await tester.pumpAndSettle();

      expect(abertos, hasLength(1));
      expect(Uri.parse(abertos.single).path, '/5548999990000');
      expect(corpoRecado, {'texto': 'Ligue para ele.', 'espera_min': 42});
      expect(find.text('Avisar Rafael'), findsNothing); // a folha fechou
    });
  });

  group('recados na conversa (etapa 3)', () {
    Mensagem msg(int id, String em) => Mensagem.deJson({
      'id': id,
      'autor': 'lead',
      'tipo': 'texto',
      'conteudo': 'm$id',
      'enviada_em': em,
    });
    Recado recado(int id, String em, {String? texto}) => Recado.deJson({
      'id': id,
      'usuario_nome': 'Marcos Ferreira',
      'vendedor_nome': 'Rafael Lima',
      'texto': texto,
      'criado_em': em,
    });

    test('recado entra na ordem do horário', () {
      final linha = linhaDoTempo(
        [
          msg(1, '2026-12-09T10:00:00-03:00'),
          msg(2, '2026-12-09T11:00:00-03:00'),
        ],
        [recado(9, '2026-12-09T10:30:00-03:00')],
        completa: true,
      );
      expect(
        [for (final e in linha) e.mensagem?.id ?? -e.recado!.id],
        [1, -9, 2],
      );
    });

    test('recado anterior ao histórico carregado espera a rolagem', () {
      final mensagens = [msg(5, '2026-12-09T10:00:00-03:00')];
      final antigos = [recado(9, '2026-12-08T09:00:00-03:00')];
      expect(linhaDoTempo(mensagens, antigos, completa: false), hasLength(1));
      expect(linhaDoTempo(mensagens, antigos, completa: true), hasLength(2));
    });

    test('recado sem texto e com texto em branco', () {
      expect(recado(1, '2026-12-09T10:00:00-03:00').textoDigitado, isNull);
      expect(
        recado(1, '2026-12-09T10:00:00-03:00', texto: '  ').textoDigitado,
        isNull,
      );
    });

    testWidgets('marcador mostra quem avisou, o horário e o recado', (
      tester,
    ) async {
      await tester.pumpWidget(
        app(
          MarcadorRecado(
            recado(
              1,
              '2026-12-09T14:32:00-03:00',
              texto: 'Ofereça um test drive.',
            ),
          ),
        ),
      );
      expect(find.text('Marcos avisou Rafael às 14:32'), findsOneWidget);
      expect(find.text('“Ofereça um test drive.”'), findsOneWidget);
    });
  });
}
