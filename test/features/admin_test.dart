// Telas do admin (F06): vendedores e WhatsApp, usuários do painel e
// configuração da loja, com o app inteiro rodando contra um backend falso.
import 'dart:convert';

import 'package:auditor_vendas_front/app/router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../apoio.dart';

Map<String, dynamic> _corpo(ServidorFalso s, String rota) {
  final dados = s.chamadas(rota).last.data;
  return dados is String ? jsonDecode(dados) : dados as Map<String, dynamic>;
}

/// Toca em "Ações" no cartão de [nome] e escolhe [item]. Fecha antes o aviso
/// da ação anterior, que pode estar por cima do botão.
Future<void> _acao(WidgetTester tester, String nome, String item) async {
  chaveMensagens.currentState?.removeCurrentSnackBar();
  await tester.pumpAndSettle();
  final cartao = find.ancestor(
    of: find.text(nome),
    matching: find.byType(Card),
  );
  final botao = find.descendant(of: cartao, matching: find.byTooltip('Ações'));
  await tester.ensureVisible(botao);
  await tester.pumpAndSettle();
  await tester.tap(botao);
  await tester.pumpAndSettle();
  await tester.tap(find.text(item).last);
  await tester.pumpAndSettle();
}

Future<void> _confirmar(WidgetTester tester, String acao) async {
  await tester.tap(find.widgetWithText(FilledButton, acao));
  await tester.pumpAndSettle();
}

// ---------- vendedores ----------

Map<String, dynamic> _vendedor(
  int id,
  String nome, {
  bool ativo = true,
  String? status,
  String telefone = '',
}) => {
  'id': id,
  'nome': nome,
  'telefone': telefone,
  'email': '',
  'ativo': ativo,
  'instancia': status == null
      ? null
      : {'id': 'inst-$id', 'status': status, 'telefone': '5548999990000'},
};

ServidorFalso _servidorVendedores({int emUso = 1, int max = 5}) {
  final s = ServidorFalso();
  s.sessao['loja'] = {
    ...s.sessao['loja'] as Map<String, dynamic>,
    'max_instancias': max,
    'instancias_em_uso': emUso,
  };
  s.quando('GET /vendedores', {
    'itens': [
      _vendedor(1, 'Rafael Lima', status: 'conectada'),
      _vendedor(2, 'Camila Rocha', telefone: '5548988887777'),
      _vendedor(3, 'Bruno Alves', status: 'desconectada'),
      _vendedor(4, 'Juliana Mendes', ativo: false),
    ],
    'proximo_cursor': null,
  });
  return s;
}

// ---------- usuários ----------

Map<String, dynamic> _usuario(
  int id,
  String nome, {
  String papel = 'gerente',
  bool ativo = true,
  bool senha = true,
  String? ultimoLogin = '2026-12-01T10:00:00-03:00',
}) => {
  'id': id,
  'nome': nome,
  'email': '${nome.split(' ').first.toLowerCase()}@loja.com',
  'papel': papel,
  'ativo': ativo,
  'senha_definida': senha,
  'ultimo_login_em': ultimoLogin,
};

ServidorFalso _servidorUsuarios() => ServidorFalso()
  ..quando('GET /usuarios', {
    'itens': [
      _usuario(1, 'Ana', papel: 'admin'),
      _usuario(2, 'Marcos Ferreira', senha: false, ultimoLogin: null),
      _usuario(3, 'Paula Dias', ativo: false),
    ],
    'proximo_cursor': null,
  });

void main() {
  group('vendedores e WhatsApp', () {
    testWidgets('cada vendedor mostra as ações do estado do WhatsApp', (
      tester,
    ) async {
      await abrirAppEm(tester, _servidorVendedores(), '/admin/vendedores');

      expect(find.text('1 de 5 WhatsApps conectados'), findsOneWidget);
      expect(find.text('Conectado: +55 (48) 99999-0000'), findsOneWidget);
      expect(find.text('WhatsApp não conectado'), findsNWidgets(2));
      expect(find.text('+55 (48) 98888-7777'), findsOneWidget);
      expect(find.text('Desconectado'), findsOneWidget);
      expect(find.text('inativo'), findsOneWidget);

      expect(find.text('Conectar WhatsApp'), findsOneWidget);
      expect(find.text('Verificar'), findsOneWidget);
      // Conectado e desconectado podem remover; o inativo não tem ações.
      expect(find.text('Remover WhatsApp'), findsNWidgets(2));
    });

    testWidgets('no limite do plano, conectar fica desabilitado', (
      tester,
    ) async {
      await abrirAppEm(
        tester,
        _servidorVendedores(emUso: 2, max: 2),
        '/admin/vendedores',
      );

      expect(
        find.text('2 de 2 WhatsApps conectados. Limite do plano atingido.'),
        findsOneWidget,
      );
      final conectar = find.widgetWithText(FilledButton, 'Conectar WhatsApp');
      expect(tester.widget<FilledButton>(conectar).onPressed, isNull);
      expect(find.text('Limite do plano atingido'), findsOneWidget);
    });

    testWidgets('novo vendedor exige o nome e envia só o preenchido', (
      tester,
    ) async {
      final s = _servidorVendedores()
        ..quando('POST /vendedores', _vendedor(9, 'Lucas Prado'), status: 201);
      await abrirAppEm(tester, s, '/admin/vendedores');

      await tester.tap(find.text('Novo vendedor'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
      await tester.pump();
      expect(find.text('Informe o nome'), findsOneWidget);
      expect(s.chamadas('POST /vendedores'), isEmpty);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome'),
        '  Lucas Prado ',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
      await tester.pumpAndSettle();

      expect(_corpo(s, 'POST /vendedores'), {'nome': 'Lucas Prado'});
      expect(find.text('Novo vendedor'), findsOneWidget); // diálogo fechou
      expect(find.text('Salvar'), findsNothing);
    });

    testWidgets('conectar com limite de tentativas avisa o motivo', (
      tester,
    ) async {
      final s = _servidorVendedores()
        ..quandoErro('POST /instancias', 429, 'LIMITE_EXCEDIDO');
      await abrirAppEm(tester, s, '/admin/vendedores');

      await tester.tap(find.text('Conectar WhatsApp'));
      await tester.pumpAndSettle();

      expect(_corpo(s, 'POST /instancias'), {'vendedor_id': 2});
      expect(
        find.text('Muitas tentativas em pouco tempo. Aguarde um minuto.'),
        findsOneWidget,
      );
    });

    testWidgets('remover o WhatsApp pede confirmação', (tester) async {
      final s = _servidorVendedores()
        ..quando('DELETE /instancias/inst-1', null, status: 204);
      await abrirAppEm(tester, s, '/admin/vendedores');

      await _acao(tester, 'Rafael Lima', 'Remover WhatsApp');
      expect(find.textContaining('desvinculado de Rafael Lima'), findsOne);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(s.chamadas('DELETE /instancias/inst-1'), isEmpty);

      await _acao(tester, 'Rafael Lima', 'Remover WhatsApp');
      await _confirmar(tester, 'Remover');
      expect(s.chamadas('DELETE /instancias/inst-1'), hasLength(1));
      expect(find.text('WhatsApp removido.'), findsOneWidget);
    });

    testWidgets('excluir vendedor com histórico avisa que só desativou', (
      tester,
    ) async {
      final s = _servidorVendedores()
        ..quando('DELETE /vendedores/1', _vendedor(1, 'Rafael Lima'));
      await abrirAppEm(tester, s, '/admin/vendedores');

      await _acao(tester, 'Rafael Lima', 'Excluir');
      await _confirmar(tester, 'Excluir');

      expect(s.chamadas('DELETE /vendedores/1'), hasLength(1));
      expect(
        find.textContaining('foi desativado em vez de excluído'),
        findsOneWidget,
      );
    });

    testWidgets('excluir vendedor sem histórico', (tester) async {
      final s = _servidorVendedores()
        ..quando('DELETE /vendedores/2', null, status: 204);
      await abrirAppEm(tester, s, '/admin/vendedores');

      await _acao(tester, 'Camila Rocha', 'Excluir');
      await _confirmar(tester, 'Excluir');
      expect(find.text('Vendedor excluído.'), findsOneWidget);
    });

    testWidgets('desativar confirma; reativar não', (tester) async {
      final s = _servidorVendedores()
        ..quando('PATCH /vendedores/1', _vendedor(1, 'Rafael Lima'))
        ..quando('PATCH /vendedores/4', _vendedor(4, 'Juliana Mendes'));
      await abrirAppEm(tester, s, '/admin/vendedores');

      await _acao(tester, 'Rafael Lima', 'Desativar');
      await _confirmar(tester, 'Desativar');
      expect(_corpo(s, 'PATCH /vendedores/1'), {'ativo': false});
      expect(find.text('Vendedor desativado.'), findsOneWidget);

      await _acao(tester, 'Juliana Mendes', 'Reativar');
      expect(_corpo(s, 'PATCH /vendedores/4'), {'ativo': true});
      expect(
        find.text('Vendedor reativado. Conecte o WhatsApp de novo.'),
        findsOneWidget,
      );
    });
  });

  group('usuários do painel', () {
    testWidgets('lista com papel, convite pendente e inativo', (tester) async {
      await abrirAppEm(tester, _servidorUsuarios(), '/admin/usuarios');

      expect(find.text('Ana (você)'), findsOneWidget);
      expect(find.text('Administrador'), findsOneWidget);
      expect(find.text('Gerente'), findsNWidgets(2));
      expect(find.text('Convite pendente'), findsOneWidget);
      expect(find.text('Nunca entrou'), findsOneWidget);
      expect(find.text('inativo'), findsOneWidget);
    });

    testWidgets('o admin não desativa a si mesmo', (tester) async {
      await abrirAppEm(tester, _servidorUsuarios(), '/admin/usuarios');

      final cartao = find.ancestor(
        of: find.text('Ana (você)'),
        matching: find.byType(Card),
      );
      await tester.tap(
        find.descendant(of: cartao, matching: find.byTooltip('Ações')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Editar'), findsOneWidget);
      expect(find.text('Desativar'), findsNothing);
      expect(find.text('Reenviar convite'), findsNothing);

      // E na edição do próprio usuário não aparece o papel.
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      expect(find.text('Papel'), findsNothing);
    });

    testWidgets('convite com e-mail repetido marca o campo', (tester) async {
      final s = _servidorUsuarios()
        ..quandoErro('POST /usuarios', 409, 'JA_EXISTE');
      await abrirAppEm(tester, s, '/admin/usuarios');

      await tester.tap(find.text('Convidar'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Convidar'));
      await tester.pump();
      expect(find.text('Informe o nome'), findsOneWidget);
      expect(find.text('Informe o e-mail'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome'),
        'Carla Nunes',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'E-mail'),
        'carla@loja.com',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Convidar'));
      await tester.pumpAndSettle();

      expect(_corpo(s, 'POST /usuarios'), {
        'nome': 'Carla Nunes',
        'email': 'carla@loja.com',
        'papel': 'gerente',
      });
      expect(find.text('Já existe um usuário com esse e-mail.'), findsOne);
    });

    testWidgets('convite enviado fecha o diálogo e recarrega', (tester) async {
      final s = _servidorUsuarios()..quando('POST /usuarios', {}, status: 201);
      await abrirAppEm(tester, s, '/admin/usuarios');
      final antes = s.chamadas('GET /usuarios').length;

      await tester.tap(find.text('Convidar'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nome'),
        'Carla Nunes',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'E-mail'),
        'carla@loja.com',
      );
      await tester.tap(find.text('Gerente').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Administrador').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Convidar'));
      await tester.pumpAndSettle();

      expect(_corpo(s, 'POST /usuarios')['papel'], 'admin');
      expect(find.text('Convite enviado por e-mail.'), findsOneWidget);
      expect(find.text('Convidar usuário'), findsNothing);
      expect(s.chamadas('GET /usuarios').length, antes + 1);
    });

    testWidgets('reenviar convite de quem já tem senha explica o motivo', (
      tester,
    ) async {
      final s = _servidorUsuarios()
        ..quandoErro('POST /usuarios/2/convite', 409, 'SENHA_JA_DEFINIDA');
      await abrirAppEm(tester, s, '/admin/usuarios');

      await _acao(tester, 'Marcos Ferreira', 'Reenviar convite');
      expect(s.chamadas('POST /usuarios/2/convite'), hasLength(1));
      expect(find.textContaining('já definiu a senha'), findsOneWidget);
    });

    testWidgets('desativar e reativar outro usuário', (tester) async {
      final s = _servidorUsuarios()
        ..quando('DELETE /usuarios/2', null, status: 204)
        ..quando('PATCH /usuarios/3', {});
      await abrirAppEm(tester, s, '/admin/usuarios');

      await _acao(tester, 'Marcos Ferreira', 'Desativar');
      await _confirmar(tester, 'Desativar');
      expect(s.chamadas('DELETE /usuarios/2'), hasLength(1));
      expect(find.text('Usuário desativado.'), findsOneWidget);

      await _acao(tester, 'Paula Dias', 'Reativar');
      expect(_corpo(s, 'PATCH /usuarios/3'), {'ativo': true});
      expect(find.text('Usuário reativado.'), findsOneWidget);
    });
  });

  group('configuração da loja', () {
    ServidorFalso servidorLoja({bool boasVindas = false}) {
      final s = ServidorFalso();
      s.sessao['loja'] = {
        ...s.sessao['loja'] as Map<String, dynamic>,
        'boas_vindas_disponivel': boasVindas,
        'boas_vindas_ativa': boasVindas,
        'boas_vindas_texto': 'Olá, {cliente}! Aqui é o {vendedor}.',
        'boas_vindas_espera_seg': 90,
      };
      s.quandoFn('PATCH /loja', (r) {
        final corpo = r.data is String ? jsonDecode(r.data) : r.data;
        return respostaJson(200, {...s.sessao['loja'] as Map, ...corpo});
      });
      return s;
    }

    Future<void> salvar(WidgetTester tester) async {
      final botao = find.widgetWithText(FilledButton, 'Salvar');
      await tester.scrollUntilVisible(
        botao,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(botao);
      await tester.pumpAndSettle();
    }

    testWidgets('preenche com a loja atual e salva tudo', (tester) async {
      final s = servidorLoja();
      await abrirAppEm(tester, s, '/admin/loja');

      expect(find.widgetWithText(TextFormField, 'Loja Centro'), findsOne);
      expect(find.widgetWithText(TextFormField, '15'), findsOneWidget);
      // Sem boas-vindas no servidor, a seção não aparece.
      expect(find.text('Boas-vindas automática'), findsNothing);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Loja Centro'),
        'Loja Centro Norte',
      );
      await tester.enterText(find.widgetWithText(TextFormField, '15'), '20');
      await salvar(tester);

      final corpo = _corpo(s, 'PATCH /loja');
      expect(corpo['nome'], 'Loja Centro Norte');
      expect(corpo['sla_resposta_min'], 20);
      expect(corpo['retencao_meses'], 12);
      expect(corpo['recado_assinatura'], true);
      expect(corpo['horario_comercial']['seg'], [
        ['08:00', '12:00'],
        ['13:00', '18:00'],
      ]);
      expect(corpo['horario_comercial']['dom'], isEmpty);
      expect(corpo['pesos_criterios']['agilidade'], 2);
      expect(corpo.containsKey('boas_vindas_ativa'), isFalse);
      expect(find.text('Configuração salva.'), findsOneWidget);
    });

    testWidgets('SLA fora da faixa não é enviado', (tester) async {
      final s = servidorLoja();
      await abrirAppEm(tester, s, '/admin/loja');

      await tester.enterText(find.widgetWithText(TextFormField, '15'), '0');
      await salvar(tester);

      expect(s.chamadas('PATCH /loja'), isEmpty);
      await tester.scrollUntilVisible(
        find.text('Informe um número de 1 a 1440'),
        -300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
    });

    testWidgets('fechar um dia envia o dia sem intervalos', (tester) async {
      final s = servidorLoja();
      await abrirAppEm(tester, s, '/admin/loja');

      final segunda = find.ancestor(
        of: find.text('Segunda'),
        matching: find.byType(Card),
      );
      await tester.ensureVisible(segunda);
      await tester.tap(
        find.descendant(of: segunda, matching: find.byType(Switch)),
      );
      await tester.pump();
      expect(
        find.descendant(of: segunda, matching: find.text('Fechado')),
        findsOneWidget,
      );
      await salvar(tester);

      expect(_corpo(s, 'PATCH /loja')['horario_comercial']['seg'], isEmpty);
    });

    testWidgets('boas-vindas: prévia com nomes de exemplo e envio', (
      tester,
    ) async {
      final s = servidorLoja(boasVindas: true);
      await abrirAppEm(tester, s, '/admin/loja');

      // Só o primeiro nome do cliente e do vendedor.
      final previa = find.text('Olá, Maria! Aqui é o Carlos.');
      await tester.scrollUntilVisible(
        previa,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(previa, findsOneWidget);
      await salvar(tester);

      final corpo = _corpo(s, 'PATCH /loja');
      expect(corpo['boas_vindas_ativa'], true);
      expect(
        corpo['boas_vindas_texto'],
        'Olá, {cliente}! Aqui é o {vendedor}.',
      );
      expect(corpo['boas_vindas_espera_seg'], 90);
      expect(corpo['boas_vindas_variacoes'], isEmpty);
    });
  });
}
