import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatos.dart';
import '../../widgets/estados.dart';
import 'leads_repo.dart';
import 'modelos.dart';
import 'recado.dart';

// ==================================================================
// Casos de sucesso (spec 36, etapa 2)
//
// O gerente destaca uma conversa em que o vendedor foi muito bem, para dar
// feedback, auditar depois ou apresentar na reunião. O lead continua em todos
// os lugares, ao contrário do contato pessoal.
// ==================================================================

/// A cor do troféu, legível nos dois temas.
const corCaso = Color(0xFFC08A00);

/// Abre a folha da marcação. Com [atual], é a edição. Devolve o caso salvo, ou
/// nulo se o gerente fechou sem salvar.
Future<CasoSucesso?> abrirFolhaCaso(
  BuildContext context, {
  required int leadId,
  CasoSucesso? atual,
}) => showModalBottomSheet<CasoSucesso>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => FolhaCaso(leadId: leadId, atual: atual),
);

class FolhaCaso extends ConsumerStatefulWidget {
  const FolhaCaso({super.key, required this.leadId, this.atual});

  final int leadId;
  final CasoSucesso? atual;

  @override
  ConsumerState<FolhaCaso> createState() => _FolhaCasoState();
}

class _FolhaCasoState extends ConsumerState<FolhaCaso> {
  late String _motivo = widget.atual?.motivo ?? '';
  late final _comentario = TextEditingController(
    text: widget.atual?.comentario,
  );
  bool _salvando = false;

  @override
  void dispose() {
    _comentario.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    if (_motivo.isEmpty || _salvando) return;
    setState(() => _salvando = true);
    try {
      final caso = await ref
          .read(leadsRepoProvider)
          .marcarCaso(
            widget.leadId,
            motivo: _motivo,
            comentario: _comentario.text,
          );
      if (mounted) Navigator.pop(context, caso);
    } catch (e) {
      if (mounted) {
        snackErro(context, e);
        setState(() => _salvando = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.atual == null
                  ? 'Marcar como caso de sucesso'
                  : 'Editar caso de sucesso',
              style: tema.textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              'A conversa continua na lista, nas métricas e nas auditorias.',
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            Text('Motivo', style: tema.textTheme.labelLarge),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final e in motivosCaso.entries)
                  ChoiceChip(
                    label: Text(e.value),
                    selected: _motivo == e.key,
                    onSelected: (_) => setState(() => _motivo = e.key),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _comentario,
              maxLength: maxComentarioCaso,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Comentário (opcional)',
                hintText: 'O que o vendedor fez de bom?',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _motivo.isEmpty || _salvando ? null : _salvar,
              child: _salvando
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Selo "Caso de sucesso", com o troféu.
class SeloCaso extends StatelessWidget {
  const SeloCaso({super.key, this.compacto = false});

  /// Só o troféu, para a lista de leads.
  final bool compacto;

  @override
  Widget build(BuildContext context) {
    if (compacto) {
      return const Tooltip(
        message: 'Caso de sucesso',
        child: Icon(Icons.emoji_events, size: 18, color: corCaso),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: corCaso.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.emoji_events, size: 14, color: corCaso),
          SizedBox(width: 4),
          Text(
            'Caso de sucesso',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: corCaso,
            ),
          ),
        ],
      ),
    );
  }
}

/// "Marcos marcou como caso de sucesso: Venda fechada", na linha do tempo. O
/// comentário aparece ao tocar.
class MarcadorCaso extends StatelessWidget {
  const MarcadorCaso(this.caso, {super.key});

  final CasoSucesso caso;

  @override
  Widget build(BuildContext context) {
    final quem = caso.marcadoPorNome == null
        ? 'O gerente'
        : primeiroNome(caso.marcadoPorNome!);
    final texto =
        '$quem marcou como caso de sucesso: ${rotuloMotivo(caso.motivo)}';
    final comentario = caso.comentario;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 24),
      child: Center(
        child: Material(
          color: corCaso.withValues(alpha: 0.12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: corCaso.withValues(alpha: 0.35)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: comentario == null
                ? null
                : () => showDialog<void>(
                    context: context,
                    builder: (context) => AlertDialog(
                      icon: const Icon(Icons.emoji_events, color: corCaso),
                      title: Text(rotuloMotivo(caso.motivo)),
                      content: Text('“$comentario”\n\n— $quem'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Fechar'),
                        ),
                      ],
                    ),
                  ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.emoji_events, size: 14, color: corCaso),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '$texto · ${formatarHora(caso.marcadoEm)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: corCaso,
                      ),
                    ),
                  ),
                  if (comentario != null) ...[
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chat_bubble_outline,
                      size: 12,
                      color: corCaso,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Parabeniza o vendedor pelo recado da spec 31, com o parabéns já no campo.
/// Busca o detalhe do lead para ter o número do vendedor.
Future<void> parabenizarVendedor(
  BuildContext context,
  WidgetRef ref,
  int leadId,
) async {
  try {
    final detalhe = await ref.read(leadsRepoProvider).detalhe(leadId);
    if (!context.mounted) return;
    detalhe.vendedorWhatsapp.isEmpty
        ? await explicarSemWhatsapp(context, detalhe.lead.vendedorNome)
        : await abrirRecado(context, detalhe, recadoInicial: recadoParabens);
  } catch (e) {
    if (context.mounted) snackErro(context, e);
  }
}
