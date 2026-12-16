import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/compartilhar_arquivo.dart';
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

// ==================================================================
// Compartilhar sem dados do cliente (spec 36, etapa 3)
// ==================================================================

/// O aviso antes de compartilhar: a anonimização não pega tudo.
const avisoConferirCaso =
    'Confira o texto antes de enviar. Nomes de outras pessoas ou dados '
    'escritos de um jeito diferente podem não ter sido ocultados.';

/// `caso-rafael-lima-2026-12-12.txt`: sem acentos nem espaços.
String nomeArquivoCaso(String vendedor, DateTime marcadoEm) {
  const de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
  const para = 'aaaaaeeeeiiiiooooouuuucn';
  final b = StringBuffer();
  for (final letra in vendedor.toLowerCase().split('')) {
    final i = de.indexOf(letra);
    b.write(i >= 0 ? para[i] : letra);
  }
  final nome = b
      .toString()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  final dia = dataIso(noFusoLoja(marcadoEm));
  return 'caso-${nome.isEmpty ? 'vendedor' : nome}-$dia.txt';
}

typedef Compartilhar = Future<void> Function({
  required String nome,
  required String conteudo,
  required String tipo,
  String? assunto,
});

/// Busca o texto anônimo, mostra o aviso com a prévia e abre a folha de
/// compartilhar do aparelho.
Future<void> compartilharCaso(
  BuildContext context,
  WidgetRef ref, {
  required int leadId,
  required String vendedorNome,
  required DateTime marcadoEm,
  Compartilhar compartilhar = compartilharArquivo,
}) async {
  final String texto;
  try {
    texto = await ref.read(leadsRepoProvider).exportarCaso(leadId);
  } catch (e) {
    if (context.mounted) snackErro(context, e);
    return;
  }
  if (!context.mounted) return;
  final seguir = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Compartilhar sem dados do cliente'),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              avisoConferirCaso,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            Flexible(
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    texto,
                    style: const TextStyle(fontSize: 12, height: 1.4),
                  ),
                ),
              ),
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
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Compartilhar'),
        ),
      ],
    ),
  );
  if (seguir != true || !context.mounted) return;
  await executarAcao(
    context,
    () => compartilhar(
      nome: nomeArquivoCaso(vendedorNome, marcadoEm),
      conteudo: texto,
      tipo: 'text/plain',
      assunto: 'Caso de sucesso — ${primeiroNome(vendedorNome)}',
    ),
  );
}
