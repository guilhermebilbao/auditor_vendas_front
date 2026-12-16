import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_exception.dart';
import '../../core/api/cliente_api.dart';
import '../../core/api/pagina.dart';
import '../../core/sessao/sessao.dart';
import 'modelos.dart';

final leadsRepoProvider = Provider<LeadsRepo>((ref) {
  ref.watch(usuarioAtualProvider);
  return LeadsRepo(ref.watch(clienteApiProvider));
});

final leadProvider = FutureProvider.autoDispose.family<LeadDetalhe, int>(
  (ref, id) => ref.watch(leadsRepoProvider).detalhe(id),
);

final metricasLeadProvider = FutureProvider.autoDispose
    .family<MetricasLead, int>(
      (ref, id) => ref.watch(leadsRepoProvider).metricas(id),
    );

/// Recados do gerente ao vendedor sobre o cliente (spec 31, etapa 3).
final recadosProvider = FutureProvider.autoDispose.family<List<Recado>, int>(
  (ref, id) => ref.watch(leadsRepoProvider).recados(id),
);

// RFC 3339 em UTC, sem fração de segundo.
String _rfc3339(DateTime instante) =>
    '${instante.toUtc().toIso8601String().split('.').first}Z';

class LeadsRepo {
  const LeadsRepo(this._api);

  final ClienteApi _api;

  /// `GET /leads`. Com [atualizadosDesde], traz só os leads com mensagem ou
  /// auditoria nova desde aquele instante.
  Future<Pagina<Lead>> listar(
    FiltrosLeads filtros, {
    String? cursor,
    int limite = 50,
    DateTime? atualizadosDesde,
  }) async {
    final resposta = await _api.get(
      '/leads',
      query: {
        ...filtros.paraQuery(),
        'limit': limite,
        'cursor': cursor,
        'atualizados_desde': atualizadosDesde == null
            ? null
            : _rfc3339(atualizadosDesde),
      },
    );
    return Pagina.deJson(mapa(resposta.data), Lead.deJson);
  }

  Future<LeadDetalhe> detalhe(int id) async =>
      LeadDetalhe.deJson(mapa((await _api.get('/leads/$id')).data));

  /// `GET /leads/{id}/mensagens`.
  ///
  /// Sem parâmetros é a abertura da conversa, que o backend registra como
  /// leitura (LGPD). [antes], [depois] e [ids] não geram esse registro.
  Future<PaginaMensagens> mensagens(
    int leadId, {
    int? limite,
    String? antes,
    String? depois,
    List<int>? ids,
  }) async {
    final resposta = await _api.get(
      '/leads/$leadId/mensagens',
      query: {
        'limit': limite,
        'antes': antes,
        'depois': depois,
        'ids': ids?.join(','),
      },
    );
    return PaginaMensagens.deJson(mapa(resposta.data));
  }

  Future<MetricasLead> metricas(int id) async =>
      MetricasLead.deJson(mapa((await _api.get('/leads/$id/metricas')).data));

  /// `GET /leads/{id}/export` (admin): o JSON com todos os dados do cliente.
  Future<String> exportar(int id) async {
    final resposta = await _api.get('/leads/$id/export');
    return const JsonEncoder.withIndent('  ').convert(resposta.data);
  }

  /// `PATCH /leads/{id}`: marca ou desmarca como contato pessoal do vendedor
  /// (spec 22).
  Future<Lead> marcarPessoal(int id, {required bool pessoal}) async {
    final resposta = await _api.patch(
      '/leads/$id',
      corpo: {'pessoal': pessoal},
    );
    return Lead.deJson(mapa(resposta.data));
  }

  /// `GET /leads/{id}/recados`. Um backend sem a etapa 3 da spec 31 responde
  /// 404: a conversa segue sem os recados.
  Future<List<Recado>> recados(int id) async {
    try {
      final resposta = await _api.get('/leads/$id/recados');
      return listaDeMapas(mapa(resposta.data)['itens'])
          .map(Recado.deJson)
          .toList();
    } on ApiException catch (e) {
      if (e.status == 404 && e.codigo != 'LEAD_NAO_ENCONTRADO') return const [];
      rethrow;
    }
  }

  /// `POST /leads/{id}/recados`: o gerente abriu o WhatsApp com o recado.
  Future<Recado> registrarRecado(
    int id, {
    String texto = '',
    int? esperaMin,
  }) async {
    final resposta = await _api.post(
      '/leads/$id/recados',
      corpo: {
        if (texto.trim().isNotEmpty) 'texto': texto.trim(),
        'espera_min': ?esperaMin,
      },
    );
    return Recado.deJson(mapa(resposta.data));
  }

  /// `PUT` ou `DELETE /leads/{id}/curtida` (spec 34): curte ou descurte o
  /// lead, para a loja inteira. As duas são idempotentes.
  Future<void> curtir(int id, {required bool curtido}) => curtido
      ? _api.put('/leads/$id/curtida')
      : _api.delete('/leads/$id/curtida');

  /// `PUT /leads/{id}/sucesso` (spec 36): marca ou edita o caso de sucesso.
  Future<CasoSucesso> marcarCaso(
    int id, {
    required String motivo,
    String comentario = '',
  }) async {
    final resposta = await _api.put(
      '/leads/$id/sucesso',
      corpo: {
        'motivo': motivo,
        if (comentario.trim().isNotEmpty) 'comentario': comentario.trim(),
      },
    );
    return CasoSucesso.deJson(mapa(resposta.data));
  }

  /// `DELETE /leads/{id}/sucesso`: desmarca. Idempotente.
  Future<void> desmarcarCaso(int id) => _api.delete('/leads/$id/sucesso');

  /// `GET /leads/{id}/sucesso/exportar` (spec 36, etapa 3): o texto do caso
  /// sem os dados do cliente, anonimizado no backend.
  Future<String> exportarCaso(int id) async =>
      texto((await _api.get('/leads/$id/sucesso/exportar')).data);

  /// `GET /casos-sucesso`: do mais recente para o mais antigo.
  Future<Pagina<ItemCasoSucesso>> casos(
    FiltrosCasos filtros, {
    String? cursor,
    int limite = 30,
  }) async {
    final resposta = await _api.get(
      '/casos-sucesso',
      query: {...filtros.paraQuery(), 'cursor': cursor, 'limit': limite},
    );
    return Pagina.deJson(mapa(resposta.data), ItemCasoSucesso.deJson);
  }

  /// `DELETE /leads/{id}` (admin): exclusão definitiva.
  Future<void> excluir(int id) => _api.delete('/leads/$id');
}
