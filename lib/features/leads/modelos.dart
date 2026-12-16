import '../../core/api/pagina.dart';
import '../../core/formatos.dart';
import '../auditoria/modelos.dart';

class Lead {
  const Lead({
    required this.id,
    required this.vendedorId,
    required this.vendedorNome,
    required this.telefone,
    required this.pushName,
    required this.temperatura,
    required this.ultimaMensagemEm,
    required this.ultimaMensagem,
    required this.aguardandoResposta,
    required this.totalMensagens,
    this.probabilidadeConversao,
    this.pessoal = false,
    this.pessoalOrigem,
    this.curtido = false,
    this.curtidoPorNome,
    this.sucesso = false,
  });

  final int id;
  final int vendedorId;
  final String vendedorNome;
  final String telefone;
  final String pushName;

  /// Da última auditoria: `Quente`, `Morno`, `Frio` ou vazio.
  final String temperatura;
  final DateTime? ultimaMensagemEm;

  /// Prévia que o backend já corta em 120 caracteres.
  final String ultimaMensagem;
  final bool aguardandoResposta;
  final int totalMensagens;
  final int? probabilidadeConversao;

  /// Contato pessoal do vendedor (spec 22): fora das métricas e auditorias, e a
  /// conversa não fica visível.
  final bool pessoal;

  /// `app` ou `etiqueta` (no WhatsApp Business do vendedor); `null` se não for
  /// pessoal.
  final String? pessoalOrigem;

  /// Curtido pelo gerente (spec 34): fica no grupo "Curtidos", no topo da fila
  /// do Painel. A curtida é da loja inteira. Um backend sem a spec 34 não manda
  /// o campo, e o lead fica como não curtido.
  final bool curtido;

  /// Quem curtiu; nulo se não está curtido ou o usuário foi apagado.
  final String? curtidoPorNome;

  /// É caso de sucesso (spec 36): o selo de troféu na lista.
  final bool sucesso;

  /// Só sai tirando a etiqueta no WhatsApp: o app não desmarca.
  bool get pessoalPorEtiqueta => pessoalOrigem == 'etiqueta';

  /// O número é de alguém da equipe da loja (spec 31): só sai tirando o
  /// telefone do perfil dessa pessoa.
  bool get pessoalPorEquipe => pessoalOrigem == 'equipe';

  String get nome => nomeDoCliente(pushName, telefone);

  factory Lead.deJson(Map<String, dynamic> j) => Lead(
    id: inteiro(j['id']) ?? 0,
    vendedorId: inteiro(j['vendedor_id']) ?? 0,
    vendedorNome: texto(j['vendedor_nome']),
    telefone: texto(j['telefone']),
    pushName: texto(j['push_name']),
    temperatura: texto(j['temperatura']),
    ultimaMensagemEm: data(j['ultima_mensagem_em']),
    ultimaMensagem: texto(j['ultima_mensagem']),
    aguardandoResposta: j['aguardando_resposta'] == true,
    totalMensagens: inteiro(j['total_mensagens']) ?? 0,
    probabilidadeConversao: inteiro(j['probabilidade_conversao']),
    pessoal: j['pessoal'] == true,
    pessoalOrigem: j['pessoal_origem'] as String?,
    curtido: j['curtido'] == true,
    curtidoPorNome: j['curtido_por_nome'] as String?,
    // Na lista é booleano; no detalhe, o caso inteiro ou nulo.
    sucesso: j['sucesso'] == true || j['sucesso'] is Map,
  );
}

/// O mesmo cliente negociando com outro vendedor da loja.
class OutroLead {
  const OutroLead({
    required this.id,
    required this.vendedorId,
    required this.vendedorNome,
  });

  final int id;
  final int vendedorId;
  final String vendedorNome;

  factory OutroLead.deJson(Map<String, dynamic> j) => OutroLead(
    id: inteiro(j['id']) ?? 0,
    vendedorId: inteiro(j['vendedor_id']) ?? 0,
    vendedorNome: texto(j['vendedor_nome']),
  );
}

class LeadDetalhe {
  const LeadDetalhe({
    required this.lead,
    required this.outrosLeads,
    this.ultimaAuditoria,
    this.vendedorWhatsapp = '',
    this.esperaUtilMin,
    this.slaRespostaMin = 15,
    this.caso,
    this.casosDisponiveis = false,
  });

  final Lead lead;
  final ResumoAuditoria? ultimaAuditoria;
  final List<OutroLead> outrosLeads;

  /// Recado ao vendedor (spec 31): o número de trabalho dele, só dígitos com
  /// DDI; vazio se o WhatsApp ainda não foi conectado.
  final String vendedorWhatsapp;

  /// Há quantos minutos o cliente espera, em horário comercial; nulo se não
  /// está esperando.
  final int? esperaUtilMin;
  final int slaRespostaMin;

  /// O caso de sucesso do lead (spec 36), ou nulo.
  final CasoSucesso? caso;

  /// O backend já tem os casos de sucesso (spec 36). Sem eles, o app esconde a
  /// marcação, sem erro.
  final bool casosDisponiveis;

  /// O cliente espera além do SLA da loja: o botão do recado fica em destaque.
  bool get esperaAlemDoSla =>
      esperaUtilMin != null && esperaUtilMin! >= slaRespostaMin;

  factory LeadDetalhe.deJson(Map<String, dynamic> j) => LeadDetalhe(
    lead: Lead.deJson(j),
    ultimaAuditoria: j['ultima_auditoria'] is Map
        ? ResumoAuditoria.deJson(mapa(j['ultima_auditoria']))
        : null,
    outrosLeads: listaDeMapas(j['outros_leads_mesmo_contato'])
        .map(OutroLead.deJson)
        .toList(),
    vendedorWhatsapp: texto(j['vendedor_whatsapp']),
    esperaUtilMin: inteiro(j['espera_util_min']),
    slaRespostaMin: inteiro(j['sla_resposta_min']) ?? 15,
    caso: j['sucesso'] is Map ? CasoSucesso.deJson(mapa(j['sucesso'])) : null,
    casosDisponiveis: j.containsKey('sucesso'),
  );
}

class Mensagem {
  const Mensagem({
    required this.id,
    required this.autor,
    required this.tipo,
    required this.conteudo,
    required this.transcricao,
    required this.enviadaEm,
    this.vendedor,
    this.statusTranscricao,
    this.automatica = false,
    this.reageA,
    this.editada = false,
    this.apagada = false,
  });

  final int id;

  /// `lead` ou `vendedor`.
  final String autor;
  final String? vendedor;

  /// `texto`, `audio`, `midia`, `reacao` ou `figurinha` (spec 24).
  final String tipo;

  /// Na reação, o emoji. Vazio na mensagem apagada pelo cliente.
  final String conteudo;

  /// O conteúdo é a transcrição de um áudio.
  final bool transcricao;

  /// Só em áudios: `pendente`, `concluida` ou `falhou`.
  final String? statusTranscricao;
  final DateTime enviadaEm;

  /// Boas-vindas enviada pelo sistema, não pelo vendedor (spec 22).
  final bool automatica;

  /// Só nas reações: id da mensagem reagida; nulo se ela não está no sistema.
  final int? reageA;

  /// O autor editou a mensagem; o texto mostrado é o original.
  final bool editada;

  /// Apagada para todos. Do cliente: sem conteúdo; do vendedor: o texto fica.
  final bool apagada;

  bool get doVendedor => autor == 'vendedor';
  bool get audioPendente => statusTranscricao == 'pendente';
  bool get audioFalhou => statusTranscricao == 'falhou';
  bool get audioTranscrito => tipo == 'audio' && transcricao;
  bool get midiaSemConteudo => tipo == 'midia' && conteudo.isEmpty;
  bool get reacao => tipo == 'reacao';
  bool get figurinha => tipo == 'figurinha';

  factory Mensagem.deJson(Map<String, dynamic> j) => Mensagem(
    id: inteiro(j['id']) ?? 0,
    autor: texto(j['autor']),
    vendedor: j['vendedor'] as String?,
    tipo: texto(j['tipo']),
    conteudo: texto(j['conteudo']),
    transcricao: j['transcricao'] == true,
    statusTranscricao: j['status_transcricao'] as String?,
    enviadaEm: data(j['enviada_em']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    automatica: j['automatica'] == true,
    reageA: inteiro(j['reage_a']),
    editada: j['editada'] == true,
    apagada: j['apagada'] == true,
  );
}

class PaginaMensagens {
  const PaginaMensagens({
    required this.itens,
    this.proximoCursor,
    this.ultimoCursor,
  });

  final List<Mensagem> itens;

  /// Para `?antes=`: carrega as mais antigas. Nulo = início da conversa.
  final String? proximoCursor;

  /// Para `?depois=`: busca só as novas.
  final String? ultimoCursor;

  factory PaginaMensagens.deJson(Map<String, dynamic> j) => PaginaMensagens(
    itens: listaDeMapas(j['itens']).map(Mensagem.deJson).toList(),
    proximoCursor: j['proximo_cursor'] as String?,
    ultimoCursor: j['ultimo_cursor'] as String?,
  );
}

/// Tempos em segundos, contados só no horário comercial da loja.
class MetricasLead {
  const MetricasLead({
    required this.respostas,
    required this.respostasForaSla,
    required this.aguardandoResposta,
    required this.vendedorFezFollowup,
    required this.slaRespostaSeg,
    required this.totalMensagensLead,
    required this.totalMensagensVendedor,
    this.tempoPrimeiraRespostaSeg,
    this.tempoMedioRespostaSeg,
    this.tempoMaxRespostaSeg,
    this.tempoSemRespostaSeg,
  });

  final int? tempoPrimeiraRespostaSeg;
  final int? tempoMedioRespostaSeg;
  final int? tempoMaxRespostaSeg;
  final int respostas;
  final int respostasForaSla;
  final bool aguardandoResposta;
  final int? tempoSemRespostaSeg;
  final int totalMensagensLead;
  final int totalMensagensVendedor;
  final bool vendedorFezFollowup;
  final int slaRespostaSeg;

  factory MetricasLead.deJson(Map<String, dynamic> j) => MetricasLead(
    tempoPrimeiraRespostaSeg: inteiro(j['tempo_primeira_resposta_seg']),
    tempoMedioRespostaSeg: inteiro(j['tempo_medio_resposta_seg']),
    tempoMaxRespostaSeg: inteiro(j['tempo_max_resposta_seg']),
    respostas: inteiro(j['respostas']) ?? 0,
    respostasForaSla: inteiro(j['respostas_fora_sla']) ?? 0,
    aguardandoResposta: j['aguardando_resposta'] == true,
    tempoSemRespostaSeg: inteiro(j['tempo_sem_resposta_seg']),
    totalMensagensLead: inteiro(j['total_mensagens_lead']) ?? 0,
    totalMensagensVendedor: inteiro(j['total_mensagens_vendedor']) ?? 0,
    vendedorFezFollowup: j['vendedor_fez_followup'] == true,
    slaRespostaSeg: inteiro(j['sla_resposta_seg']) ?? 0,
  );
}

/// Filtros da lista de leads. Ficam na URL (`/leads?temperatura=Quente&q=...`).
class FiltrosLeads {
  const FiltrosLeads({
    this.q = '',
    this.vendedorId,
    this.temperatura = '',
    this.desde = '',
    this.ate = '',
    this.aguardandoResposta = false,
    this.haMaisDe = '',
    this.pessoais = false,
    this.curtidos = false,
    this.sucesso = false,
  });

  final String q;
  final int? vendedorId;

  /// `Quente`, `Morno`, `Frio` ou `sem_auditoria`.
  final String temperatura;
  final String desde;
  final String ate;
  final bool aguardandoResposta;

  /// `30m`, `2h` ou `1d`: sem resposta há mais que isso (tempo corrido).
  final String haMaisDe;

  /// Só os contatos pessoais do vendedor (spec 22), para desmarcar.
  final bool pessoais;

  /// Só os leads curtidos pelo gerente (spec 34).
  final bool curtidos;

  /// Só os casos de sucesso (spec 37).
  final bool sucesso;

  factory FiltrosLeads.daUrl(Map<String, String> q) => FiltrosLeads(
    q: q['q'] ?? '',
    vendedorId: int.tryParse(q['vendedor_id'] ?? ''),
    temperatura: q['temperatura'] ?? '',
    desde: q['desde'] ?? '',
    ate: q['ate'] ?? '',
    aguardandoResposta: q['aguardando_resposta'] == 'true',
    haMaisDe: q['ha_mais_de'] ?? '',
    pessoais: q['pessoais'] == 'true',
    curtidos: q['curtidos'] == 'true',
    sucesso: q['sucesso'] == 'true',
  );

  /// Parâmetros para a URL do app e para `GET /leads`.
  Map<String, String> paraQuery() => {
    if (q.isNotEmpty) 'q': q,
    if (vendedorId != null) 'vendedor_id': '$vendedorId',
    if (temperatura.isNotEmpty) 'temperatura': temperatura,
    if (desde.isNotEmpty) 'desde': desde,
    if (ate.isNotEmpty) 'ate': ate,
    if (aguardandoResposta) 'aguardando_resposta': 'true',
    if (haMaisDe.isNotEmpty) 'ha_mais_de': haMaisDe,
    if (pessoais) 'pessoais': 'true',
    if (curtidos) 'curtidos': 'true',
    if (sucesso) 'sucesso': 'true',
  };

  String paraRota() =>
      Uri(path: '/leads', queryParameters: _ouNulo(paraQuery())).toString();

  static Map<String, String>? _ouNulo(Map<String, String> m) =>
      m.isEmpty ? null : m;

  bool get vazio => paraQuery().isEmpty;

  /// Quantos filtros além da busca e dos atalhos estão ligados.
  int get avancados =>
      (vendedorId != null ? 1 : 0) +
      (desde.isNotEmpty || ate.isNotEmpty ? 1 : 0) +
      (temperatura.isNotEmpty && temperatura != 'sem_auditoria' ? 1 : 0) +
      (haMaisDe.isNotEmpty && haMaisDe != '2h' ? 1 : 0);

  FiltrosLeads comBusca(String busca) => FiltrosLeads(
    q: busca,
    vendedorId: vendedorId,
    temperatura: temperatura,
    desde: desde,
    ate: ate,
    aguardandoResposta: aguardandoResposta,
    haMaisDe: haMaisDe,
    pessoais: pessoais,
    curtidos: curtidos,
    sucesso: sucesso,
  );

  @override
  bool operator ==(Object other) =>
      other is FiltrosLeads &&
      other.q == q &&
      other.vendedorId == vendedorId &&
      other.temperatura == temperatura &&
      other.desde == desde &&
      other.ate == ate &&
      other.aguardandoResposta == aguardandoResposta &&
      other.haMaisDe == haMaisDe &&
      other.pessoais == pessoais &&
      other.curtidos == curtidos &&
      other.sucesso == sucesso;

  @override
  int get hashCode => Object.hash(
    q,
    vendedorId,
    temperatura,
    desde,
    ate,
    aguardandoResposta,
    haMaisDe,
    pessoais,
    curtidos,
    sucesso,
  );
}

/// O gerente abriu o WhatsApp com um recado ao vendedor sobre o cliente
/// (spec 31, etapa 3). O app não sabe se a mensagem foi enviada de fato.
class Recado {
  const Recado({
    required this.id,
    required this.usuarioNome,
    required this.vendedorNome,
    required this.criadoEm,
    this.textoDigitado,
    this.esperaMin,
  });

  final int id;
  final String usuarioNome;
  final String vendedorNome;
  final DateTime criadoEm;

  /// O recado digitado; nulo sem recado.
  final String? textoDigitado;

  /// Espera do cliente no momento, em horário comercial.
  final int? esperaMin;

  factory Recado.deJson(Map<String, dynamic> j) => Recado(
    id: inteiro(j['id']) ?? 0,
    usuarioNome: texto(j['usuario_nome']),
    vendedorNome: texto(j['vendedor_nome']),
    criadoEm: data(j['criado_em']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    textoDigitado: (j['texto'] as String?)?.trim().isEmpty ?? true
        ? null
        : (j['texto'] as String).trim(),
    esperaMin: inteiro(j['espera_min']),
  );
}

// ==================================================================
// Casos de sucesso (spec 36)
// ==================================================================

/// Os motivos de um caso de sucesso, na ordem dos chips.
const motivosCaso = {
  'venda': 'Venda fechada',
  'negociacao': 'Ótima negociação',
  'atendimento': 'Ótimo atendimento',
  'outro': 'Outro',
};

String rotuloMotivo(String motivo) => motivosCaso[motivo] ?? 'Outro';

const maxComentarioCaso = 1000;

/// Uma conversa marcada como caso de sucesso. É da loja, uma por lead.
class CasoSucesso {
  const CasoSucesso({
    required this.id,
    required this.leadId,
    required this.motivo,
    required this.marcadoEm,
    this.comentario,
    this.marcadoPorNome,
    this.vendedorId,
  });

  final int id;
  final int leadId;

  /// `venda`, `negociacao`, `atendimento` ou `outro`.
  final String motivo;
  final String? comentario;

  /// Nulo se o usuário foi apagado.
  final String? marcadoPorNome;

  /// Onde fica o marcador na conversa.
  final DateTime marcadoEm;
  final int? vendedorId;

  factory CasoSucesso.deJson(Map<String, dynamic> j) => CasoSucesso(
    id: inteiro(j['id']) ?? 0,
    leadId: inteiro(j['lead_id']) ?? 0,
    motivo: texto(j['motivo']),
    comentario: (j['comentario'] as String?)?.trim().isEmpty ?? true
        ? null
        : (j['comentario'] as String).trim(),
    marcadoPorNome: j['marcado_por_nome'] as String?,
    marcadoEm: data(j['marcado_em']) ?? DateTime.fromMillisecondsSinceEpoch(0),
    vendedorId: inteiro(j['vendedor_id']),
  );
}

/// Um cartão da tela "Casos de sucesso".
class ItemCasoSucesso {
  const ItemCasoSucesso({
    required this.caso,
    required this.leadId,
    required this.clienteNome,
    required this.vendedorId,
    required this.vendedorNome,
    this.notaAuditoria,
    this.disponivelAte,
  });

  final CasoSucesso caso;
  final int leadId;
  final String clienteNome;
  final int vendedorId;
  final String vendedorNome;
  final double? notaAuditoria;

  /// Quando as primeiras mensagens começam a sumir pela retenção da loja;
  /// nulo com a retenção desligada.
  final DateTime? disponivelAte;

  factory ItemCasoSucesso.deJson(Map<String, dynamic> j) {
    final lead = mapa(j['lead']);
    final ate = texto(j['disponivel_ate']);
    return ItemCasoSucesso(
      caso: CasoSucesso.deJson(j),
      leadId: inteiro(lead['id']) ?? inteiro(j['lead_id']) ?? 0,
      clienteNome: nomeDoCliente(texto(lead['nome']), texto(lead['telefone'])),
      vendedorId: inteiro(lead['vendedor_id']) ?? 0,
      vendedorNome: texto(lead['vendedor_nome']),
      notaAuditoria: decimal(j['nota_auditoria']),
      // Uma data (AAAA-MM-DD) no fuso da loja.
      disponivelAte: ate.isEmpty ? null : DateTime.tryParse(ate),
    );
  }
}

/// Filtros da tela "Casos de sucesso", na URL.
class FiltrosCasos {
  const FiltrosCasos({this.vendedorId, this.motivo = ''});

  final int? vendedorId;
  final String motivo;

  factory FiltrosCasos.daUrl(Map<String, String> q) => FiltrosCasos(
    vendedorId: int.tryParse(q['vendedor_id'] ?? ''),
    motivo: motivosCaso.containsKey(q['motivo']) ? q['motivo']! : '',
  );

  Map<String, String> paraQuery() => {
    if (vendedorId != null) 'vendedor_id': '$vendedorId',
    if (motivo.isNotEmpty) 'motivo': motivo,
  };

  String paraRota() => Uri(
    path: '/casos-sucesso',
    queryParameters: paraQuery().isEmpty ? null : paraQuery(),
  ).toString();

  @override
  bool operator ==(Object other) =>
      other is FiltrosCasos &&
      other.vendedorId == vendedorId &&
      other.motivo == motivo;

  @override
  int get hashCode => Object.hash(vendedorId, motivo);
}
