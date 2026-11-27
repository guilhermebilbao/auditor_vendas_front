import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/erros.dart';
import '../../widgets/estados.dart';
import 'fipe_repo.dart';
import 'modelos.dart';

/// Abre a consulta FIPE do lead num painel inferior (spec 25, etapa 2).
Future<void> abrirPainelFipe(
  BuildContext context, {
  required FipeRepo repo,
  required int leadId,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (context) => FractionallySizedBox(
    heightFactor: 0.85,
    child: PainelFipe(repo: repo, leadId: leadId),
  ),
);

/// Consulta FIPE na tela do lead. Começa pelo veículo da última auditoria e
/// pergunta só o que falta. "Trocar" e "Consultar outro veículo" passam ao
/// modo manual, em que a auditoria não preenche mais nada: senão, o item
/// trocado voltaria preenchido com o valor da conversa.
///
/// O painel não envia nada ao WhatsApp (spec 25, decisão 1).
class PainelFipe extends StatefulWidget {
  const PainelFipe({super.key, required this.repo, required this.leadId});

  final FipeRepo repo;
  final int leadId;

  @override
  State<PainelFipe> createState() => _PainelFipeState();
}

class _PainelFipeState extends State<PainelFipe> {
  bool _pelaAuditoria = true;
  String? _tipo;
  ItemFipe? _marca;
  ItemFipe? _versao;
  ItemFipe? _ano;

  // O que a conversa disse, só para mostrar.
  String _dica = '';
  bool _semDados = false;
  int? _anoConversa;
  String? _combustivelConversa;

  bool _carregando = true;
  Object? _erro;
  ValorFipe? _valor;
  PassoFipe? _pergunta;
  List<ItemFipe> _opcoes = const [];

  // Descarta respostas de consultas que o usuário já abandonou.
  int _geracao = 0;

  @override
  void initState() {
    super.initState();
    _carregar();
  }

  Future<void> _carregar() async {
    final geracao = ++_geracao;
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      if (_pelaAuditoria) {
        await _pelaConversa();
      } else {
        await _manual();
      }
    } catch (e) {
      if (geracao == _geracao && mounted) setState(() => _erro = e);
    } finally {
      if (geracao == _geracao && mounted) setState(() => _carregando = false);
    }
  }

  Future<void> _pelaConversa() async {
    final geracao = _geracao;
    final r = await widget.repo.resolver(
      widget.leadId,
      tipo: _tipo,
      marca: _marca?.codigo,
      modelo: _versao?.codigo,
      ano: _ano?.codigo,
    );
    if (geracao != _geracao || !mounted) return;
    setState(() {
      _tipo = r.tipo;
      _marca = r.marca;
      _versao = r.versao;
      _ano = r.ano;
      _dica = r.dica;
      _semDados = r.semDados;
      _anoConversa = r.anoModelo;
      _combustivelConversa = r.combustivel;
      if (r.completo) {
        _valor = r.valor;
        _pergunta = null;
        _opcoes = const [];
      } else {
        _valor = null;
        _pergunta = r.falta ?? PassoFipe.tipo;
        _opcoes = r.falta == PassoFipe.tipo && r.candidatos.isEmpty
            ? tiposFipe
            : r.candidatos;
      }
    });
  }

  Future<void> _manual() async {
    final geracao = _geracao;
    final repo = widget.repo;
    PassoFipe? pergunta;
    var opcoes = const <ItemFipe>[];
    ValorFipe? valor;
    final tipo = _tipo, marca = _marca, versao = _versao, ano = _ano;
    if (tipo == null) {
      pergunta = PassoFipe.tipo;
      opcoes = tiposFipe;
    } else if (marca == null) {
      pergunta = PassoFipe.marca;
      opcoes = await repo.marcas(tipo);
    } else if (versao == null) {
      pergunta = PassoFipe.versao;
      opcoes = await repo.modelos(tipo, marca.codigo);
    } else if (ano == null) {
      pergunta = PassoFipe.ano;
      opcoes = await repo.anos(tipo, marca.codigo, versao.codigo);
    } else {
      valor = await repo.valor(tipo, marca.codigo, versao.codigo, ano.codigo);
    }
    if (geracao != _geracao || !mounted) return;
    setState(() {
      _pergunta = pergunta;
      _opcoes = opcoes;
      _valor = valor;
    });
  }

  void _escolher(ItemFipe item) {
    switch (_pergunta) {
      case PassoFipe.tipo:
        _tipo = item.codigo;
      case PassoFipe.marca:
        _marca = item;
      case PassoFipe.versao:
        _versao = item;
      case PassoFipe.ano:
        _ano = item;
      case null:
        return;
    }
    _carregar();
  }

  /// Volta a perguntar [passo] e esquece os itens depois dele.
  void _trocar(PassoFipe passo) {
    _pelaAuditoria = false;
    _valor = null;
    if (passo.index <= PassoFipe.tipo.index) _tipo = null;
    if (passo.index <= PassoFipe.marca.index) _marca = null;
    if (passo.index <= PassoFipe.versao.index) _versao = null;
    _ano = null;
    _carregar();
  }

  void _outroVeiculo() => _trocar(PassoFipe.tipo);

  void _recomecar() {
    _pelaAuditoria = true;
    _tipo = _marca = _versao = _ano = null;
    _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
          child: Row(
            children: [
              Expanded(
                child: Text('Consulta FIPE', style: tema.textTheme.titleLarge),
              ),
              IconButton(
                tooltip: 'Fechar',
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.maybePop(context),
              ),
            ],
          ),
        ),
        if (_dica.isNotEmpty) _Dica(_dica, destaque: _semDados),
        ..._linhasConhecidas(),
        if (_pelaAuditoria && _ano == null) ..._anoDaConversa(tema),
        const Divider(height: 16),
        Expanded(child: _corpo()),
      ],
    );
  }

  List<Widget> _linhasConhecidas() {
    Widget linha(String rotulo, String valor, PassoFipe passo) => _Linha(
      rotulo: rotulo,
      valor: valor,
      aoTrocar: _carregando ? null : () => _trocar(passo),
    );
    return [
      if (_tipo != null) linha('Tipo', nomeDoTipo(_tipo!), PassoFipe.tipo),
      if (_marca != null) linha('Marca', _marca!.nome, PassoFipe.marca),
      if (_versao != null) linha('Versão', _versao!.nome, PassoFipe.versao),
      if (_ano != null) linha('Ano', _ano!.nome, PassoFipe.ano),
    ];
  }

  List<Widget> _anoDaConversa(ThemeData tema) {
    final partes = [
      if (_anoConversa != null) '$_anoConversa',
      ?_combustivelConversa,
    ];
    if (partes.isEmpty) return const [];
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 0),
        child: Text(
          'Ano na conversa: ${partes.join(', ')}',
          style: tema.textTheme.bodySmall,
        ),
      ),
    ];
  }

  Widget _corpo() {
    if (_carregando) return const Carregando(linhas: 4);
    final erro = _erro;
    if (erro != null) {
      final repetir = podeTentarDeNovo(erro);
      return Vazio(
        mensagemDoErro(erro),
        icone: Icons.error_outline,
        acao: repetir ? 'Tentar de novo' : 'Recomeçar',
        aoAgir: repetir ? _carregar : _recomecar,
      );
    }
    final valor = _valor;
    if (valor != null) {
      return _Resultado(valor, aoConsultarOutro: _outroVeiculo);
    }
    final pergunta = _pergunta;
    if (pergunta == null) return const SizedBox.shrink();
    return _Pergunta(
      key: ValueKey('$pergunta-${_opcoes.length}'),
      passo: pergunta,
      opcoes: _opcoes,
      aoEscolher: _escolher,
      aoRecomecar: _outroVeiculo,
    );
  }
}

class _Dica extends StatelessWidget {
  const _Dica(this.dica, {required this.destaque});

  final String dica;
  final bool destaque;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cores = tema.colorScheme;
    final textoDica = Text(
      'Na conversa: $dica',
      style: destaque
          ? tema.textTheme.bodyLarge?.copyWith(
              color: cores.onSecondaryContainer,
            )
          : tema.textTheme.bodySmall,
    );
    if (!destaque) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: textoDica,
      );
    }
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cores.secondaryContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: textoDica,
    );
  }
}

class _Linha extends StatelessWidget {
  const _Linha({required this.rotulo, required this.valor, this.aoTrocar});

  final String rotulo;
  final String valor;
  final VoidCallback? aoTrocar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 4),
      child: Row(
        children: [
          SizedBox(
            width: 56,
            child: Text(rotulo, style: tema.textTheme.bodySmall),
          ),
          Expanded(child: Text(valor, style: tema.textTheme.bodyMedium)),
          TextButton(onPressed: aoTrocar, child: const Text('Trocar')),
        ],
      ),
    );
  }
}

/// Lista do item que falta, com busca quando é longa.
class _Pergunta extends StatefulWidget {
  const _Pergunta({
    super.key,
    required this.passo,
    required this.opcoes,
    required this.aoEscolher,
    required this.aoRecomecar,
  });

  final PassoFipe passo;
  final List<ItemFipe> opcoes;
  final ValueChanged<ItemFipe> aoEscolher;
  final VoidCallback aoRecomecar;

  @override
  State<_Pergunta> createState() => _PerguntaState();
}

class _PerguntaState extends State<_Pergunta> {
  String _busca = '';

  static const _minimoParaBusca = 8;

  String get _titulo => switch (widget.passo) {
    PassoFipe.tipo => 'Carro, moto ou caminhão?',
    PassoFipe.marca => 'Qual a marca?',
    PassoFipe.versao => 'Qual a versão?',
    PassoFipe.ano => 'Qual o ano e o combustível?',
  };

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    if (widget.opcoes.isEmpty) {
      return Vazio(
        'Nenhuma opção encontrada na tabela FIPE.',
        icone: Icons.search_off,
        acao: 'Consultar outro veículo',
        aoAgir: widget.aoRecomecar,
      );
    }
    final termos = semAcentos(_busca).split(' ').where((t) => t.isNotEmpty);
    final filtradas = widget.opcoes.where((o) {
      final nome = semAcentos(o.nome);
      return termos.every(nome.contains);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(_titulo, style: tema.textTheme.titleMedium),
        ),
        if (widget.opcoes.length >= _minimoParaBusca)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search),
                hintText: 'Buscar',
                isDense: true,
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _busca = v),
            ),
          ),
        Expanded(
          child: filtradas.isEmpty
              ? const Vazio(
                  'Nada encontrado com essa busca.',
                  icone: Icons.search_off,
                )
              : ListView.builder(
                  itemCount: filtradas.length,
                  itemBuilder: (context, i) => ListTile(
                    title: Text(filtradas[i].nome),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => widget.aoEscolher(filtradas[i]),
                  ),
                ),
        ),
      ],
    );
  }
}

class _Resultado extends StatelessWidget {
  const _Resultado(this.valor, {required this.aoConsultarOutro});

  final ValorFipe valor;
  final VoidCallback aoConsultarOutro;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cores = tema.colorScheme;
    final ano = valor.zeroKm ? 'Zero km' : '${valor.anoModelo ?? '—'}';
    final preco = valor.texto.isNotEmpty
        ? valor.texto
        : NumberFormat.currency(
            locale: 'pt_BR',
            symbol: 'R\$',
          ).format(valor.centavos / 100);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      children: [
        if (valor.desatualizado)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: cores.errorContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Valor da última consulta; a FIPE não respondeu agora.',
              style: TextStyle(color: cores.onErrorContainer),
            ),
          ),
        SelectableText(
          preco,
          style: tema.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: cores.primary,
          ),
        ),
        const SizedBox(height: 8),
        SelectableText(
          '${valor.marca} ${valor.modelo}'.trim(),
          style: tema.textTheme.titleSmall,
        ),
        const SizedBox(height: 4),
        SelectableText(
          [
            ano,
            if (valor.combustivel.isNotEmpty) valor.combustivel,
          ].join(' · '),
          style: tema.textTheme.bodyMedium,
        ),
        if (valor.codigoFipe.isNotEmpty) ...[
          const SizedBox(height: 4),
          SelectableText(
            'Código FIPE ${valor.codigoFipe}',
            style: tema.textTheme.bodySmall,
          ),
        ],
        if (valor.mesReferencia.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            'Tabela FIPE de ${valor.mesReferencia}',
            style: tema.textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: 24),
        OutlinedButton.icon(
          onPressed: aoConsultarOutro,
          icon: const Icon(Icons.search),
          label: const Text('Consultar outro veículo'),
        ),
      ],
    );
  }
}

/// Minúsculas e sem acentos, para a busca nas listas.
String semAcentos(String s) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const para = 'aaaaaeeeeiiiiooooouuuucn';
  final b = StringBuffer();
  for (final c in s.toLowerCase().split('')) {
    final i = de.indexOf(c);
    b.write(i < 0 ? c : para[i]);
  }
  return b.toString().trim();
}
