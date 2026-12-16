import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workmanager/workmanager.dart';

import 'app/preferencia_som.dart';
import 'app/preferencia_tema.dart';
import 'app/router.dart';
import 'app/tema.dart';
import 'core/sessao/sessao.dart';
import 'features/atuacao/contador_icone.dart';
import 'features/atuacao/partida.dart';
import 'widgets/abertura_animada.dart';
import 'features/assinatura/loja_inativa_tela.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // A OFL pede que a licença acompanhe a fonte: aparece em "Licenças".
  LicenseRegistry.addLicense(() async* {
    final texto = await rootBundle.loadString(
      'assets/fontes/Inter-LICENSE.txt',
    );
    yield LicenseEntryWithLineBreaks(['Inter'], texto);
  });
  final temaInicial = await const ArmazenamentoTemaSeguro().ler();
  final somInicial = await const ArmazenamentoSomSeguro().ler();
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    // Consulta do número no ícone com o app fechado (spec 30).
    await Workmanager().initialize(despachanteContador);
  }
  runApp(
    // Sem repetição automática: uma consulta que falha não pode ser refeita
    // sozinha (algumas chamam a IA). As telas oferecem "Tentar de novo".
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        temaInicialProvider.overrideWithValue(temaInicial),
        somInicialProvider.overrideWithValue(somInicial),
      ],
      child: const App(),
    ),
  );
}

class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(sessaoProvider.select((s) => s.status));
    // Número no ícone (spec 30): liga com a sessão e desliga no logout.
    ref.listen(sessaoProvider.select((s) => s.status), (_, novo) {
      final contador = ref.read(contadorIconeProvider);
      if (novo == StatusSessao.logado) contador.ativar();
      if (novo == StatusSessao.deslogado) contador.desativar();
      // Partida do medidor depois do login (spec 39, requisito 1).
      if (novo == StatusSessao.logado) {
        ref.read(partidaProvider.notifier).armar();
      }
    });
    // Cria o controle da partida na abertura: pré-carrega o som e passa a
    // contar o tempo fora do app.
    ref.listen(partidaProvider, (_, _) {});
    return MaterialApp.router(
      title: 'EmplaKey',
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(roteadorProvider),
      scaffoldMessengerKey: chaveMensagens,
      theme: tema(Brightness.light),
      darkTheme: tema(Brightness.dark),
      themeMode: ref.watch(temaProvider),
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Nenhuma tela é montada antes de saber se há sessão (F01, item 4).
      builder: (context, child) => switch (status) {
        StatusSessao.iniciando => const AberturaAnimada(),
        StatusSessao.semConexao => AberturaAnimada(
          aoTentarDeNovo: () => ref.read(sessaoProvider.notifier).restaurar(),
        ),
        _ => FaixaDaLoja(
          aoTocarSuspensa: () =>
              ref.read(roteadorProvider).push('/loja-inativa'),
          aoAbrirAssinatura: () =>
              ref.read(roteadorProvider).push('/admin/loja'),
          child: child!,
        ),
      },
    );
  }
}
