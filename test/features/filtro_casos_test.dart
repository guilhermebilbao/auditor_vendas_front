import 'package:auditor_vendas_front/core/api/pagina.dart';
import 'package:auditor_vendas_front/features/leads/leads_controller.dart';
import 'package:auditor_vendas_front/features/leads/leads_repo.dart';
import 'package:auditor_vendas_front/features/leads/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

Lead _lead(int id, {bool sucesso = false}) => Lead.deJson({
  'id': id,
  'vendedor_id': 1,
  'vendedor_nome': 'Bruno',
  'telefone': '5548999990000',
  'lid': '',
  'push_name': 'Cliente $id',
  'temperatura': '',
  'ultima_mensagem_em': '2026-12-16T10:0$id:00-03:00',
  'total_mensagens': 3,
  'ultima_mensagem': 'oi',
  'aguardando_resposta': false,
  'ultima_auditoria_em': null,
  'probabilidade_conversao': null,
  'sucesso': sucesso,
});

/// Responde como um backend sem a spec 37: ignora `sucesso=true`.
class _RepoAntigo implements LeadsRepo {
  final consultas = <FiltrosLeads>[];
  List<Lead> paginaUm = [_lead(3), _lead(2, sucesso: true)];
  List<Lead> paginaDois = [_lead(1, sucesso: true)];

  @override
  Future<Pagina<Lead>> listar(
    FiltrosLeads filtros, {
    String? cursor,
    int limite = 50,
    DateTime? atualizadosDesde,
  }) async {
    consultas.add(filtros);
    if (atualizadosDesde != null) return Pagina([_lead(4)], null);
    return cursor == null ? Pagina(paginaUm, 'c2') : Pagina(paginaDois, null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('atalho Casos de sucesso na aba Leads (spec 37)', () {
    test('fica na URL e na consulta, e a busca o mantém', () {
      const f = FiltrosLeads(sucesso: true, vendedorId: 7);
      expect(f.paraQuery(), {'vendedor_id': '7', 'sucesso': 'true'});
      expect(f.paraRota(), '/leads?vendedor_id=7&sucesso=true');
      expect(FiltrosLeads.daUrl({'sucesso': 'true'}).sucesso, isTrue);
      expect(FiltrosLeads.daUrl({'sucesso': 'sim'}).sucesso, isFalse);
      expect(f.comBusca('Ricardo').sucesso, isTrue);
      expect(f, isNot(const FiltrosLeads(vendedorId: 7)));
      expect(f, const FiltrosLeads(sucesso: true, vendedorId: 7));
    });

    test('backend antigo: só os casos entram na lista', () async {
      final repo = _RepoAntigo();
      final c = LeadsController(repo, const FiltrosLeads(sucesso: true));
      await c.carregar();
      expect(c.itens.map((l) => l.id), [2]);
      await c.carregarMais();
      expect(c.itens.map((l) => l.id), [2, 1]);
      await c.atualizar();
      expect(c.itens.map((l) => l.id), [2, 1]);
      expect(repo.consultas.every((f) => f.sucesso), isTrue);
    });

    test('sem o atalho, a lista não é filtrada', () async {
      final c = LeadsController(_RepoAntigo(), const FiltrosLeads());
      await c.carregar();
      expect(c.itens.map((l) => l.id), [3, 2]);
    });
  });
}
