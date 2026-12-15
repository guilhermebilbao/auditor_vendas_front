import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:auditor_vendas_front/app/router.dart';
import 'package:auditor_vendas_front/core/api/cliente_api.dart';
import 'package:auditor_vendas_front/core/sessao/armazenamento_token.dart';
import 'package:auditor_vendas_front/core/sessao/sessao.dart';
import 'package:auditor_vendas_front/main.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Servidor falso para o `dio`: responde pelo [responder] e guarda as chamadas.
class AdaptadorFalso implements HttpClientAdapter {
  AdaptadorFalso(this.responder);

  final FutureOr<ResponseBody> Function(RequestOptions) responder;
  final chamadas = <RequestOptions>[];

  int vezes(String caminho) =>
      chamadas.where((c) => c.uri.path.endsWith(caminho)).length;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    chamadas.add(options);
    return responder(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody respostaJson(
  int status,
  Object? corpo, {
  Map<String, String> headers = const {},
}) => ResponseBody.fromString(
  corpo == null ? '' : jsonEncode(corpo),
  status,
  headers: {
    'content-type': ['application/json'],
    for (final h in headers.entries) h.key: [h.value],
  },
);

ResponseBody respostaErro(int status, String codigo, {String erro = ''}) =>
    respostaJson(status, {'erro': erro, 'codigo': codigo, 'detalhes': {}});

Map<String, dynamic> sessaoJson(String token, DateTime expiraEm) => {
  'access_token': 'acesso-$token',
  'refresh_token': 'refresh-$token',
  'token_type': 'Bearer',
  'expira_em': expiraEm.toUtc().toIso8601String(),
  'usuario': {
    'id': 1,
    'nome': 'Ana',
    'email': 'ana@loja.com',
    'papel': 'admin',
    'ativo': true,
    'senha_definida': true,
    'ultimo_login_em': null,
    'criado_em': '2026-09-01T10:00:00-03:00',
  },
  'loja': {
    'id': 'loja_centro',
    'nome': 'Loja Centro',
    'retencao_meses': 12,
    'sla_resposta_min': 15,
    'horario_comercial': {
      'seg': [
        ['08:00', '12:00'],
        ['13:00', '18:00'],
      ],
      'dom': [],
    },
    'pesos_criterios': {'agilidade': 2},
  },
};

/// Envolve um widget no mínimo que as telas do app esperam.
Widget app(Widget filho) => ProviderScope(
  child: MaterialApp(
    locale: const Locale('pt', 'BR'),
    supportedLocales: const [Locale('pt', 'BR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(body: filho),
  ),
);

/// PNG transparente de 1x1, para os testes que exibem uma imagem.
final pngMinimo = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA'
  '60e6kgAAAABJRU5ErkJggg==',
);

/// Backend falso para abrir o app inteiro: responde a sessão (admin da
/// `sessaoJson`) e o que for cadastrado em [quando]; o resto é 404.
class ServidorFalso {
  ServidorFalso({Map<String, dynamic>? sessao})
    : sessao =
          sessao ??
          sessaoJson('1', DateTime.now().add(const Duration(hours: 1)));

  Map<String, dynamic> sessao;
  final _rotas = <String, FutureOr<ResponseBody> Function(RequestOptions)>{};
  late final adaptador = AdaptadorFalso(_responder);

  /// [rota] é `MÉTODO /caminho`, sem o `/api/v1` e sem a query.
  void quando(String rota, Object? corpo, {int status = 200}) =>
      _rotas[rota] = (_) => respostaJson(status, corpo);

  void quandoErro(String rota, int status, String codigo) =>
      _rotas[rota] = (_) => respostaErro(status, codigo);

  void quandoFn(
    String rota,
    FutureOr<ResponseBody> Function(RequestOptions) responder,
  ) => _rotas[rota] = responder;

  /// As chamadas feitas a [rota], na ordem.
  List<RequestOptions> chamadas(String rota) =>
      adaptador.chamadas.where((r) => _chave(r) == rota).toList();

  static String _chave(RequestOptions r) =>
      '${r.method} ${r.uri.path.replaceFirst(RegExp(r'^.*/api/v1'), '')}';

  FutureOr<ResponseBody> _responder(RequestOptions r) {
    final chave = _chave(r);
    final rota = _rotas[chave];
    if (rota != null) return rota(r);
    if (chave == 'POST /auth/refresh' || chave == 'GET /me') {
      return respostaJson(200, sessao);
    }
    return respostaErro(404, 'NAO_ENCONTRADO');
  }
}

/// Abre o app logado como admin, no tamanho de um celular Android comum
/// (411 x 891), e vai para [rota].
Future<GoRouter> abrirAppEm(
  WidgetTester tester,
  ServidorFalso servidor,
  String rota,
) async {
  tester.view.physicalSize = const Size(1080, 2340);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);

  final api = ClienteApi(
    armazenamento: ArmazenamentoMemoria('refresh-0'),
    urlBase: 'http://teste',
    adaptador: servidor.adaptador,
  );
  final container = ProviderContainer(
    // Igual ao main.dart: sem repetição automática das consultas.
    retry: (_, _) => null,
    overrides: [clienteApiProvider.overrideWithValue(api)],
  );
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: container, child: const App()),
  );
  await tester.pumpAndSettle();
  final roteador = container.read(roteadorProvider);
  roteador.go(rota);
  await tester.pumpAndSettle();
  return roteador;
}
