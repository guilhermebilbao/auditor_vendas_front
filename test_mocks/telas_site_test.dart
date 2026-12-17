// Gera as imagens das telas do app para o site, com dados fictícios.
//
// Não faz parte da suíte normal (fica fora de test/). Para gerar:
//   flutter test test_mocks/telas_site_test.dart --update-goldens
// As imagens saem em test_mocks/saida/: as do tema escuro com o nome usado
// pelo site, e as do tema claro com o sufixo "-claro".
import 'dart:io';

import 'package:auditor_vendas_front/features/leads/recado.dart';
import 'package:auditor_vendas_front/core/api/cliente_api.dart';
import 'package:auditor_vendas_front/core/sessao/armazenamento_token.dart';
import 'package:auditor_vendas_front/core/sessao/sessao.dart';
import 'package:auditor_vendas_front/main.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../test/apoio.dart';

// ---------- dados fictícios ----------

String _ha(Duration d) => DateTime.now().subtract(d).toUtc().toIso8601String();

const _vendedores = {
  1: 'Rafael Lima',
  2: 'Camila Rocha',
  3: 'Bruno Alves',
  4: 'Juliana Mendes',
};

Map<String, dynamic> _sessao() => {
  'access_token': 'acesso',
  'refresh_token': 'refresh',
  'token_type': 'Bearer',
  'expira_em': DateTime.now()
      .add(const Duration(days: 1))
      .toUtc()
      .toIso8601String(),
  'usuario': {
    'id': 1,
    'nome': 'Marcos Ferreira',
    'telefone': '5548988887777',
    'email': 'marcos@exemplo.com',
    'papel': 'admin',
    'ativo': true,
    'senha_definida': true,
  },
  'loja': {
    'id': 'aurora',
    'nome': 'Aurora Veículos Premium',
    'nome_curto': 'Aurora',
    'retencao_meses': 12,
    'sla_resposta_min': 15,
    'estado': 'ativa',
    'horario_comercial': {
      for (final d in ['seg', 'ter', 'qua', 'qui', 'sex'])
        d: [
          ['08:00', '18:00'],
        ],
      'sab': [
        ['09:00', '13:00'],
      ],
      'dom': [],
    },
    'pesos_criterios': {},
  },
};

Map<String, dynamic> _grupo({
  int? id,
  int leads = 64,
  int respostas = 412,
  int fora = 37,
  int p50 = 240,
  int aguardando = 5,
}) => {
  'vendedor_id': id,
  'vendedor_nome': id == null ? '' : _vendedores[id],
  'leads': leads,
  'respostas': respostas,
  'respostas_fora_sla': fora,
  'percentual_fora_sla': respostas == 0 ? 0 : fora * 100 / respostas,
  'tempo_primeira_resposta': {'p50_seg': p50 ~/ 2, 'media_seg': p50},
  'tempo_resposta': {'p50_seg': p50, 'p90_seg': p50 * 6, 'media_seg': p50 * 2},
  'leads_aguardando_resposta': aguardando,
};

Map<String, dynamic> _metricas({bool anterior = false}) => {
  'sla_resposta_seg': 900,
  'total': anterior
      ? _grupo(leads: 58, respostas: 380, fora: 61, p50: 420, aguardando: 9)
      : _grupo(),
  'por_vendedor': [
    _grupo(id: 1, leads: 21, respostas: 140, fora: 6, p50: 150, aguardando: 1),
    _grupo(id: 2, leads: 18, respostas: 121, fora: 9, p50: 210, aguardando: 1),
    _grupo(id: 3, leads: 14, respostas: 88, fora: 14, p50: 380, aguardando: 2),
    _grupo(id: 4, leads: 11, respostas: 63, fora: 8, p50: 260, aguardando: 1),
  ],
};

Map<String, dynamic> _lead(
  int id,
  String nome,
  int vendedor,
  String temperatura,
  Duration ultima,
  String msg, {
  bool aguardando = false,
  int? prob,
}) => {
  'id': id,
  'vendedor_id': vendedor,
  'vendedor_nome': _vendedores[vendedor],
  'telefone': '55119900000${id.toString().padLeft(2, '0')}',
  'push_name': nome,
  'temperatura': temperatura,
  'ultima_mensagem_em': _ha(ultima),
  'ultima_mensagem': msg,
  'aguardando_resposta': aguardando,
  'total_mensagens': 12 + id * 3,
  'probabilidade_conversao': prob,
};

final _leads = [
  _lead(
    1,
    'Ricardo Almeida',
    1,
    'Quente',
    const Duration(minutes: 12),
    'Consegue me mandar a proposta com a troca?',
    aguardando: true,
    prob: 78,
  ),
  _lead(
    2,
    'Fernanda Costa',
    2,
    'Quente',
    const Duration(minutes: 34),
    'Sábado às 10h fica ótimo para o test drive',
    prob: 82,
  ),
  _lead(
    3,
    'Paulo Henrique',
    3,
    'Morno',
    const Duration(hours: 3),
    'Vou conversar com minha esposa e te falo',
    aguardando: true,
    prob: 45,
  ),
  _lead(
    4,
    'Letícia Duarte',
    4,
    'Quente',
    const Duration(hours: 5),
    'Qual o prazo de entrega da cor azul?',
    aguardando: true,
    prob: 70,
  ),
  _lead(
    5,
    'André Martins',
    1,
    'Frio',
    const Duration(days: 1),
    'Obrigado, por enquanto só pesquisando',
    prob: 15,
  ),
  _lead(
    6,
    'Beatriz Nunes',
    2,
    'Morno',
    const Duration(days: 2),
    'Vocês aceitam meu carro como parte do pagamento?',
    prob: 52,
  ),
  _lead(
    7,
    'Gustavo Pereira',
    3,
    'Quente',
    const Duration(days: 2),
    'Fechado! Pode preparar a documentação',
    prob: 91,
  ),
];

Map<String, dynamic> _msg(
  int id,
  String autor,
  String conteudo,
  Duration ha, {
  String tipo = 'texto',
  bool transcricao = false,
}) => {
  'id': id,
  'autor': autor,
  'vendedor': autor == 'vendedor' ? 'Rafael Lima' : null,
  'tipo': tipo,
  'conteudo': conteudo,
  'transcricao': transcricao,
  'status_transcricao': transcricao ? 'concluida' : null,
  'enviada_em': _ha(ha),
};

final _conversa = [
  _msg(
    1,
    'lead',
    'Boa tarde! Vi o Cayenne 2023 cinza no site de vocês. Ainda está disponível?',
    const Duration(hours: 2, minutes: 10),
  ),
  _msg(
    2,
    'vendedor',
    'Boa tarde, Ricardo! Está sim, com 18 mil km e revisões na concessionária. Quer que eu mande mais fotos?',
    const Duration(hours: 2, minutes: 6),
  ),
  _msg(
    3,
    'lead',
    'Quero sim. E vocês pegam meu Macan 2020 na troca?',
    const Duration(hours: 2),
  ),
  _msg(
    4,
    'vendedor',
    'Pegamos! Me passa a quilometragem e algumas fotos que eu já peço a avaliação.',
    const Duration(hours: 1, minutes: 55),
  ),
  _msg(
    5,
    'lead',
    'Está com 42 mil km, tudo revisado. Vou te mandar as fotos à noite, mas queria fechar até o fim do mês por causa do bônus da empresa.',
    const Duration(minutes: 40),
    tipo: 'audio',
    transcricao: true,
  ),
  _msg(
    6,
    'lead',
    'Consegue me mandar a proposta com a troca?',
    const Duration(minutes: 12),
  ),
];

final _auditoria = {
  'id': 1,
  'lead_id': 1,
  'criado_em': _ha(const Duration(minutes: 5)),
  'vendedor_nome': 'Rafael Lima',
  'temperatura': 'Quente',
  'estagio_jornada': 'Negociação',
  'probabilidade_conversao': 78,
  'nota_geral': 8.4,
  'solicitada_por_nome': 'Marcos Ferreira',
  'indice_dificuldade_cliente': 3.2,
  'perfil_cliente': 'Decidido, com prazo',
  'modelo': '',
  'prompt_versao': '',
  'transcricoes_pendentes': 0,
  'observacao_gerente': '',
  'analise': {
    'perfil_do_negocio': {
      'veiculo_interesse': 'Porsche Cayenne 2023',
      'tem_carro_na_troca': true,
      'forma_pagamento_citada': 'Troca + financiamento',
    },
    'qualificacao_lead': {
      'temperatura': 'Quente',
      'estagio_jornada': 'Negociação',
      'urgencia_compra': 'Alta',
    },
    'analise_tecnica_vendedor': {
      'pontos_fortes': [
        'Respondeu em menos de 5 minutos',
        'Ofereceu avaliação da troca logo de início',
      ],
      'falhas_e_gargalos': [
        'Não propôs visita nem test drive',
        'Ainda não enviou a proposta pedida pelo cliente',
      ],
      'objecoes_levantadas': ['Prazo: quer fechar até o fim do mês'],
    },
    'avaliacao_vendedor': {
      'agilidade': {'nota': 10, 'justificativa': 'Respostas em até 4 minutos'},
      'rapport': {
        'nota': 9,
        'justificativa': 'Tratou o cliente pelo nome, cordial',
      },
      'qualificacao': {
        'nota': 8,
        'justificativa': 'Levantou a troca; faltou perguntar a entrada',
      },
      'contorno_objecoes': {
        'nota': 7,
        'justificativa': 'Ainda não respondeu ao prazo',
      },
      'conducao_fechamento': {'nota': 7, 'justificativa': 'Não propôs visita'},
      'comunicacao': {'nota': 9, 'justificativa': 'Clara e objetiva'},
    },
    'avaliacao_cliente': {
      'perfil_predominante': 'Decidido, com prazo',
      'clareza_necessidade': {
        'dificuldade': 1,
        'justificativa': 'Sabe o modelo e a cor',
      },
      'engajamento': {'dificuldade': 2, 'justificativa': 'Responde rápido'},
      'abertura_informacoes': {
        'dificuldade': 3,
        'justificativa': 'Passou dados da troca',
      },
      'postura_negociacao': {
        'dificuldade': 5,
        'justificativa': 'Prazo apertado',
      },
      'cordialidade': {'dificuldade': 1, 'justificativa': 'Educado'},
      'comprometimento': {
        'dificuldade': 4,
        'justificativa': 'Fotos prometidas para a noite',
      },
      'comportamentos_observados': [
        {'descricao': 'Citou prazo para fechar', 'efeito': 'facilitou'},
        {'descricao': 'Adiou o envio das fotos', 'efeito': 'dificultou'},
      ],
      'fatores_externos': ['Bônus da empresa até o fim do mês'],
      'leitura_imparcial': 'Cliente pronto para comprar: o próximo passo depende da proposta do vendedor.',
    },
    'indice_dificuldade_cliente': 3.2,
    'faixa_dificuldade_cliente': 'Baixa',
    'nota_geral': 8.4,
    'probabilidade_conversao': 78,
    'plano_acao_gestor': {
      'feedback_vendedor': 'Rafael, envie hoje a proposta com a troca estimada e já convide o Ricardo para um test drive no sábado.',
      'proximos_passos_sugeridos': [
        'Enviar proposta com a troca ainda hoje',
        'Agendar test drive para sábado',
        'Reforçar o prazo do bônus no fechamento',
      ],
    },
  },
};

Map<String, dynamic> _ranking(
  int posicao,
  int id,
  double nota,
  double prob,
  int leads,
) => {
  'posicao': posicao,
  'vendedor_id': id,
  'vendedor_nome': _vendedores[id],
  'ativo': true,
  'leads_auditados': leads,
  'nota_media': nota,
  'probabilidade_media': prob,
  'notas_criterios': {
    'agilidade': nota + .6,
    'rapport': nota + .2,
    'qualificacao': nota - .4,
    'contorno_objecoes': nota - .8,
    'conducao_fechamento': nota - .5,
    'comunicacao': nota + .3,
  },
  'atendimento': (_metricas()['por_vendedor'] as List)[id - 1],
};

ResponseBody _responder(RequestOptions r) {
  final p = r.uri.path.replaceFirst(RegExp(r'^.*/api/v1'), '');
  final q = r.uri.queryParameters;
  Object? corpo;
  if (p == '/auth/refresh' || p == '/me') {
    corpo = _sessao();
  } else if (p == '/metricas') {
    final hoje = DateTime.now();
    final desde = DateTime.tryParse(q['desde'] ?? '');
    corpo = _metricas(
      anterior: desde != null && hoje.difference(desde).inDays > 40,
    );
  } else if (p == '/leads') {
    var itens = _leads;
    if ((q['ha_mais_de'] ?? '').isNotEmpty) {
      itens = _leads.where((l) => l['aguardando_resposta'] == true).toList();
    }
    corpo = {'itens': itens, 'proximo_cursor': null};
  } else if (RegExp(r'^/leads/\d+$').hasMatch(p)) {
    corpo = {
      ..._leads.first,
      'ultima_auditoria': _auditoria,
      'outros_leads_mesmo_contato': [],
      // Recado ao vendedor (spec 31).
      'vendedor_whatsapp': '5548999990000',
      'espera_util_min': 42,
      'sla_resposta_min': 15,
    };
  } else if (p.endsWith('/recados')) {
    // Recado ao vendedor (spec 31, etapa 3): marcador no fim da conversa.
    corpo = {
      'itens': [
        {
          'id': 1,
          'usuario_id': 1,
          'usuario_nome': 'Marcos Ferreira',
          'vendedor_id': 1,
          'vendedor_nome': 'Rafael Lima',
          'texto':
              'Ele quer fechar até o fim do mês: mande a proposta com a troca.',
          'espera_min': 7,
          'criado_em': _ha(const Duration(minutes: 5)),
        },
      ],
      'proximo_cursor': null,
    };
  } else if (p.endsWith('/mensagens')) {
    corpo = {'itens': _conversa, 'proximo_cursor': null, 'ultimo_cursor': null};
  } else if (p.endsWith('/auditorias')) {
    corpo = {
      'itens': [_auditoria],
      'proximo_cursor': null,
    };
  } else if (RegExp(r'^/auditorias/\d+$').hasMatch(p)) {
    corpo = _auditoria;
  } else if (p.endsWith('/metricas') && p.startsWith('/leads/')) {
    corpo = {
      'tempo_primeira_resposta_seg': 240,
      'tempo_medio_resposta_seg': 270,
      'tempo_max_resposta_seg': 600,
      'respostas': 3,
      'respostas_fora_sla': 0,
      'aguardando_resposta': true,
      'tempo_sem_resposta_seg': 720,
      'total_mensagens_lead': 4,
      'total_mensagens_vendedor': 2,
      'vendedor_fez_followup': false,
      'sla_resposta_seg': 900,
    };
  } else if (p == '/vendedores/ranking') {
    corpo = {
      'itens': [
        _ranking(1, 1, 8.7, 71, 18),
        _ranking(2, 2, 8.2, 66, 15),
        _ranking(3, 4, 7.6, 58, 9),
        _ranking(4, 3, 6.9, 49, 12),
      ],
      'proximo_cursor': null,
    };
  } else if (p == '/vendedores') {
    corpo = {
      'itens': [
        for (final v in _vendedores.entries)
          {
            'id': v.key,
            'nome': v.value,
            'telefone': '',
            'email': '',
            'ativo': true,
          },
      ],
      'proximo_cursor': null,
    };
  } else {
    // ignore: avoid_print
    print('mock sem resposta para $p');
    return respostaErro(404, 'NAO_ENCONTRADO');
  }
  return respostaJson(200, corpo);
}

// ---------- captura ----------

Future<void> _carregarFontes() async {
  Future<void> carregar(String familia, List<String> arquivos) async {
    final l = FontLoader(familia);
    for (final a in arquivos) {
      l.addFont(Future.value(ByteData.sublistView(File(a).readAsBytesSync())));
    }
    await l.load();
  }

  await carregar('Inter', [
    for (final p in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold'])
      'assets/fontes/Inter-$p.ttf',
  ]);
  final flutter =
      Platform.environment['FLUTTER_ROOT'] ??
      '${Platform.environment['HOME']}/flutter';
  final fontes = '$flutter/bin/cache/artifacts/material_fonts';
  await carregar('MaterialIcons', ['$fontes/MaterialIcons-Regular.otf']);
  await carregar('Roboto', [
    '$fontes/Roboto-Regular.ttf',
    '$fontes/Roboto-Medium.ttf',
  ]);
}

Future<void> _esperar(WidgetTester tester, [int vezes = 20]) async {
  for (var i = 0; i < vezes; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Sufixo do arquivo: as telas escuras mantêm o nome usado pelo site, e as
/// claras ganham "-claro".
var _sufixo = '';

Future<void> _foto(WidgetTester tester, String nome) async {
  await _esperar(tester, 10);
  await expectLater(
    find.byType(App),
    matchesGoldenFile('saida/$nome$_sufixo.png'),
  );
}

void main() {
  setUpAll(_carregarFontes);

  for (final brilho in [Brightness.dark, Brightness.light]) {
    testWidgets('telas do app para o site (${brilho.name})', (tester) async {
      _sufixo = brilho == Brightness.light ? '-claro' : '';
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.platformBrightnessTestValue = brilho;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final api = ClienteApi(
        armazenamento: ArmazenamentoMemoria('refresh'),
        urlBase: 'http://mock',
        adaptador: AdaptadorFalso(_responder),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [clienteApiProvider.overrideWithValue(api)],
          child: const App(),
        ),
      );
      await _esperar(tester, 40);
      await _foto(tester, 'painel');

      // Ranking da meta de resposta (spec 35).
      await tester.tap(find.text('Respostas dentro da meta'));
      await _esperar(tester);
      await _foto(tester, 'ranking-meta');
      Navigator.of(tester.element(find.text('Ranking da meta de resposta')))
          .pop();
      await _esperar(tester);

      // Fila "Sem resposta há mais de", com o recado ao vendedor (spec 31).
      await tester.scrollUntilVisible(
        find.byTooltip('Avisar o vendedor sobre Ricardo Almeida'),
        400,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
      await _foto(tester, 'painel-fila');

      await tester.tap(find.text('Leads').last);
      await _esperar(tester);
      await _foto(tester, 'leads');

      await tester.tap(find.text('Ricardo Almeida').first);
      await _esperar(tester);
      await _foto(tester, 'conversa');

      // Recado ao vendedor (spec 31).
      await tester.tap(find.byType(BotaoRecado));
      await _esperar(tester);
      await tester.tap(find.text('Ofereça um test drive.'));
      await _esperar(tester);
      await _foto(tester, 'recado');
      Navigator.of(tester.element(find.byType(FolhaRecado))).pop();
      await _esperar(tester);

      await tester.tap(find.text('Auditorias').first);
      await _esperar(tester);
      await tester.tap(find.byIcon(Icons.chevron_right).last);
      await _esperar(tester);
      await _foto(tester, 'auditoria');

      await tester.drag(find.byType(Scrollable).first, const Offset(0, -1650));
      await _esperar(tester);
      await _foto(tester, 'auditoria-plano');

      GoRouter.of(tester.element(find.byType(Scaffold).last)).go('/atuacao');
      await _esperar(tester);
      await _foto(tester, 'atuacao');

      // Hexágono das notas (spec 40).
      await tester.tap(find.byTooltip('Mostrar os critérios').first);
      await _esperar(tester);
      await tester.tap(find.text('Hexágono').first);
      await _esperar(tester);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -140));
      await _esperar(tester);
      await _foto(tester, 'atuacao-hexagono');
    });
  }
}
