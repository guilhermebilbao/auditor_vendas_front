import 'package:flutter/foundation.dart';

const _apiUrlDefinida = String.fromEnvironment('API_URL');

/// Backend de produção. É o padrão do build de release sem `API_URL`, para
/// que um APK ou build de iOS esquecido sem o `--dart-define` não saia
/// apontando para `localhost` (o app instalaria e não conectaria).
const apiUrlProducao = 'https://www.emplakey.com';

/// URL do backend (F01, item 1): `--dart-define=API_URL=https://api...`.
/// Sem a variável, o release usa [apiUrlProducao] e o debug usa o backend
/// local. No emulador Android, o `localhost` da máquina é `10.0.2.2`.
String get apiUrl => resolverApiUrl(
  definida: _apiUrlDefinida,
  release: kReleaseMode,
  emuladorAndroid: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
);

@visibleForTesting
String resolverApiUrl({
  required String definida,
  required bool release,
  required bool emuladorAndroid,
}) {
  var url = definida.trim();
  if (url.isEmpty) {
    if (release) {
      url = apiUrlProducao;
    } else {
      url = emuladorAndroid ? 'http://10.0.2.2:8088' : 'http://localhost:8088';
    }
  }
  return url.endsWith('/') ? url.substring(0, url.length - 1) : url;
}

/// Fuso das lojas (`America/Sao_Paulo`). O Brasil não tem horário de verão
/// desde 2019, então o deslocamento é fixo.
const fusoLoja = Duration(hours: -3);

/// Termos de uso e política de privacidade mostrados no cadastro (spec 19).
/// A [versaoTermos] vai junto com o aceite; mude-a quando o texto mudar.
const urlTermos = String.fromEnvironment(
  'URL_TERMOS',
  defaultValue: 'https://www.emplakey.com/termos',
);
const urlPrivacidade = String.fromEnvironment(
  'URL_PRIVACIDADE',
  defaultValue: 'https://www.emplakey.com/privacidade',
);
const versaoTermos = String.fromEnvironment(
  'VERSAO_TERMOS',
  defaultValue: '2026-11',
);

/// Cadastro de loja e cobrança dentro do app. No iOS ficam de fora (decisão de
/// 2026-12-09): o app de iPhone é só para lojas que já são clientes, então não
/// cria conta (regra 5.1.1(v) da Apple) nem leva o usuário a pagar fora da
/// Apple (regra 3.1.1). Sem botão de assinar, sem link de pagamento e sem
/// textos que mandem pagar; o Android e o site seguem iguais.
bool get vendaNoApp => kIsWeb || defaultTargetPlatform != TargetPlatform.iOS;
