import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../widgets/estados.dart';
import '../atuacao/atuacao_repo.dart';
import 'leads_repo.dart';
import 'modelos.dart';

// ==================================================================
// Leads curtidos (spec 34, etapa 2)
//
// O gerente curte um lead e ele vai para o grupo "Curtidos", no topo da fila
// do Painel. O toque muda o olho na hora, em todas as telas: a curtida feita
// aqui vale até as telas receberem o estado novo do servidor.
// ==================================================================

/// Por quanto tempo a curtida feita no aparelho vale mais que a do servidor.
/// Cobre o tempo de as telas recarregarem (o Painel recarrega a cada 60 s), sem
/// esconder por muito tempo uma mudança feita por outro gerente.
const validadeCurtidaLocal = Duration(minutes: 2);

typedef CurtidaLocal = ({bool curtido, DateTime em});

final curtidasProvider =
    NotifierProvider<CurtidasNotifier, Map<int, CurtidaLocal>>(
      CurtidasNotifier.new,
    );

class CurtidasNotifier extends Notifier<Map<int, CurtidaLocal>> {
  CurtidasNotifier({DateTime Function()? agora})
    : _agora = agora ?? DateTime.now;

  final DateTime Function() _agora;
  final _pendentes = <int>{};

  @override
  Map<int, CurtidaLocal> build() => const {};

  /// O lead está curtido, contando a curtida feita no aparelho.
  bool curtido(Lead lead) {
    final local = state[lead.id];
    if (local != null && _agora().difference(local.em) < validadeCurtidaLocal) {
      return local.curtido;
    }
    return lead.curtido;
  }

  void _guardar(int id, bool curtido) =>
      state = {...state, id: (curtido: curtido, em: _agora())};

  /// Curte ou descurte: muda na hora e chama o servidor. Se a chamada falhar,
  /// volta ao estado anterior e repassa o erro. Toques durante uma chamada do
  /// mesmo lead são ignorados.
  Future<void> alternar(Lead lead) async {
    if (lead.pessoal || !_pendentes.add(lead.id)) return;
    final anterior = curtido(lead);
    _guardar(lead.id, !anterior);
    try {
      await ref.read(leadsRepoProvider).curtir(lead.id, curtido: !anterior);
    } catch (_) {
      _guardar(lead.id, anterior);
      rethrow;
    } finally {
      _pendentes.remove(lead.id);
    }
    // As outras telas mostram o estado novo ao voltar (requisito 6).
    ref
      ..invalidate(leadProvider(lead.id))
      ..invalidate(esquecidosProvider)
      ..invalidate(esquecidosCurtidosProvider);
  }
}

/// Separa a fila do Painel no grupo "Curtidos" e no resto, que vai para os
/// grupos dos vendedores. [curtidos] vem da consulta própria
/// (`curtidos=true`), para um curtido nunca ficar de fora pelo limite da
/// página da fila geral. Um lead aparece num grupo só.
({List<Lead> curtidos, List<Lead> resto}) separarCurtidos(
  List<Lead> fila,
  List<Lead> curtidos,
  bool Function(Lead) ehCurtido,
) {
  final porId = <int, Lead>{for (final l in fila) l.id: l};
  for (final l in curtidos) {
    porId[l.id] = l;
  }
  final doGrupo = <Lead>[];
  final resto = <Lead>[];
  for (final l in porId.values) {
    (ehCurtido(l) ? doGrupo : resto).add(l);
  }
  int espera(Lead l) =>
      l.ultimaMensagemEm?.millisecondsSinceEpoch ?? 1 << 62; // sem data: fim
  doGrupo.sort((a, b) => espera(a).compareTo(espera(b)));
  return (curtidos: doGrupo, resto: resto);
}

/// O olho do lead: preenchido se curtido. Contato pessoal não tem olho.
class BotaoCurtir extends ConsumerWidget {
  const BotaoCurtir(
    this.lead, {
    super.key,
    this.tamanho = 22,
    this.compacto = false,
  });

  final Lead lead;
  final double tamanho;

  /// Sem a área de toque mínima, para caber numa linha de lista.
  final bool compacto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (lead.pessoal) return const SizedBox.shrink();
    ref.watch(curtidasProvider);
    final notificador = ref.read(curtidasProvider.notifier);
    final curtido = notificador.curtido(lead);
    // Quem curtiu só é conhecido quando o servidor já devolveu a curtida.
    final autor = curtido && lead.curtido ? lead.curtidoPorNome : null;
    return IconButton(
      tooltip: curtido
          ? (autor == null ? 'Descurtir' : 'Curtido por $autor. Descurtir')
          : 'Curtir',
      visualDensity: compacto ? VisualDensity.compact : null,
      color: curtido ? corCurtido : null,
      isSelected: curtido,
      onPressed: () async {
        try {
          await notificador.alternar(lead);
        } catch (e) {
          if (context.mounted) snackErro(context, e);
        }
      },
      icon: Icon(Icons.visibility_outlined, size: tamanho),
      selectedIcon: Icon(Icons.visibility, size: tamanho),
    );
  }
}

/// O vermelho do olho de curtido, legível nos dois temas.
const corCurtido = Color(0xFFE5484D);
