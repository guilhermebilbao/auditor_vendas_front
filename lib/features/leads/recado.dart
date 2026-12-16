import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/formatos.dart';
import '../../core/sessao/sessao.dart';
import '../../widgets/abrir_link.dart';
import '../../widgets/estados.dart';
import 'leads_repo.dart';
import 'modelos.dart';

/// Recado do gerente ao vendedor pelo WhatsApp (spec 31).
///
/// Nada é enviado pelo app nem pelo servidor: o app abre o WhatsApp do próprio
/// gerente com a mensagem pronta, e é ele quem toca em enviar.

/// Recados prontos, que preenchem o campo.
const recadosProntos = [
  'Responda o cliente, por favor.',
  'Ligue para ele.',
  'Ofereça um test drive.',
  'Me chame quando puder.',
];

/// O parabéns pelo caso de sucesso (spec 36): vem já preenchido.
const recadoParabens =
    'Parabéns pelo atendimento! Vai virar exemplo para a equipe.';

const maxRecado = 500;

String primeiroNome(String nome) {
  final partes = nome.trim().split(RegExp(r'\s+'));
  return partes.first;
}

/// A mensagem que vai para o vendedor. [assinatura] é o nome de quem envia, ou
/// nulo quando a loja desligou a assinatura.
String montarRecado({
  required String vendedor,
  required String cliente,
  required String telefoneCliente,
  int? esperaMin,
  String recado = '',
  String? assinatura,
}) {
  final oi = vendedor.trim().isEmpty ? 'Oi!' : 'Oi, ${primeiroNome(vendedor)}!';
  final linhas = <String>[
    esperaMin == null
        ? '$oi Sobre o cliente $cliente:'
        : '$oi O cliente $cliente está esperando sua resposta há '
              '${formatarDuracaoCurta(esperaMin * 60)} (horário comercial).',
  ];
  final digitos = telefoneCliente.replaceAll(RegExp(r'\D'), '');
  if (digitos.isNotEmpty) {
    linhas.add('Contato: ${formatarTelefone(digitos)} — wa.me/$digitos');
  }
  final texto = recado.trim();
  if (texto.isNotEmpty) linhas.addAll(['', 'Recado: $texto']);
  if (assinatura != null && assinatura.trim().isNotEmpty) {
    linhas.addAll(['', '— ${primeiroNome(assinatura)}, pelo EmplaKey']);
  }
  return linhas.join('\n');
}

/// Endereço que abre o WhatsApp do aparelho na conversa com [numero].
Uri linkWhatsApp(String numero, String mensagem) => Uri.https(
  'wa.me',
  '/${numero.replaceAll(RegExp(r'\D'), '')}',
  {'text': mensagem},
);

/// Abre a folha do recado para o vendedor do lead. [recadoInicial] já vem
/// no campo, e o gerente pode editar (ex.: o parabéns da spec 36).
Future<void> abrirRecado(
  BuildContext context,
  LeadDetalhe detalhe, {
  String? recadoInicial,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => FolhaRecado(detalhe: detalhe, recadoInicial: recadoInicial),
);

/// Sem o WhatsApp do vendedor conectado, não há para onde mandar o recado.
Future<void> explicarSemWhatsapp(BuildContext context, String vendedor) =>
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Avisar o vendedor'),
        content: Text(
          'O WhatsApp de ${primeiroNome(vendedor)} ainda não está conectado ao '
          'EmplaKey, então o app não sabe o número dele. Conecte o WhatsApp '
          'na tela Vendedores.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Entendi'),
          ),
        ],
      ),
    );

class FolhaRecado extends ConsumerStatefulWidget {
  const FolhaRecado({super.key, required this.detalhe, this.recadoInicial});

  final LeadDetalhe detalhe;
  final String? recadoInicial;

  @override
  ConsumerState<FolhaRecado> createState() => _FolhaRecadoState();
}

class _FolhaRecadoState extends ConsumerState<FolhaRecado> {
  /// "Agora não" vale até o app ser fechado.
  static bool _pulouTelefone = false;

  late final _recado = TextEditingController(text: widget.recadoInicial);
  final _telefone = TextEditingController();
  bool _salvandoTelefone = false;

  @override
  void dispose() {
    _recado.dispose();
    _telefone.dispose();
    super.dispose();
  }

  String _mensagem() {
    final sessao = ref.read(sessaoProvider);
    final lead = widget.detalhe.lead;
    return montarRecado(
      vendedor: lead.vendedorNome,
      cliente: lead.nome,
      telefoneCliente: lead.telefone,
      esperaMin: widget.detalhe.esperaUtilMin,
      recado: _recado.text,
      assinatura: (sessao.loja?.recadoAssinatura ?? true)
          ? sessao.usuario?.nome
          : null,
    );
  }

  void _usarPronto(String texto) {
    _recado.text = texto;
    _recado.selection = TextSelection.collapsed(offset: texto.length);
    setState(() {});
  }

  Future<void> _salvarTelefone() async {
    if (_salvandoTelefone) return;
    final digitos = _telefone.text.replaceAll(RegExp(r'\D'), '');
    if (digitos.length < 10) {
      return snack(context, 'Informe o DDD e o número.');
    }
    setState(() => _salvandoTelefone = true);
    await executarAcao(
      context,
      () => ref.read(sessaoProvider.notifier).salvarTelefone(_telefone.text),
      sucesso: 'Seu WhatsApp foi salvo.',
    );
    if (mounted) setState(() => _salvandoTelefone = false);
  }

  Future<void> _abrir() async {
    final uri = linkWhatsApp(widget.detalhe.vendedorWhatsapp, _mensagem());
    final navegador = Navigator.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final abriu = await abrirUri(
      context,
      uri,
      erro: 'Não foi possível abrir o WhatsApp neste aparelho.',
    );
    if (!abriu) return;
    // Registro (etapa 3): "abriu o recado". O app não sabe se foi enviado.
    // Falha no registro não atrapalha o recado, que já está no WhatsApp.
    final id = widget.detalhe.lead.id;
    navegador.pop();
    await container
        .read(leadsRepoProvider)
        .registrarRecado(
          id,
          texto: _recado.text,
          esperaMin: widget.detalhe.esperaUtilMin,
        )
        .then(
          (_) => container.invalidate(recadosProvider(id)),
          onError: (_) {},
        );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final lead = widget.detalhe.lead;
    final usuario = ref.watch(sessaoProvider.select((s) => s.usuario));
    final pedirTelefone =
        usuario != null && usuario.telefone.isEmpty && !_pulouTelefone;
    final espera = widget.detalhe.esperaUtilMin;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Avisar ${primeiroNome(lead.vendedorNome)}',
              style: tema.textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              espera == null
                  ? 'Abre o seu WhatsApp com a mensagem pronta para o vendedor. '
                        'Você revisa e envia.'
                  : '${lead.nome} espera há '
                        '${formatarDuracaoCurta(espera * 60)} em horário '
                        'comercial. Abre o seu WhatsApp com a mensagem pronta; '
                        'você revisa e envia.',
              style: tema.textTheme.bodySmall,
            ),
            if (pedirTelefone) ...[
              const SizedBox(height: 16),
              _PedidoTelefone(
                controle: _telefone,
                salvando: _salvandoTelefone,
                aoSalvar: _salvarTelefone,
                aoPular: () => setState(() => _pulouTelefone = true),
              ),
            ],
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final pronto in [
                  ...recadosProntos,
                  if (widget.recadoInicial == recadoParabens) recadoParabens,
                ])
                  ActionChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(pronto),
                    onPressed: () => _usarPronto(pronto),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _recado,
              maxLength: maxRecado,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Recado (opcional)',
                hintText: 'Ex.: ele quer financiar metade, mande a simulação.',
              ),
            ),
            const SizedBox(height: 8),
            Text('Prévia', style: tema.textTheme.labelMedium),
            const SizedBox(height: 6),
            Container(
              key: const Key('previa-recado'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tema.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(
                _mensagem(),
                style: tema.textTheme.bodyMedium,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _abrir,
              icon: const Icon(Icons.send),
              label: const Text('Abrir no WhatsApp'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Primeiro uso: o número do gerente, para o recado dele não virar cliente
/// no WhatsApp do vendedor.
class _PedidoTelefone extends StatelessWidget {
  const _PedidoTelefone({
    required this.controle,
    required this.salvando,
    required this.aoSalvar,
    required this.aoPular,
  });

  final TextEditingController controle;
  final bool salvando;
  final VoidCallback aoSalvar;
  final VoidCallback aoPular;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Seu WhatsApp', style: tema.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(
              'Informe uma vez o número de onde você vai mandar os recados, '
              'para o EmplaKey não tratar suas mensagens como de um cliente.',
              style: tema.textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            TextField(
              controller: controle,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'DDD e número',
                hintText: '(48) 99999-1234',
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(onPressed: aoPular, child: const Text('Agora não')),
                TextButton(
                  onPressed: salvando ? null : aoSalvar,
                  child: Text(salvando ? 'Salvando…' : 'Salvar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Botão da barra da conversa. Em destaque, com o tempo, quando o cliente
/// espera além do SLA da loja.
class BotaoRecado extends StatelessWidget {
  const BotaoRecado(this.detalhe, {super.key});

  final LeadDetalhe detalhe;

  @override
  Widget build(BuildContext context) {
    void abrir() => detalhe.vendedorWhatsapp.isEmpty
        ? explicarSemWhatsapp(context, detalhe.lead.vendedorNome)
        : abrirRecado(context, detalhe);

    if (detalhe.esperaAlemDoSla) {
      // Ícone com o tempo embaixo: cabe na barra do celular sem apertar o
      // nome do cliente.
      final tempo = formatarDuracaoCurta(detalhe.esperaUtilMin! * 60);
      return IconButton(
        tooltip: 'Avisar o vendedor: cliente esperando há $tempo',
        onPressed: abrir,
        icon: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.campaign, color: corAlerta, size: 22),
            Text(
              tempo,
              style: const TextStyle(
                color: corAlerta,
                fontSize: 10,
                fontWeight: FontWeight.w700,
                height: 1.1,
              ),
            ),
          ],
        ),
      );
    }
    return IconButton(
      tooltip: 'Avisar o vendedor',
      icon: const Icon(Icons.campaign_outlined),
      onPressed: abrir,
    );
  }
}
