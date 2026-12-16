// Partida do motor no medidor do Painel (spec 39).
import 'package:auditor_vendas_front/app/preferencia_som.dart';
import 'package:auditor_vendas_front/features/atuacao/painel_blocos.dart';
import 'package:auditor_vendas_front/features/atuacao/partida.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TocadorFalso implements TocadorPartida {
  int preparos = 0;
  int toques = 0;
  int cortes = 0;

  @override
  Future<void> preparar() async => preparos++;
  @override
  Future<void> tocar() async => toques++;
  @override
  Future<void> cortar() async => cortes++;
}

Duration _ms(int ms) => Duration(milliseconds: ms);

/// Posição desenhada pelo ponteiro agora.
double _ponteiro(WidgetTester tester) {
  final pintura = tester.widget<CustomPaint>(
    find.descendant(
      of: find.byType(Medidor),
      matching: find.byType(CustomPaint),
    ),
  );
  return (pintura.painter as dynamic).fracao as double;
}

void main() {
  group('curva do ponteiro', () {
    test('ignição, subida, pico e descida até o valor', () {
      expect(posicaoPartida(Duration.zero, 0.6), 0);
      for (final ms in [20, 80, 150, 190]) {
        expect(posicaoPartida(_ms(ms), 0.6), inInclusiveRange(0, 0.04));
      }
      expect(posicaoPartida(_ms(550), 0.6), inExclusiveRange(0.3, 0.7));
      for (final ms in [900, 930, 990]) {
        expect(posicaoPartida(_ms(ms), 0.6), closeTo(picoPartida, 0.01));
      }
      // A descida é gradual e nunca passa do valor.
      var anterior = posicaoPartida(_ms(1000), 0.6);
      for (var ms = 1050; ms <= 2200; ms += 50) {
        final agora = posicaoPartida(_ms(ms), 0.6);
        expect(agora, lessThanOrEqualTo(anterior + 1e-9));
        expect(agora, greaterThanOrEqualTo(0.6 - 1e-9));
        anterior = agora;
      }
      expect(posicaoPartida(_ms(2200), 0.6), 0.6);
      expect(posicaoPartida(_ms(3000), 0.6), 0.6);
    });

    test('nunca passa do pico, e sem dados termina no zero', () {
      for (var ms = 0; ms <= 2200; ms += 10) {
        expect(posicaoPartida(_ms(ms), 0.9), lessThanOrEqualTo(0.93));
      }
      // Com 100%, o ponteiro sai do pico e termina no fim da escala.
      expect(posicaoPartida(_ms(1000), 1.0), closeTo(picoPartida, 0.01));
      expect(posicaoPartida(_ms(2200), 1.0), 1.0);
      expect(posicaoPartida(_ms(2200), 0), 0);
      expect(posicaoPartida(_ms(1600), 0), inExclusiveRange(0, picoPartida));
    });
  });

  group('quando a partida acontece', () {
    late DateTime agora;
    late ProviderContainer container;

    setUp(() {
      agora = DateTime(2026, 12, 16, 9);
      container = ProviderContainer(
        overrides: [
          relogioPartidaProvider.overrideWithValue(() => agora),
          tocadorPartidaProvider.overrideWithValue(_TocadorFalso()),
        ],
      );
      addTearDown(container.dispose);
    });

    test('pendente na abertura, uma vez só', () {
      final controle = container.read(partidaProvider.notifier);
      expect(container.read(partidaProvider), isTrue);
      expect(controle.consumir(), isTrue);
      expect(controle.consumir(), isFalse);
      controle.armar(); // login
      expect(controle.consumir(), isTrue);
    });

    test('volta do segundo plano: só depois de 30 minutos', () {
      final controle = container.read(partidaProvider.notifier)..consumir();

      controle.didChangeAppLifecycleState(AppLifecycleState.paused);
      agora = agora.add(const Duration(minutes: 29));
      controle.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(container.read(partidaProvider), isFalse);

      controle.didChangeAppLifecycleState(AppLifecycleState.inactive);
      controle.didChangeAppLifecycleState(AppLifecycleState.hidden);
      controle.didChangeAppLifecycleState(AppLifecycleState.paused);
      agora = agora.add(const Duration(minutes: 30));
      controle.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(container.read(partidaProvider), isTrue);
    });

    test('sair do app corta o som', () {
      final tocador = _TocadorFalso();
      final c = ProviderContainer(
        overrides: [tocadorPartidaProvider.overrideWithValue(tocador)],
      );
      addTearDown(c.dispose);
      c
          .read(partidaProvider.notifier)
          .didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(tocador.cortes, 1);
      expect(tocador.preparos, 1, reason: 'som pré-carregado na abertura');
    });
  });

  group('medidor do Painel', () {
    late _TocadorFalso tocador;

    Future<ProviderContainer> montar(
      WidgetTester tester, {
      double? fracao = 0.5,
      bool som = true,
      bool semAnimacoes = false,
      bool aba = true,
    }) async {
      tocador = _TocadorFalso();
      final container = ProviderContainer(
        overrides: [
          tocadorPartidaProvider.overrideWithValue(tocador),
          somInicialProvider.overrideWithValue(som),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MediaQuery(
            data: MediaQueryData(disableAnimations: semAnimacoes),
            child: MaterialApp(
              home: TickerMode(
                enabled: aba,
                child: Center(
                  child: SizedBox(
                    width: 175,
                    child: Medidor(fracao: fracao, partida: true),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(); // a partida começa no quadro seguinte
      return container;
    }

    testWidgets('partida com som: sobe até o pico e volta ao valor', (
      tester,
    ) async {
      final container = await montar(tester);
      expect(tocador.toques, 1);
      expect(container.read(partidaProvider), isFalse);

      await tester.pump(_ms(900));
      expect(_ponteiro(tester), closeTo(picoPartida, 0.01));
      await tester.pump(_ms(500));
      expect(_ponteiro(tester), inExclusiveRange(0.5, picoPartida));
      await tester.pumpAndSettle();
      expect(_ponteiro(tester), 0.5);

      // Mudança de valor depois: a animação curta, sem som.
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Center(
              child: SizedBox(
                width: 175,
                child: Medidor(fracao: 0.8, partida: true),
              ),
            ),
          ),
        ),
      );
      await tester.pump(_ms(300));
      expect(_ponteiro(tester), inExclusiveRange(0.5, 0.8));
      await tester.pumpAndSettle();
      expect(_ponteiro(tester), closeTo(0.8, 1e-9));
      expect(tocador.toques, 1);
    });

    testWidgets('sem dados, a partida termina no zero', (tester) async {
      await montar(tester, fracao: null);
      await tester.pump(_ms(900));
      expect(_ponteiro(tester), closeTo(picoPartida, 0.01));
      await tester.pumpAndSettle();
      expect(_ponteiro(tester), 0);
    });

    testWidgets('com a chave desligada, a partida acontece sem som', (
      tester,
    ) async {
      await montar(tester, som: false);
      await tester.pump(_ms(900));
      expect(_ponteiro(tester), closeTo(picoPartida, 0.01));
      expect(tocador.toques, 0);
      await tester.pumpAndSettle();
    });

    testWidgets('"Remover animações": direto no valor, sem som', (
      tester,
    ) async {
      final container = await montar(tester, semAnimacoes: true);
      expect(_ponteiro(tester), 0.5);
      expect(tocador.toques, 0);
      expect(container.read(partidaProvider), isFalse);
    });

    testWidgets('fora da aba ativa, a partida espera', (tester) async {
      final container = await montar(tester, aba: false);
      expect(tocador.toques, 0);
      expect(container.read(partidaProvider), isTrue);
    });

    testWidgets('sair do Painel durante a partida corta o som', (tester) async {
      await montar(tester);
      await tester.pump(_ms(500));
      await tester.pumpWidget(const SizedBox());
      expect(tocador.cortes, 1);
    });

    testWidgets('voltar depois de 30 minutos repete a partida', (tester) async {
      final container = await montar(tester);
      await tester.pumpAndSettle();
      container.read(partidaProvider.notifier).armar();
      await tester.pump();
      await tester.pump();
      expect(tocador.toques, 2);
      await tester.pump(_ms(900));
      expect(_ponteiro(tester), closeTo(picoPartida, 0.01));
      await tester.pumpAndSettle();
    });
  });

  testWidgets('chave em Mais: grava no aparelho e toca a amostra', (
    tester,
  ) async {
    final tocador = _TocadorFalso();
    final armazenamento = ArmazenamentoSomMemoria();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          tocadorPartidaProvider.overrideWithValue(tocador),
          armazenamentoSomProvider.overrideWithValue(armazenamento),
        ],
        child: const MaterialApp(home: Material(child: ChaveSomPartida())),
      ),
    );
    expect(find.text('Som do motor ao abrir o app'), findsOneWidget);
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      isTrue,
    );

    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();
    expect(armazenamento.valor, isFalse);
    expect(tocador.toques, 0);

    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();
    expect(armazenamento.valor, isTrue);
    expect(tocador.toques, 1);
  });
}
