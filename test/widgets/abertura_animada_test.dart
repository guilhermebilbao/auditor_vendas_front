import 'package:auditor_vendas_front/app/tema.dart';
import 'package:auditor_vendas_front/widgets/abertura_animada.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _envolver(Widget filho) =>
    MaterialApp(theme: tema(Brightness.light), home: filho);

void main() {
  testWidgets('carregando: mostra o medidor animado, sem botão', (
    tester,
  ) async {
    await tester.pumpWidget(_envolver(const AberturaAnimada()));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(MedidorCarregando), findsOneWidget);
    expect(find.text('Tentar de novo'), findsNothing);
    // O loop continua: a tela não "assenta".
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('sem conexão: troca o medidor pelo aviso e pelo botão', (
    tester,
  ) async {
    var tentativas = 0;
    await tester.pumpWidget(
      _envolver(AberturaAnimada(aoTentarDeNovo: () => tentativas++)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MedidorCarregando), findsNothing);
    expect(find.text('Sem conexão com o servidor.'), findsOneWidget);
    await tester.tap(find.text('Tentar de novo'));
    expect(tentativas, 1);
  });

  testWidgets('com animações desligadas, o medidor fica parado', (
    tester,
  ) async {
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: _envolver(const AberturaAnimada()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(MedidorCarregando), findsOneWidget);
  });
}
