import '../../core/api/pagina.dart';

// O ValorFipe tem um campo `texto`, que esconde a função de mesmo nome.
String _texto(dynamic v) => texto(v);

/// Opção de uma lista da FIPE: marca, versão ("modelo" na FIPE) ou ano. O
/// código do ano é `ano-combustível` (`2020-1`).
class ItemFipe {
  const ItemFipe(this.codigo, this.nome);

  final String codigo;
  final String nome;

  factory ItemFipe.deJson(Map<String, dynamic> json) =>
      ItemFipe(texto(json['codigo']), texto(json['nome']));

  static ItemFipe? talvez(dynamic v) =>
      v is Map ? ItemFipe.deJson(mapa(v)) : null;

  @override
  bool operator ==(Object other) => other is ItemFipe && other.codigo == codigo;

  @override
  int get hashCode => codigo.hashCode;
}

/// Os tipos da FIPE, na ordem da pergunta "Carro, moto ou caminhão?".
const tiposFipe = [
  ItemFipe('carros', 'Carro'),
  ItemFipe('motos', 'Moto'),
  ItemFipe('caminhoes', 'Caminhão'),
];

String nomeDoTipo(String codigo) => tiposFipe
    .firstWhere(
      (t) => t.codigo == codigo,
      orElse: () => ItemFipe(codigo, codigo),
    )
    .nome;

/// Itens que o painel pergunta, na ordem da spec 25 (requisito 5).
enum PassoFipe {
  tipo,
  marca,
  versao,
  ano;

  static PassoFipe? deTexto(dynamic v) => switch (v) {
    'tipo' => tipo,
    'marca' => marca,
    'versao' => versao,
    'ano' => ano,
    _ => null,
  };
}

/// Valor final (`/fipe/valor` ou `valor` de `/leads/{id}/fipe`).
class ValorFipe {
  const ValorFipe({
    required this.centavos,
    required this.texto,
    required this.codigoFipe,
    required this.marca,
    required this.modelo,
    required this.anoModelo,
    required this.combustivel,
    required this.mesReferencia,
    required this.desatualizado,
  });

  final int centavos;
  final String texto;
  final String codigoFipe;
  final String marca;
  final String modelo;
  final int? anoModelo;
  final String combustivel;
  final String mesReferencia;

  /// A fonte não respondeu e o valor veio do cache vencido.
  final bool desatualizado;

  /// A FIPE usa o ano 32000 para zero km.
  bool get zeroKm => anoModelo == 32000;

  factory ValorFipe.deJson(Map<String, dynamic> json) => ValorFipe(
    centavos: inteiro(json['centavos']) ?? 0,
    texto: _texto(json['texto']),
    codigoFipe: _texto(json['codigo_fipe']),
    marca: _texto(json['marca']),
    modelo: _texto(json['modelo']),
    anoModelo: inteiro(json['ano_modelo']),
    combustivel: _texto(json['combustivel']),
    mesReferencia: _texto(json['mes_referencia']),
    desatualizado: json['desatualizado'] == true,
  );
}

/// Resposta de `GET /leads/{id}/fipe`.
class ResolucaoFipe {
  const ResolucaoFipe({
    required this.situacao,
    required this.dica,
    required this.tipo,
    required this.marca,
    required this.versao,
    required this.ano,
    required this.anoModelo,
    required this.combustivel,
    required this.falta,
    required this.candidatos,
    required this.valor,
  });

  /// `completo`, `incompleto` ou `sem_dados`.
  final String situacao;

  /// O veículo em texto livre da auditoria ("Civic 2020", "SUV até 100 mil").
  final String dica;

  final String? tipo;
  final ItemFipe? marca;
  final ItemFipe? versao;
  final ItemFipe? ano;

  /// O ano e o combustível ditos na conversa, antes de virar código.
  final int? anoModelo;
  final String? combustivel;

  final PassoFipe? falta;
  final List<ItemFipe> candidatos;
  final ValorFipe? valor;

  bool get completo => situacao == 'completo' && valor != null;
  bool get semDados => situacao == 'sem_dados';

  factory ResolucaoFipe.deJson(Map<String, dynamic> json) {
    final c = mapa(json['conhecido']);
    final tipo = texto(c['tipo']);
    final comb = texto(c['combustivel']);
    return ResolucaoFipe(
      situacao: texto(json['situacao']),
      dica: texto(json['dica']),
      tipo: tipo.isEmpty ? null : tipo,
      marca: ItemFipe.talvez(c['marca']),
      versao: ItemFipe.talvez(c['versao']),
      ano: ItemFipe.talvez(c['ano']),
      anoModelo: inteiro(c['ano_modelo']),
      combustivel: comb.isEmpty ? null : comb,
      falta: PassoFipe.deTexto(json['falta']),
      candidatos: listaDeMapas(json['candidatos'])
          .map(ItemFipe.deJson)
          .toList(),
      valor: json['valor'] is Map
          ? ValorFipe.deJson(mapa(json['valor']))
          : null,
    );
  }
}
