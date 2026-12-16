import 'package:auditor_vendas_front/features/leads/modelos.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('leads curtidos (spec 34)', () {
    test('lead de um backend sem a spec 34 não está curtido', () {
      final lead = Lead.deJson({'id': 1, 'push_name': 'Ricardo'});
      expect(lead.curtido, isFalse);
      expect(lead.curtidoPorNome, isNull);
    });

    test('lead curtido, com quem curtiu', () {
      final lead = Lead.deJson({
        'id': 1,
        'curtido': true,
        'curtido_em': '2026-12-15T10:00:00-03:00',
        'curtido_por_nome': 'Marcos',
      });
      expect(lead.curtido, isTrue);
      expect(lead.curtidoPorNome, 'Marcos');
    });

    test('atalho Curtidos na URL e na consulta', () {
      const f = FiltrosLeads(curtidos: true, haMaisDe: '2h');
      expect(f.paraQuery(), {'ha_mais_de': '2h', 'curtidos': 'true'});
      expect(f.paraRota(), '/leads?ha_mais_de=2h&curtidos=true');
      expect(FiltrosLeads.daUrl({'curtidos': 'true'}).curtidos, isTrue);
      expect(f.comBusca('ana').curtidos, isTrue);
      expect(f, isNot(const FiltrosLeads(haMaisDe: '2h')));
    });
  });
}
