import 'dart:async';

import 'package:auditor_vendas_front/core/api/api_exception.dart';
import 'package:auditor_vendas_front/features/auditoria/analise_view.dart';
import 'package:auditor_vendas_front/features/auditoria/modelos.dart';
import 'package:auditor_vendas_front/features/auditoria/resumo_em_audio.dart';
import 'package:auditor_vendas_front/features/auditoria/voz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../apoio.dart';

/// Voz falsa: guarda o que foi pedido.
class _VozFalsa implements Voz {
  _VozFalsa({this.temVoz = true});

  bool temVoz;
  final chamadas = <String>[];
  VoidCallback? fim;

  @override
  set aoTerminar(VoidCallback? callback) => fim = callback;

  @override
  Future<bool> preparar() async => temVoz;

  @override
  Future<void> falar(String texto) async => chamadas.add('falar');

  @override
  Future<void> pausar() async => chamadas.add('pausar');

  @override
  Future<void> parar() async => chamadas.add('parar');

  @override
  Future<void> abrirConfiguracoes() async => chamadas.add('configuracoes');
}

final _roteiro = List.filled(78, 'palavra').join(' '); // ~30 s

Future<void> _abrir(
  WidgetTester tester, {
  required _VozFalsa voz,
  required Future<String> Function() buscar,
  String? inicial,
}) async {
  await tester.pumpWidget(
    app(
      ResumoEmAudio(buscarRoteiro: buscar, voz: voz, roteiroInicial: inicial),
    ),
  );
}

void main() {
  test('duração estimada de 5 em 5 segundos', () {
    expect(duracaoEstimada(_roteiro), 30);
    expect(duracaoEstimada('uma'), 5);
    expect(duracaoEstimada(List.filled(130, 'x').join(' ')), 50);
  });

  test('a auditoria lê o roteiro_audio, nulo quando não veio', () {
    final base = {'id': 1, 'lead_id': 2, 'analise': <String, dynamic>{}};
    expect(Auditoria.deJson(base).roteiroAudio, isNull);
    expect(
      Auditoria.deJson({...base, 'roteiro_audio': 'O lead está morno.'})
          .roteiroAudio,
      'O lead está morno.',
    );
  });

  testWidgets('com o roteiro gravado: fala na hora, pausa, continua e para', (
    tester,
  ) async {
    final voz = _VozFalsa();
    var buscas = 0;
    await _abrir(
      tester,
      voz: voz,
      inicial: _roteiro,
      buscar: () async {
        buscas++;
        return _roteiro;
      },
    );

    await tester.tap(find.text('Ouvir resumo'));
    await tester.pump();
    expect(buscas, 0);
    expect(find.text('Pausar'), findsOneWidget);
    expect(find.text('~30 s'), findsOneWidget);

    await tester.tap(find.text('Pausar'));
    await tester.pump();
    expect(find.text('Continuar'), findsOneWidget);

    await tester.tap(find.text('Continuar'));
    await tester.pump();
    await tester.tap(find.text('Parar'));
    await tester.pump();
    expect(voz.chamadas, ['falar', 'pausar', 'falar', 'parar']);
    expect(find.text('Ouvir resumo'), findsOneWidget);
  });

  testWidgets('sem roteiro: prepara uma vez só e mostra o texto', (
    tester,
  ) async {
    final voz = _VozFalsa();
    final resposta = Completer<String>();
    var buscas = 0;
    await _abrir(
      tester,
      voz: voz,
      buscar: () {
        buscas++;
        return resposta.future;
      },
    );
    expect(find.text('Ver o texto do resumo'), findsNothing);

    await tester.tap(find.text('Ouvir resumo'));
    await tester.pump();
    expect(find.text('Preparando o resumo…'), findsOneWidget);

    resposta.complete(_roteiro);
    await tester.pump();
    await tester.pump();
    expect(find.text('Pausar'), findsOneWidget);

    voz.fim!(); // a fala terminou sozinha
    await tester.pump();
    await tester.tap(find.text('Ouvir resumo'));
    await tester.pump();
    expect(buscas, 1);

    await tester.tap(find.text('Ver o texto do resumo'));
    await tester.pump();
    expect(find.text(_roteiro), findsOneWidget);
  });

  testWidgets('sem voz em português: abre o texto e as configurações', (
    tester,
  ) async {
    final voz = _VozFalsa(temVoz: false);
    await _abrir(tester, voz: voz, buscar: () async => _roteiro);

    await tester.tap(find.text('Ouvir resumo'));
    await tester.pumpAndSettle();
    expect(
      find.text('Este aparelho não tem voz em português instalada.'),
      findsOneWidget,
    );
    expect(find.text(_roteiro), findsOneWidget);
    expect(voz.chamadas, isNot(contains('falar')));

    await tester.tap(find.text('Abrir configurações de voz'));
    await tester.pump();
    expect(voz.chamadas, ['configuracoes']);
  });

  testWidgets('IA demorou: mensagem e "Tentar de novo"', (tester) async {
    final voz = _VozFalsa();
    final respostas = <Object>[
      const ApiException(status: 504, codigo: 'IA_TIMEOUT'),
      _roteiro,
    ];
    await _abrir(
      tester,
      voz: voz,
      buscar: () async {
        final r = respostas.removeAt(0);
        if (r is ApiException) throw r;
        return r as String;
      },
    );

    await tester.tap(find.text('Ouvir resumo'));
    await tester.pumpAndSettle();
    expect(find.text('Não consegui preparar o resumo agora.'), findsOneWidget);

    await tester.tap(find.text('Tentar de novo'));
    await tester.pumpAndSettle();
    expect(find.text('Pausar'), findsOneWidget);
    expect(find.text('Não consegui preparar o resumo agora.'), findsNothing);
  });

  testWidgets('limite atingido: mensagem do código', (tester) async {
    await _abrir(
      tester,
      voz: _VozFalsa(),
      buscar: () async => throw const ApiException(
        status: 429,
        codigo: 'LIMITE_EXCEDIDO',
        mensagem: 'texto do servidor',
      ),
    );
    await tester.tap(find.text('Ouvir resumo'));
    await tester.pumpAndSettle();
    expect(
      find.text('Muitas solicitações em pouco tempo. Aguarde um minuto.'),
      findsOneWidget,
    );
  });

  testWidgets('IA indisponível: o botão some', (tester) async {
    await _abrir(
      tester,
      voz: _VozFalsa(),
      buscar: () async =>
          throw const ApiException(status: 503, codigo: 'IA_INDISPONIVEL'),
    );
    await tester.tap(find.text('Ouvir resumo'));
    await tester.pumpAndSettle();
    expect(find.text('Ouvir resumo'), findsNothing);
    expect(find.textContaining('Não consegui'), findsNothing);
  });

  testWidgets('a fala para ao sair da tela e no segundo plano', (tester) async {
    final voz = _VozFalsa();
    await _abrir(tester, voz: voz, inicial: _roteiro, buscar: () async => '');
    await tester.tap(find.text('Ouvir resumo'));
    await tester.pump();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    await tester.pump();
    expect(voz.chamadas, ['falar', 'parar']);
    expect(find.text('Ouvir resumo'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);

    await tester.tap(find.text('Ouvir resumo'));
    await tester.pump();
    await tester.pumpWidget(app(const SizedBox()));
    expect(voz.chamadas, ['falar', 'parar', 'falar', 'parar']);
  });

  testWidgets('Plano de ação: o botão aparece só com id e feedback', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final comFeedback = AnaliseIA.deJson({
      'plano_acao_gestor': {'feedback_vendedor': 'Ligar hoje.'},
    });
    final semFeedback = AnaliseIA.deJson(const {});

    Future<void> mostrar(AnaliseIA a, int? id) => tester.pumpWidget(
      ProviderScope(
        overrides: [vozProvider.overrideWithValue(_VozFalsa())],
        child: MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(child: AnaliseView(a, auditoriaId: id)),
          ),
        ),
      ),
    );

    await mostrar(comFeedback, 7);
    expect(find.text('Ouvir resumo'), findsOneWidget);
    await mostrar(comFeedback, null);
    expect(find.text('Ouvir resumo'), findsNothing);
    await mostrar(semFeedback, 7);
    expect(find.text('Ouvir resumo'), findsNothing);
  });
}
