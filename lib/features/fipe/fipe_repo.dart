import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/cliente_api.dart';
import '../../core/api/pagina.dart';
import '../../core/sessao/sessao.dart';
import 'modelos.dart';

final fipeRepoProvider = Provider<FipeRepo>((ref) {
  ref.watch(usuarioAtualProvider);
  return FipeRepo(ref.watch(clienteApiProvider));
});

/// Consulta FIPE (spec 25). Nada daqui é enviado ao WhatsApp nem gravado no
/// lead: o backend só fala com as fontes da tabela.
class FipeRepo {
  const FipeRepo(this._api);

  final ClienteApi _api;

  /// `GET /leads/{id}/fipe`: resolve com a última auditoria. Os códigos já
  /// escolhidos no painel valem mais que ela.
  Future<ResolucaoFipe> resolver(
    int leadId, {
    String? tipo,
    String? marca,
    String? modelo,
    String? ano,
  }) async {
    final resposta = await _api.get(
      '/leads/$leadId/fipe',
      query: {'tipo': tipo, 'marca': marca, 'modelo': modelo, 'ano': ano},
    );
    return ResolucaoFipe.deJson(mapa(resposta.data));
  }

  Future<List<ItemFipe>> marcas(String tipo) =>
      _lista('/fipe/marcas', {'tipo': tipo});

  /// As versões ("modelos" na FIPE) da marca.
  Future<List<ItemFipe>> modelos(String tipo, String marca) =>
      _lista('/fipe/modelos', {'tipo': tipo, 'marca': marca});

  /// Anos e combustíveis da versão.
  Future<List<ItemFipe>> anos(String tipo, String marca, String modelo) =>
      _lista('/fipe/anos', {'tipo': tipo, 'marca': marca, 'modelo': modelo});

  Future<ValorFipe> valor(
    String tipo,
    String marca,
    String modelo,
    String ano,
  ) async {
    final resposta = await _api.get(
      '/fipe/valor',
      query: {'tipo': tipo, 'marca': marca, 'modelo': modelo, 'ano': ano},
    );
    return ValorFipe.deJson(mapa(resposta.data));
  }

  Future<List<ItemFipe>> _lista(String caminho, Map<String, dynamic> q) async {
    final resposta = await _api.get(caminho, query: q);
    return Pagina.deJson(mapa(resposta.data), ItemFipe.deJson).itens;
  }
}
