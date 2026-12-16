import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/tema.dart';
import '../../core/ciclo.dart';
import '../../core/compartilhar_arquivo.dart';
import '../../core/formatos.dart';
import '../../core/sessao/sessao.dart';
import '../../widgets/estados.dart';
import '../../widgets/navegacao.dart';
import '../../widgets/selos.dart';
import '../auditoria/painel_auditorias.dart';
import '../conversa/conversa_controller.dart';
import '../conversa/conversa_view.dart';
import '../fipe/fipe_repo.dart';
import '../fipe/painel_fipe.dart';
import 'caso_sucesso.dart';
import 'curtida.dart';
import 'leads_repo.dart';
import 'modelos.dart';
import 'recado.dart';

/// Lead: conversa, métricas e auditorias (F03 e F04). No celular, em abas; no
/// desktop, a conversa à esquerda e o painel à direita.
class LeadTela extends ConsumerStatefulWidget {
  const LeadTela({super.key, required this.id});

  final int id;

  @override
  ConsumerState<LeadTela> createState() => _LeadTelaState();
}

class _LeadTelaState extends ConsumerState<LeadTela> {
  // A conversa vive aqui, acima das abas: trocar de aba não reabre a conversa
  // (cada abertura é registrada como leitura no backend). Criada no initState:
  // preguiçosa, ela nasceria no dispose quando a conversa nunca abriu (contato
  // pessoal, detalhe com erro) e o `ref` lá já não pode ser usado.
  late final ConversaController _conversa;
  bool _semConexao = false;

  bool _visivel() => mounted && rotaNoTopo(context, '/leads/${widget.id}');

  void _aoMudarFalha(bool falhando) {
    if (mounted) setState(() => _semConexao = falhando);
  }

  late final _novas = Ciclo(
    intervalo: const Duration(seconds: 5),
    tarefa: () async {
      // Mensagem nova muda o cabeçalho ("Sem resposta") e as métricas.
      if (await _conversa.buscarNovas() && mounted) {
        ref.invalidate(leadProvider(widget.id));
        ref.invalidate(metricasLeadProvider(widget.id));
      }
    },
    ativo: _visivel,
    aoMudarFalha: _aoMudarFalha,
  );
  late final _pendentes = Ciclo(
    intervalo: const Duration(seconds: 10),
    tarefa: _conversa.atualizarPendentes,
    ativo: _visivel,
  );

  // A conversa só abre depois do detalhe, e nunca num contato pessoal: o backend
  // responde LEAD_PESSOAL e a conversa não deve ser lida (spec 22).
  bool _conversaAberta = false;

  void _sincronizarConversa(bool pessoal) {
    if (pessoal == !_conversaAberta) return;
    if (pessoal) {
      _novas.parar();
      _pendentes.parar();
    } else {
      _conversa.abrir();
      _novas.iniciar();
      _pendentes.iniciar();
    }
    _conversaAberta = !pessoal;
  }

  Future<void> _marcarPessoal(Lead lead, {required bool pessoal}) async {
    if (pessoal) {
      final confirmou = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Marcar como contato pessoal?'),
          content: Text(
            '${lead.nome} sai da lista de leads, das métricas e das '
            'auditorias, não recebe a boas-vindas automática, e as próximas '
            'mensagens deste contato não serão guardadas.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Marcar como pessoal'),
            ),
          ],
        ),
      );
      if (confirmou != true || !mounted) return;
    }
    final ok = await executarAcao(
      context,
      () => ref
          .read(leadsRepoProvider)
          .marcarPessoal(widget.id, pessoal: pessoal),
      sucesso: pessoal
          ? 'Marcado como contato pessoal.'
          : 'Contato de volta à lista de leads.',
    );
    if (!ok || !mounted) return;
    // A lista de onde o lead veio não deve mais mostrá-lo.
    context.canPop() ? context.pop('pessoal') : context.go('/leads');
  }

  /// Marca ou edita o caso de sucesso (spec 36).
  Future<void> _marcarCaso(LeadDetalhe detalhe) async {
    final caso = await abrirFolhaCaso(
      context,
      leadId: widget.id,
      atual: detalhe.caso,
    );
    if (caso == null || !mounted) return;
    ref.invalidate(leadProvider(widget.id));
    snack(
      context,
      detalhe.caso == null
          ? 'Marcado como caso de sucesso.'
          : 'Caso de sucesso atualizado.',
    );
  }

  Future<void> _desmarcarCaso() async {
    final ok = await confirmar(
      context,
      titulo: 'Desmarcar caso de sucesso?',
      mensagem:
          'A conversa sai da tela "Casos de sucesso". O motivo e o '
          'comentário serão apagados.',
      acao: 'Desmarcar',
    );
    if (!ok || !mounted) return;
    final feito = await executarAcao(
      context,
      () => ref.read(leadsRepoProvider).desmarcarCaso(widget.id),
      sucesso: 'Caso de sucesso desmarcado.',
    );
    if (feito && mounted) ref.invalidate(leadProvider(widget.id));
  }

  @override
  void initState() {
    super.initState();
    _conversa = ConversaController(ref.read(leadsRepoProvider), widget.id);
  }

  @override
  void dispose() {
    _novas.parar();
    _pendentes.parar();
    _conversa.dispose();
    super.dispose();
  }

  Future<void> _exportar() async {
    await executarAcao(context, () async {
      final json = await ref.read(leadsRepoProvider).exportar(widget.id);
      await compartilharArquivo(
        nome: 'lead-${widget.id}.json',
        conteudo: json,
        tipo: 'application/json',
        assunto: 'Dados do cliente (lead ${widget.id})',
      );
    });
  }

  Future<void> _excluir(LeadDetalhe detalhe) async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => _DialogoExcluir(detalhe),
    );
    if (confirmou != true || !mounted) return;
    final ok = await executarAcao(
      context,
      () => ref.read(leadsRepoProvider).excluir(widget.id),
      sucesso: 'Dados do cliente excluídos.',
    );
    if (!ok || !mounted) return;
    context.canPop() ? context.pop('excluido') : context.go('/leads');
  }

  @override
  Widget build(BuildContext context) {
    final valor = ref.watch(leadProvider(widget.id));
    final detalhe = valor.value;
    final admin = ref.watch(sessaoProvider.select((s) => s.admin));

    if (detalhe == null) {
      return Scaffold(
        appBar: AppBar(leading: const BotaoVoltar(destino: '/leads')),
        body: valor.hasError
            ? ErroTela(
                valor.error!,
                aoTentarDeNovo: () => ref.invalidate(leadProvider(widget.id)),
              )
            : const Carregando(),
      );
    }

    final lead = detalhe.lead;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _sincronizarConversa(lead.pessoal);
    });
    final menu = PopupMenuButton<String>(
      tooltip: 'Mais opções',
      onSelected: (acao) => switch (acao) {
        'pessoal' => _marcarPessoal(lead, pessoal: !lead.pessoal),
        'caso' => _marcarCaso(detalhe),
        'desmarcar_caso' => _desmarcarCaso(),
        'compartilhar_caso' => compartilharCaso(
          context,
          ref,
          leadId: widget.id,
          vendedorNome: lead.vendedorNome,
          marcadoEm: detalhe.caso!.marcadoEm,
        ),
        'exportar' => _exportar(),
        _ => _excluir(detalhe),
      },
      itemBuilder: (context) => [
        // Caso de sucesso (spec 36): some em contato pessoal e num backend
        // sem a spec.
        if (detalhe.casosDisponiveis && !lead.pessoal) ...[
          PopupMenuItem(
            value: 'caso',
            child: Text(
              detalhe.caso == null
                  ? 'Marcar como caso de sucesso'
                  : 'Editar caso de sucesso',
            ),
          ),
          if (detalhe.caso != null) ...const [
            PopupMenuItem(
              value: 'compartilhar_caso',
              child: Text('Compartilhar sem dados do cliente'),
            ),
            PopupMenuItem(
              value: 'desmarcar_caso',
              child: Text('Desmarcar caso de sucesso'),
            ),
          ],
        ],
        if (!lead.pessoalPorEtiqueta && !lead.pessoalPorEquipe)
          PopupMenuItem(
            value: 'pessoal',
            child: Text(
              lead.pessoal
                  ? 'Desmarcar contato pessoal'
                  : 'Marcar como contato pessoal',
            ),
          ),
        // LGPD: exportar e excluir são só do admin (F06, itens 22 e 23).
        if (admin) ...const [
          PopupMenuItem(
            value: 'exportar',
            child: Text('Exportar dados do cliente'),
          ),
          PopupMenuItem(
            value: 'excluir',
            child: Text('Excluir dados do cliente'),
          ),
        ],
      ],
    );

    if (lead.pessoal) {
      return Scaffold(
        appBar: AppBar(
          leading: const BotaoVoltar(destino: '/leads'),
          title: Text(lead.nome, overflow: TextOverflow.ellipsis),
          actions: [menu],
        ),
        body: _ContatoPessoal(
          lead,
          aoDesmarcar: () => _marcarPessoal(lead, pessoal: false),
        ),
      );
    }

    final conversa = Column(
      children: [
        AvisoConexao(visivel: _semConexao),
        Expanded(
          child: Consumer(
            builder: (context, ref, _) => ConversaView(
              controle: _conversa,
              // Recados ao vendedor (spec 31): sem eles, a conversa segue.
              recados: ref.watch(recadosProvider(widget.id)).value ?? const [],
              caso: detalhe.caso,
            ),
          ),
        ),
      ],
    );
    final metricas = _PainelMetricas(leadId: widget.id);
    final auditorias = PainelAuditorias(leadId: widget.id);
    final desktop = ehDesktop(context);

    return DefaultTabController(
      length: desktop ? 2 : 3,
      child: Scaffold(
        appBar: AppBar(
          leading: const BotaoVoltar(destino: '/leads'),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(lead.nome, overflow: TextOverflow.ellipsis),
              Text(
                'Vendedor: ${lead.vendedorNome}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          actions: [
            // Curtido: no topo da fila do Painel, para a loja inteira (spec 34).
            BotaoCurtir(lead, tamanho: 24),
            // Recado ao vendedor pelo WhatsApp do gerente (spec 31).
            BotaoRecado(detalhe),
            // Admin e gerente, os papéis que entram no app (spec 25, decisão 2).
            IconButton(
              tooltip: 'Consultar FIPE',
              icon: const Icon(Icons.request_quote_outlined),
              onPressed: () => abrirPainelFipe(
                context,
                repo: ref.read(fipeRepoProvider),
                leadId: widget.id,
              ),
            ),
            menu,
          ],
          bottom: desktop
              ? null
              : const TabBar(
                  tabs: [
                    Tab(text: 'Conversa'),
                    Tab(text: 'Métricas'),
                    Tab(text: 'Auditorias'),
                  ],
                ),
        ),
        body: Column(
          children: [
            _Cabecalho(detalhe),
            Expanded(
              child: desktop
                  ? Row(
                      children: [
                        Expanded(flex: 3, child: conversa),
                        const VerticalDivider(width: 1),
                        Expanded(
                          flex: 2,
                          child: Column(
                            children: [
                              const TabBar(
                                tabs: [
                                  Tab(text: 'Auditorias'),
                                  Tab(text: 'Métricas'),
                                ],
                              ),
                              Expanded(
                                child: TabBarView(
                                  children: [auditorias, metricas],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : TabBarView(children: [conversa, metricas, auditorias]),
            ),
          ],
        ),
      ),
    );
  }
}

/// Contato pessoal do vendedor (spec 22, etapa 3, item 3): sem conversa,
/// métricas nem auditorias.
class _ContatoPessoal extends StatelessWidget {
  const _ContatoPessoal(this.lead, {required this.aoDesmarcar});

  final Lead lead;
  final VoidCallback aoDesmarcar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(
          Icons.lock_person_outlined,
          size: 48,
          color: tema.colorScheme.outline,
        ),
        const SizedBox(height: 12),
        Text(
          lead.pessoalPorEquipe
              ? 'Contato da equipe da loja'
              : 'Contato pessoal do vendedor',
          textAlign: TextAlign.center,
          style: tema.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(
          'A conversa não fica visível, não entra nas métricas nem nas '
          'auditorias, e as mensagens novas não são guardadas.',
          textAlign: TextAlign.center,
          style: tema.textTheme.bodyMedium,
        ),
        const SizedBox(height: 8),
        Text(
          'Vendedor: ${lead.vendedorNome}',
          textAlign: TextAlign.center,
          style: tema.textTheme.bodySmall,
        ),
        const SizedBox(height: 24),
        if (lead.pessoalPorEquipe)
          Text(
            'Este é o WhatsApp de alguém da equipe da loja, por exemplo um '
            'recado do gerente. Para virar um contato comum, tire o telefone '
            'do perfil dessa pessoa.',
            textAlign: TextAlign.center,
            style: tema.textTheme.bodySmall,
          )
        else if (lead.pessoalPorEtiqueta)
          Text(
            'Marcado como pessoal pela etiqueta no WhatsApp do vendedor. Para '
            'desmarcar, ele precisa tirar a etiqueta lá.',
            textAlign: TextAlign.center,
            style: tema.textTheme.bodySmall,
          )
        else
          Center(
            child: OutlinedButton.icon(
              onPressed: aoDesmarcar,
              icon: const Icon(Icons.undo),
              label: const Text('Desmarcar contato pessoal'),
            ),
          ),
      ],
    );
  }
}

class _Cabecalho extends StatelessWidget {
  const _Cabecalho(this.detalhe);

  final LeadDetalhe detalhe;

  @override
  Widget build(BuildContext context) {
    final lead = detalhe.lead;
    final tema = Theme.of(context);
    final ultima = detalhe.ultimaAuditoria;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (lead.telefone.isNotEmpty)
                Text(
                  formatarTelefone(lead.telefone),
                  style: tema.textTheme.bodySmall,
                ),
              if (detalhe.caso != null) const SeloCaso(),
              SeloTemperatura(lead.temperatura),
              if (lead.probabilidadeConversao != null)
                Selo(
                  '${formatarProbabilidade(lead.probabilidadeConversao)} '
                  'de conversão',
                  cor: tema.colorScheme.primary,
                ),
              if (ultima != null)
                Selo(
                  ultima.notaGeral == null
                      ? 'sem nota'
                      : 'nota ${formatarNota(ultima.notaGeral)}',
                  cor: corDaNota(ultima.notaGeral),
                  icone: Icons.star,
                ),
              if (lead.aguardandoResposta)
                const Selo(
                  'Sem resposta',
                  cor: corAlerta,
                  icone: Icons.schedule,
                ),
            ],
          ),
          if (detalhe.outrosLeads.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Este cliente também está negociando com: ',
                    style: tema.textTheme.bodySmall,
                  ),
                  for (final outro in detalhe.outrosLeads)
                    InkWell(
                      onTap: () => context.push('/leads/${outro.id}'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 6,
                        ),
                        child: Text(
                          '${outro.vendedorNome} (ver)',
                          style: tema.textTheme.bodySmall?.copyWith(
                            color: tema.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Métricas de atendimento do lead (F03, itens 13 e 14).
class _PainelMetricas extends ConsumerWidget {
  const _PainelMetricas({required this.leadId});

  final int leadId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tema = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        ValorAssincrono(
          valor: ref.watch(metricasLeadProvider(leadId)),
          aoTentarDeNovo: () => ref.invalidate(metricasLeadProvider(leadId)),
          construir: (m) {
            Color? cor(int? segundos) => segundos == null
                ? null
                : (segundos <= m.slaRespostaSeg
                      ? corDentroDoSla
                      : corForaDoSla);
            String situacao(int? segundos) => segundos == null
                ? 'ainda sem resposta do vendedor'
                : (segundos <= m.slaRespostaSeg
                      ? 'dentro do SLA'
                      : 'fora do SLA');

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'SLA de resposta: ${formatarDuracao(m.slaRespostaSeg)}',
                        style: tema.textTheme.titleSmall,
                      ),
                    ),
                    const Tooltip(
                      message: 'Contado só no horário comercial da loja',
                      triggerMode: TooltipTriggerMode.tap,
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: Icon(Icons.help_outline, size: 20),
                      ),
                    ),
                  ],
                ),
                if (m.aguardandoResposta)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Selo(
                      'Sem resposta há '
                      '${formatarDuracao(m.tempoSemRespostaSeg)}',
                      cor: cor(m.tempoSemRespostaSeg) ?? corAlerta,
                      icone: Icons.schedule,
                    ),
                  ),
                if (m.vendedorFezFollowup)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Selo(
                      'fez follow-up',
                      cor: corDentroDoSla,
                      icone: Icons.replay,
                    ),
                  ),
                CartaoIndicador(
                  titulo: 'Primeira resposta',
                  valor: formatarDuracao(m.tempoPrimeiraRespostaSeg),
                  detalhe: situacao(m.tempoPrimeiraRespostaSeg),
                  cor: cor(m.tempoPrimeiraRespostaSeg),
                ),
                const SizedBox(height: 8),
                CartaoIndicador(
                  titulo: 'Tempo médio de resposta',
                  valor: formatarDuracao(m.tempoMedioRespostaSeg),
                  detalhe: situacao(m.tempoMedioRespostaSeg),
                  cor: cor(m.tempoMedioRespostaSeg),
                ),
                const SizedBox(height: 8),
                CartaoIndicador(
                  titulo: 'Maior espera',
                  valor: formatarDuracao(m.tempoMaxRespostaSeg),
                  detalhe: situacao(m.tempoMaxRespostaSeg),
                  cor: cor(m.tempoMaxRespostaSeg),
                ),
                const SizedBox(height: 8),
                CartaoIndicador(
                  titulo: 'Respostas fora do SLA',
                  valor: '${m.respostasForaSla} de ${m.respostas}',
                  cor: m.respostasForaSla > 0 ? corForaDoSla : corDentroDoSla,
                ),
                const SizedBox(height: 8),
                CartaoIndicador(
                  titulo: 'Mensagens',
                  valor: '${m.totalMensagensLead + m.totalMensagensVendedor}',
                  detalhe:
                      '${m.totalMensagensLead} do cliente · '
                      '${m.totalMensagensVendedor} do vendedor',
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Confirmação dupla da exclusão definitiva (F06, item 23).
class _DialogoExcluir extends StatefulWidget {
  const _DialogoExcluir(this.detalhe);

  final LeadDetalhe detalhe;

  @override
  State<_DialogoExcluir> createState() => _DialogoExcluirState();
}

class _DialogoExcluirState extends State<_DialogoExcluir> {
  bool _liberado = false;

  @override
  Widget build(BuildContext context) {
    final outros = widget.detalhe.outrosLeads;
    final cores = Theme.of(context).colorScheme;
    return AlertDialog(
      title: const Text('Excluir dados do cliente'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'A conversa e as auditorias desta negociação serão apagadas. '
              'A exclusão é definitiva.',
            ),
            if (outros.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Este cliente também negocia com '
                '${outros.map((o) => o.vendedorNome).join(', ')}. Os outros '
                'leads não são apagados: cada um precisa ser excluído '
                'separadamente.',
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Digite EXCLUIR para confirmar',
              ),
              onChanged: (v) =>
                  setState(() => _liberado = v.trim() == 'EXCLUIR'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: cores.error),
          onPressed: _liberado ? () => Navigator.pop(context, true) : null,
          child: const Text('Excluir definitivamente'),
        ),
      ],
    );
  }
}
