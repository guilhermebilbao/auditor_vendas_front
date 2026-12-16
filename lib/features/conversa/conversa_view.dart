import 'package:flutter/material.dart';

import '../../core/formatos.dart';
import '../../widgets/estados.dart';
import '../leads/caso_sucesso.dart';
import '../leads/modelos.dart';
import 'conversa_controller.dart';

/// Conversa somente leitura: o painel não envia mensagens (F03, item 12).
class ConversaView extends StatefulWidget {
  const ConversaView({
    super.key,
    required this.controle,
    this.recados = const [],
    this.caso,
  });

  final ConversaController controle;

  /// Caso de sucesso (spec 36): o marcador fica no ponto em que foi marcado.
  final CasoSucesso? caso;

  /// Recados do gerente ao vendedor (spec 31, etapa 3), mostrados na linha do
  /// tempo como marcadores, entre as mensagens.
  final List<Recado> recados;

  @override
  State<ConversaView> createState() => _ConversaViewState();
}

class _ConversaViewState extends State<ConversaView> {
  final _rolagem = ScrollController();

  @override
  void initState() {
    super.initState();
    _rolagem.addListener(_aoRolar);
    // A lista sempre abre no fim da conversa (ex.: ao voltar de outra aba).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controle.marcarNoFim(true);
    });
  }

  @override
  void dispose() {
    _rolagem.dispose();
    super.dispose();
  }

  // A lista é invertida: o deslocamento zero é o fim da conversa.
  void _aoRolar() {
    final posicao = _rolagem.position;
    widget.controle.marcarNoFim(posicao.pixels < 80);
    if (posicao.extentAfter < 400) {
      widget.controle.carregarHistorico().catchError((_) {});
    }
  }

  void _irParaOFim() {
    widget.controle.mostrarRetidas();
    _rolagem.animateTo(
      0,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controle,
      builder: (context, _) {
        final c = widget.controle;
        if (c.carregando) return const Carregando();
        if (c.erro != null) {
          return ErroTela(c.erro!, aoTentarDeNovo: c.abrir);
        }
        if (c.mensagens.isEmpty) {
          return const Vazio(
            'Ainda não há mensagens nesta conversa.',
            icone: Icons.chat_bubble_outline,
          );
        }

        // Do fim para o começo: mensagens, recados, separadores de dia e, no
        // topo, o marcador de início (ou o carregamento do histórico).
        final conversa = organizarConversa(c.mensagens);
        final linha = linhaDoTempo(
          conversa.mensagens,
          widget.recados,
          completa: c.chegouAoInicio,
          caso: widget.caso,
        );
        final itens = <Widget>[];
        for (var i = linha.length - 1; i >= 0; i--) {
          final e = linha[i];
          final m = e.mensagem;
          itens.add(
            m == null
                ? (e.caso != null
                      ? MarcadorCaso(e.caso!)
                      : MarcadorRecado(e.recado!))
                : m.reacao
                ? _ReacaoAvulsa(m)
                : BalaoMensagem(m, reacoes: conversa.reacoes[m.id] ?? const []),
          );
          final anterior = i > 0 ? linha[i - 1] : null;
          if (anterior == null || !mesmoDiaNaLoja(anterior.em, e.em)) {
            itens.add(_SeparadorDia(formatarDia(e.em)));
          }
        }
        itens.add(
          c.chegouAoInicio
              ? const _SeparadorDia('Início da conversa')
              : const Padding(
                  padding: EdgeInsets.all(12),
                  child: Center(
                    child: SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
        );

        return Stack(
          children: [
            ListView.builder(
              controller: _rolagem,
              reverse: true,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              itemCount: itens.length,
              itemBuilder: (context, i) => itens[i],
            ),
            if (c.novasRetidas > 0)
              Positioned(
                bottom: 12,
                left: 0,
                right: 0,
                child: Center(
                  child: FilledButton.tonalIcon(
                    onPressed: _irParaOFim,
                    icon: const Icon(Icons.arrow_downward, size: 18),
                    label: Text(
                      c.novasRetidas == 1
                          ? '1 nova'
                          : '${c.novasRetidas} novas',
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// A conversa pronta para exibir: as reações saem da lista e vão para baixo da
/// mensagem reagida (spec 24).
typedef ConversaOrganizada = ({
  List<Mensagem> mensagens,
  Map<int, List<Mensagem>> reacoes,
});

/// Separa as reações das mensagens. Vale só a reação mais recente de cada
/// pessoa em cada mensagem (como no WhatsApp). Reação a uma mensagem que não
/// está carregada fica na lista, como linha avulsa.
ConversaOrganizada organizarConversa(List<Mensagem> todas) {
  final carregadas = {
    for (final m in todas)
      if (!m.reacao) m.id,
  };
  final ultimas = <(int, String), Mensagem>{};
  final mensagens = <Mensagem>[];
  for (final m in todas) {
    final alvo = m.reageA;
    if (!m.reacao || alvo == null || !carregadas.contains(alvo)) {
      mensagens.add(m);
      continue;
    }
    final chave = (alvo, m.autor);
    final anterior = ultimas[chave];
    if (anterior == null || m.id > anterior.id) ultimas[chave] = m;
  }
  final reacoes = <int, List<Mensagem>>{};
  for (final r in ultimas.values) {
    reacoes.putIfAbsent(r.reageA!, () => []).add(r);
  }
  return (mensagens: mensagens, reacoes: reacoes);
}

/// Um item da linha do tempo da conversa: uma mensagem, um recado ou o
/// marcador do caso de sucesso.
typedef ItemConversa = ({
  DateTime em,
  Mensagem? mensagem,
  Recado? recado,
  CasoSucesso? caso,
});

/// Junta as mensagens e os recados em ordem de horário. Enquanto o histórico
/// não chegou ao início ([completa] falso), recados mais antigos que a
/// primeira mensagem carregada ficam de fora: aparecem ao rolar para cima.
List<ItemConversa> linhaDoTempo(
  List<Mensagem> mensagens,
  List<Recado> recados, {
  required bool completa,
  CasoSucesso? caso,
}) {
  final itens = <ItemConversa>[
    for (final m in mensagens)
      (em: m.enviadaEm, mensagem: m, recado: null, caso: null),
  ];
  final inicio = mensagens.isEmpty ? null : mensagens.first.enviadaEm;
  for (final r in recados) {
    if (!completa && inicio != null && r.criadoEm.isBefore(inicio)) continue;
    itens.add((em: r.criadoEm, mensagem: null, recado: r, caso: null));
  }
  if (caso != null &&
      (completa || inicio == null || !caso.marcadoEm.isBefore(inicio))) {
    itens.add((em: caso.marcadoEm, mensagem: null, recado: null, caso: caso));
  }
  // Estável: mensagens com o mesmo horário mantêm a ordem do backend.
  return mergeSortEstavel(itens, (a, b) => a.em.compareTo(b.em));
}

List<T> mergeSortEstavel<T>(List<T> lista, int Function(T, T) comparar) {
  final indices = List.generate(lista.length, (i) => i);
  indices.sort((a, b) {
    final c = comparar(lista[a], lista[b]);
    return c != 0 ? c : a.compareTo(b);
  });
  return [for (final i in indices) lista[i]];
}

/// "Marcos avisou o Rafael às 14:32", com o recado embaixo (spec 31).
class MarcadorRecado extends StatelessWidget {
  const MarcadorRecado(this.recado, {super.key});

  final Recado recado;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final quem = primeiroNomeDe(recado.usuarioNome);
    final vendedor = primeiroNomeDe(recado.vendedorNome);
    final texto = recado.textoDigitado;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 24),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: corAlerta.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: corAlerta.withValues(alpha: 0.35)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.campaign, size: 14, color: corAlerta),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '$quem avisou $vendedor às '
                      '${formatarHora(recado.criadoEm)}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: corAlerta,
                      ),
                    ),
                  ),
                ],
              ),
              if (texto != null) ...[
                const SizedBox(height: 2),
                Text(
                  '“$texto”',
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: tema.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String primeiroNomeDe(String nome) {
  final limpo = nome.trim();
  return limpo.isEmpty ? 'O gerente' : limpo.split(RegExp(r'\s+')).first;
}

/// Reação a uma mensagem que não está carregada (ex.: anterior à conexão).
class _ReacaoAvulsa extends StatelessWidget {
  const _ReacaoAvulsa(this.reacao);

  final Mensagem reacao;

  @override
  Widget build(BuildContext context) {
    final quem = reacao.doVendedor ? 'O vendedor' : 'O cliente';
    return Align(
      alignment: reacao.doVendedor
          ? Alignment.centerRight
          : Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 4),
        child: Text(
          '$quem reagiu com ${reacao.conteudo} a uma mensagem anterior · '
          '${formatarHora(reacao.enviadaEm)}',
          style: TextStyle(
            fontSize: 12,
            fontStyle: FontStyle.italic,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _SeparadorDia extends StatelessWidget {
  const _SeparadorDia(this.texto);

  final String texto;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          decoration: BoxDecoration(
            color: cores.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(texto, style: const TextStyle(fontSize: 12)),
        ),
      ),
    );
  }
}

/// Balão de uma mensagem: cliente à esquerda, vendedor à direita (F03, item 11).
class BalaoMensagem extends StatelessWidget {
  const BalaoMensagem(this.mensagem, {super.key, this.reacoes = const []});

  final Mensagem mensagem;

  /// Reações a esta mensagem, mostradas embaixo do balão (spec 24).
  final List<Mensagem> reacoes;

  @override
  Widget build(BuildContext context) {
    final m = mensagem;
    final tema = Theme.of(context);
    final cores = tema.colorScheme;
    // A boas-vindas automática (spec 22) fica do lado do vendedor, com outra cor.
    final fundo = m.automatica
        ? cores.tertiaryContainer
        : m.doVendedor
        ? cores.primaryContainer
        : cores.surfaceContainerHighest;
    final corTexto = m.automatica
        ? cores.onTertiaryContainer
        : m.doVendedor
        ? cores.onPrimaryContainer
        : cores.onSurface;
    final discreto = TextStyle(
      fontSize: 11,
      color: corTexto.withValues(alpha: 0.7),
    );

    Widget aviso(String texto) => Text(
      texto,
      style: TextStyle(color: corTexto, fontStyle: FontStyle.italic),
    );

    final Widget corpo;
    if (m.apagada && !m.doVendedor) {
      corpo = aviso('🚫 Mensagem apagada pelo cliente');
    } else if (m.figurinha) {
      corpo = aviso('🖼️ Figurinha ${m.conteudo}'.trim());
    } else if (m.audioPendente) {
      corpo = aviso('🎤 Transcrevendo áudio…');
    } else if (m.audioFalhou) {
      corpo = aviso('🎤 Áudio (não foi possível transcrever)');
    } else if (m.audioTranscrito) {
      corpo = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.mic, size: 14, color: corTexto.withValues(alpha: 0.7)),
              const SizedBox(width: 4),
              Text('transcrição do áudio', style: discreto),
            ],
          ),
          const SizedBox(height: 2),
          Text(m.conteudo, style: TextStyle(color: corTexto)),
        ],
      );
    } else if (m.midiaSemConteudo) {
      corpo = aviso('📎 Mídia (imagem, vídeo ou documento), ainda não exibida');
    } else if (m.apagada) {
      // Apagada pelo vendedor: o gerente vê o que foi apagado (spec 24).
      corpo = Text(
        m.conteudo,
        style: TextStyle(
          color: corTexto,
          decoration: TextDecoration.lineThrough,
        ),
      );
    } else {
      corpo = Text(m.conteudo, style: TextStyle(color: corTexto));
    }

    final horario = [
      if (m.apagada && m.doVendedor) 'apagada pelo vendedor',
      if (m.editada) 'editada',
      formatarHora(m.enviadaEm),
    ].join(' · ');

    final balao = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width.clamp(0, 720) * 0.8,
      ),
      margin: const EdgeInsets.symmetric(vertical: 3),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: fundo,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (m.automatica)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.smart_toy_outlined, size: 14, color: corTexto),
                  const SizedBox(width: 4),
                  Text(
                    'automática',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: corTexto,
                    ),
                  ),
                ],
              ),
            )
          else if (m.doVendedor && (m.vendedor ?? '').isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Text(
                m.vendedor!,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: corTexto,
                ),
              ),
            ),
          corpo,
          const SizedBox(height: 2),
          Align(
            alignment: Alignment.bottomRight,
            widthFactor: 1,
            child: Text(horario, style: discreto),
          ),
        ],
      ),
    );

    return Align(
      alignment: m.doVendedor ? Alignment.centerRight : Alignment.centerLeft,
      child: reacoes.isEmpty
          ? balao
          : Column(
              crossAxisAlignment: m.doVendedor
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [balao, _Reacoes(reacoes)],
            ),
    );
  }
}

/// Emojis das reações embaixo do balão, como no WhatsApp.
class _Reacoes extends StatelessWidget {
  const _Reacoes(this.reacoes);

  final List<Mensagem> reacoes;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final quem = reacoes
        .map((r) => '${r.doVendedor ? 'vendedor' : 'cliente'} ${r.conteudo}')
        .join(', ');
    return Transform.translate(
      offset: const Offset(0, -6),
      child: Tooltip(
        message: 'Reações: $quem',
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 8),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: cores.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: cores.outlineVariant),
          ),
          child: Text(
            reacoes.map((r) => r.conteudo).join(' '),
            style: const TextStyle(fontSize: 14),
          ),
        ),
      ),
    );
  }
}
