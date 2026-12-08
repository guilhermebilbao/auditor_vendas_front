import 'package:auditor_vendas_front/widgets/barra_pilula.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('folga inferior inclui o inset do sistema (barra de gestos, '
      'taskbar do tablet) mesmo dentro do Scaffold com extendBody', (
    tester,
  ) async {
    const inset = 48.0;
    double? folga;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(400, 800),
          padding: EdgeInsets.only(bottom: inset),
          viewPadding: EdgeInsets.only(bottom: inset),
        ),
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              extendBody: true,
              body: EscopoBarraPilula(
                contextoExterno: context,
                child: Scaffold(
                  appBar: AppBar(),
                  body: Builder(
                    builder: (context) {
                      folga = BarraPilula.folgaInferior(context);
                      return const SizedBox();
                    },
                  ),
                ),
              ),
              bottomNavigationBar: BarraPilula(
                destinos: const [
                  (rotulo: 'A', icone: Icons.abc, iconeAtivo: Icons.abc),
                  (rotulo: 'B', icone: Icons.abc, iconeAtivo: Icons.abc),
                ],
                indiceAtual: 0,
                aoSelecionar: (_) {},
              ),
            ),
          ),
        ),
      ),
    );

    // Altura da pílula (72) + margem (16) + inset do sistema.
    expect(folga, 72 + 16 + inset);
  });

  testWidgets('fora da casca a folga é zero', (tester) async {
    double? folga;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            folga = BarraPilula.folgaInferior(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(folga, 0);
  });
}
