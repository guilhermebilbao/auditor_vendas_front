import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/api_exception.dart';
import '../../core/formatos.dart';
import '../../widgets/estados.dart';
import '../../widgets/navegacao.dart';
import '../admin/admin_repo.dart';
import 'caso_sucesso.dart';
import 'leads_repo.dart';
import 'modelos.dart';

/// Faltando menos que isto, "Conversa disponível até…" fica em cor de alerta.
const avisoRetencao = Duration(days: 30);

/// Tela "Casos de sucesso" (spec 36): os casos da loja, do mais recente para
/// o mais antigo, com filtros de vendedor e motivo na URL.
class CasosTela extends ConsumerStatefulWidget {
  const CasosTela({super.key, required this.filtros});

  final FiltrosCasos filtros;

  @override
  ConsumerState<CasosTela> createState() => _CasosTelaState();
}

class _CasosTelaState extends ConsumerState<CasosTela> {
  final _rolagem = ScrollController();
  List<ItemCasoSucesso> _itens = const [];
  String? _cursor;
  bool _carregando = true;
  bool _carregandoMais = false;
  Object? _erro;

  // Cada consulta leva a sua vez: a resposta de filtros antigos é descartada.
  int _vez = 0;

  @override
  void initState() {
    super.initState();
    _rolagem.addListener(_aoRolar);
    _carregar();
  }

  @override
  void didUpdateWidget(CasosTela antiga) {
    super.didUpdateWidget(antiga);
    if (antiga.filtros != widget.filtros) _carregar();
  }

  @override
  void dispose() {
    _rolagem.dispose();
    super.dispose();
  }

  Future<void> _carregar() async {
    final vez = ++_vez;
    setState(() {
      _carregando = true;
      _erro = null;
    });
    try {
      final pagina = await ref.read(leadsRepoProvider).casos(widget.filtros);
      if (!mounted || vez != _vez) return;
      setState(() {
        _itens = pagina.itens;
        _cursor = pagina.proximoCursor;
      });
    } catch (e) {
      if (mounted && vez == _vez) setState(() => _erro = e);
    } finally {
      if (mounted && vez == _vez) setState(() => _carregando = false);
    }
  }

  void _aoRolar() {
    if (_rolagem.position.extentAfter < 600) _carregarMais();
  }

  Future<void> _carregarMais() async {
    if (_carregando || _carregandoMais || _cursor == null) return;
    final vez = _vez;
    setState(() => _carregandoMais = true);
    try {
      final pagina = await ref
          .read(leadsRepoProvider)
          .casos(widget.filtros, cursor: _cursor);
      if (!mounted || vez != _vez) return;
      setState(() {
        _itens = [..._itens, ...pagina.itens];
        _cursor = pagina.proximoCursor;
      });
    } catch (_) {
      // A rolagem tenta de novo.
    } finally {
      if (mounted) setState(() => _carregandoMais = false);
    }
  }

  void _aplicar(FiltrosCasos filtros) => context.go(filtros.paraRota());

  Future<void> _abrirConversa(ItemCasoSucesso item) async {
    await context.push('/leads/${item.leadId}');
    // O caso pode ter sido editado ou desmarcado na conversa.
    if (mounted) _carregar();
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.filtros;
    final vendedores = ref.watch(vendedoresProvider).value ?? const [];
    return Scaffold(
      appBar: AppBar(
        leading: const BotaoVoltar(destino: '/mais'),
        title: const Text('Casos de sucesso'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                DropdownButton<int?>(
                  value: vendedores.any((v) => v.id == f.vendedorId)
                      ? f.vendedorId
                      : null,
                  hint: const Text('Todos os vendedores'),
                  underline: const SizedBox.shrink(),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('Todos os vendedores'),
                    ),
                    for (final v in vendedores)
                      DropdownMenuItem(value: v.id, child: Text(v.nome)),
                  ],
                  onChanged: (id) =>
                      _aplicar(FiltrosCasos(vendedorId: id, motivo: f.motivo)),
                ),
                const SizedBox(width: 8),
                for (final e in motivosCaso.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(e.value),
                      selected: f.motivo == e.key,
                      onSelected: (ligar) => _aplicar(
                        FiltrosCasos(
                          vendedorId: f.vendedorId,
                          motivo: ligar ? e.key : '',
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(child: _lista()),
        ],
      ),
    );
  }

  Widget _lista() {
    if (_carregando && _itens.isEmpty) return const Carregando();
    final erro = _erro;
    if (erro != null && _itens.isEmpty) {
      // Backend sem a spec 36: a rota não existe.
      if (erro is ApiException &&
          erro.status == 404 &&
          erro.codigo == 'ROTA_NAO_ENCONTRADA') {
        return const Vazio(
          'Os casos de sucesso ainda não estão disponíveis neste servidor.',
          icone: Icons.emoji_events_outlined,
        );
      }
      return ErroTela(erro, aoTentarDeNovo: _carregar);
    }
    if (_itens.isEmpty) {
      final filtrado = widget.filtros.paraQuery().isNotEmpty;
      return Vazio(
        filtrado
            ? 'Nenhum caso de sucesso com esses filtros.'
            : 'Nenhum caso de sucesso ainda. Marque uma conversa pelo menu ⋮ '
                  'da conversa.',
        icone: Icons.emoji_events_outlined,
        acao: filtrado ? 'Limpar filtros' : null,
        aoAgir: () => _aplicar(const FiltrosCasos()),
      );
    }
    return RefreshIndicator(
      onRefresh: _carregar,
      child: ListView.separated(
        controller: _rolagem,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: _itens.length + (_cursor != null ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          if (i == _itens.length) {
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          final item = _itens[i];
          return CartaoCaso(
            item,
            aoAbrir: () => _abrirConversa(item),
            aoParabenizar: () => parabenizarVendedor(context, ref, item.leadId),
            aoCompartilhar: () => compartilharCaso(
              context,
              ref,
              leadId: item.leadId,
              vendedorNome: item.vendedorNome,
              marcadoEm: item.caso.marcadoEm,
            ),
          );
        },
      ),
    );
  }
}

/// Um caso na tela "Casos de sucesso".
class CartaoCaso extends StatelessWidget {
  const CartaoCaso(
    this.item, {
    super.key,
    required this.aoAbrir,
    required this.aoParabenizar,
    this.aoCompartilhar,
    this.agora,
  });

  final ItemCasoSucesso item;
  final VoidCallback aoAbrir;
  final VoidCallback aoParabenizar;

  /// Compartilhar sem dados do cliente (spec 36, etapa 3).
  final VoidCallback? aoCompartilhar;
  final DateTime? agora;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final caso = item.caso;
    final apoio = tema.textTheme.bodySmall;
    final ate = item.disponivelAte;
    final pertoDoFim =
        ate != null && ate.difference(hojeNaLoja(agora)) < avisoRetencao;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: aoAbrir,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.emoji_events, color: corCaso, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      rotuloMotivo(caso.motivo),
                      style: tema.textTheme.titleSmall,
                    ),
                  ),
                  Text(
                    'marcado ${formatarData(caso.marcadoEm).substring(0, 5)}',
                    style: apoio,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${item.clienteNome} · vendedor ${item.vendedorNome}',
                style: tema.textTheme.bodyMedium,
              ),
              if (caso.comentario != null) ...[
                const SizedBox(height: 6),
                Text(
                  '“${caso.comentario}”'
                  '${caso.marcadoPorNome == null ? '' : ' — ${caso.marcadoPorNome!.split(' ').first}'}',
                  style: tema.textTheme.bodyMedium?.copyWith(
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ] else if (caso.marcadoPorNome != null) ...[
                const SizedBox(height: 4),
                Text('Marcado por ${caso.marcadoPorNome}', style: apoio),
              ],
              if (item.notaAuditoria != null) ...[
                const SizedBox(height: 4),
                Text(
                  'nota da auditoria ${formatarNota(item.notaAuditoria)}',
                  style: apoio,
                ),
              ],
              if (ate != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Conversa disponível até ${formatarDiaCalendario(ate)}',
                  style: apoio?.copyWith(
                    color: pertoDoFim ? corAlerta : null,
                    fontWeight: pertoDoFim ? FontWeight.w600 : null,
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Wrap(
                spacing: 4,
                children: [
                  TextButton.icon(
                    onPressed: aoAbrir,
                    icon: const Icon(Icons.chat_bubble_outline, size: 18),
                    label: const Text('Abrir conversa'),
                  ),
                  TextButton.icon(
                    onPressed: aoParabenizar,
                    icon: const Icon(Icons.celebration_outlined, size: 18),
                    label: const Text('Parabenizar'),
                  ),
                  if (aoCompartilhar != null)
                    TextButton.icon(
                      onPressed: aoCompartilhar,
                      icon: const Icon(Icons.ios_share, size: 18),
                      label: const Text('Compartilhar'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
