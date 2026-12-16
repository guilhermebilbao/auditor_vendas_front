import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:workmanager/workmanager.dart';

import '../../core/api/api_exception.dart';
import '../../core/api/cliente_api.dart';
import '../../core/api/pagina.dart';
import '../../core/sessao/armazenamento_token.dart';
import 'modelos.dart';

/// Número de clientes esperando resposta no ícone do app (spec 30, versão 1).
///
/// O Android tira o número do ícone de uma notificação do app: uma notificação
/// silenciosa ("3 clientes esperando resposta") carrega o número e some quando
/// a fila zera. Com o app fechado, uma tarefa periódica (a cada ~15 min, o
/// mínimo do Android) consulta o servidor. A versão com push está na spec 30.
///
/// No iOS o número no ícone (badge) é definido à parte: uma notificação local
/// com `badgeNumber` e nenhuma apresentação (sem banner, sem lista, sem som)
/// só troca o número. Não há consulta em segundo plano: o número acompanha o
/// Painel com o app aberto e fica parado com o app fechado.
///
/// O número é o mesmo do cartão do Painel no período padrão (30 dias):
/// `GET /metricas` sem período usa esse padrão no servidor.
class ContadorIcone {
  const ContadorIcone();

  static const tarefa = 'contador-esperando';
  static const _idNotificacao = 1;
  static const _icone = 'ic_notificacao';
  static final _notificacoes = FlutterLocalNotificationsPlugin();
  static bool _iniciado = false;

  static bool get _ehAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static bool get _ehIos =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static Future<void> _iniciar() async {
    if (_iniciado) return;
    await _notificacoes.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_icone),
        // A permissão é pedida em `ativar`, depois do login.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _iniciado = true;
  }

  /// Mostra [quantidade] no ícone; zero tira a notificação (e o número).
  Future<void> mostrar(int quantidade) => _seguro(() async {
    await _iniciar();
    if (_ehIos) {
      // Zero também passa por aqui: cancelar a notificação não tira o badge.
      await _notificacoes.show(
        id: _idNotificacao,
        notificationDetails: NotificationDetails(
          iOS: DarwinNotificationDetails(
            badgeNumber: quantidade < 0 ? 0 : quantidade,
            presentAlert: false,
            presentBanner: false,
            presentList: false,
            presentSound: false,
            presentBadge: true,
          ),
        ),
      );
      return;
    }
    if (quantidade <= 0) {
      await _notificacoes.cancel(id: _idNotificacao);
      return;
    }
    await _notificacoes.show(
      id: _idNotificacao,
      title: quantidade == 1
          ? '1 cliente esperando resposta'
          : '$quantidade clientes esperando resposta',
      body: 'Toque para abrir o Painel.',
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          'contador',
          'Clientes esperando resposta',
          channelDescription:
              'Mostra no ícone do app quantos clientes esperam resposta.',
          importance: Importance.low,
          priority: Priority.low,
          silent: true,
          onlyAlertOnce: true,
          showWhen: false,
          channelShowBadge: true,
          number: quantidade,
          icon: _icone,
        ),
      ),
    );
  });

  /// Depois do login: pede a permissão de notificação (Android 13+; no iOS,
  /// só a do número no ícone) e, no Android, agenda a consulta periódica.
  /// Agendar de novo não reinicia o relógio.
  Future<void> ativar() => _seguro(() async {
    await _iniciar();
    if (_ehIos) {
      await _notificacoes
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >()
          ?.requestPermissions(badge: true);
      return;
    }
    await _notificacoes
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    await Workmanager().registerPeriodicTask(
      tarefa,
      tarefa,
      frequency: const Duration(minutes: 15),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  });

  /// No logout (ou sessão perdida): para a consulta e tira o número.
  Future<void> desativar() => _seguro(() async {
    if (_ehAndroid) await Workmanager().cancelByUniqueName(tarefa);
    await mostrar(0);
  });

  /// O contador nunca derruba o app: plugin ausente (testes, web) ou falha
  /// do sistema só deixam o número desatualizado.
  static Future<void> _seguro(Future<void> Function() acao) async {
    if (!_ehAndroid && !_ehIos) return;
    try {
      await acao();
    } catch (e) {
      debugPrint('ContadorIcone: $e');
    }
  }
}

final contadorIconeProvider = Provider<ContadorIcone>(
  (ref) => const ContadorIcone(),
);

/// Clientes esperando resposta no período padrão do Painel (30 dias).
Future<int> consultarEsperando(ClienteApi api) async {
  final resposta = await api.get('/metricas');
  return MetricasAgregadas.deJson(mapa(resposta.data))
      .total
      .leadsAguardandoResposta;
}

/// Ponto de entrada da tarefa em segundo plano (outro isolate, sem Riverpod).
@pragma('vm:entry-point')
void despachanteContador() {
  Workmanager().executeTask((tarefa, _) async {
    WidgetsFlutterBinding.ensureInitialized();
    const contador = ContadorIcone();
    try {
      final api = ClienteApi(armazenamento: const ArmazenamentoSeguro());
      await contador.mostrar(await consultarEsperando(api));
    } on ApiException catch (e) {
      // Sessão encerrada: sem login não há número a mostrar.
      if (e.status == 401) await contador.desativar();
    } catch (e) {
      debugPrint('ContadorIcone (segundo plano): $e');
    }
    // `true` mesmo com falha de rede: a próxima rodada tenta de novo.
    return true;
  });
}
