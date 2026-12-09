import 'package:auditor_vendas_front/app/preferencia_tema.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('seletor troca o tema do app e grava a escolha', (tester) async {
    final armazenamento = ArmazenamentoTemaMemoria();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [armazenamentoTemaProvider.overrideWithValue(armazenamento)],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            theme: ThemeData(brightness: Brightness.light),
            darkTheme: ThemeData(brightness: Brightness.dark),
            themeMode: ref.watch(temaProvider),
            home: const Scaffold(body: SeletorTema()),
          ),
        ),
      ),
    );

    BuildContext ctx() => tester.element(find.byType(SeletorTema));
    expect(Theme.of(ctx()).brightness, Brightness.light);

    await tester.tap(find.text('Escuro'));
    await tester.pumpAndSettle();
    expect(Theme.of(ctx()).brightness, Brightness.dark);
    expect(armazenamento.valor, ThemeMode.dark);

    await tester.tap(find.text('Automático'));
    await tester.pumpAndSettle();
    expect(armazenamento.valor, ThemeMode.system);
  });

  testWidgets('abre no tema lido antes do runApp', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [temaInicialProvider.overrideWithValue(ThemeMode.dark)],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            darkTheme: ThemeData(brightness: Brightness.dark),
            themeMode: ref.watch(temaProvider),
            home: const Scaffold(body: SeletorTema()),
          ),
        ),
      ),
    );
    expect(
      Theme.of(tester.element(find.byType(SeletorTema))).brightness,
      Brightness.dark,
    );
  });
}
