import 'dart:async';
import 'dart:io' show Platform;

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/tarefa.dart';

/// Estado das permissões que afetam a entrega dos lembretes.
class StatusLembretes {
  const StatusLembretes({
    required this.notificacoes,
    required this.alarmesExatos,
    required this.semRestricaoBateria,
  });

  final bool notificacoes;
  final bool alarmesExatos;
  final bool semRestricaoBateria;

  bool get tudoOk => notificacoes && alarmesExatos && semRestricaoBateria;
}

/// Um lembrete a ser agendado: no horário da tarefa ou com aviso prévio.
typedef LembretePlanejado = ({Tarefa tarefa, DateTime momento, bool previo});

class ServicoNotificacao {
  // Canal novo: canais Android não podem ter a importância alterada depois de
  // criados, por isso o antigo ("canal_tarefas") é substituído.
  static const _canal = 'lembretes_tarefas';
  static const _canalAntigo = 'canal_tarefas';
  static const _sistema = MethodChannel('agenda/sistema');

  static bool get _suportado =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static Future<void> inicializar() async {
    if (!_suportado) return;
    await AwesomeNotifications().initialize(
      null, // ícone do app
      [
        NotificationChannel(
          channelKey: _canal,
          channelName: 'Lembretes de tarefas',
          channelDescription: 'Avisos das tarefas agendadas',
          defaultColor: const Color(0xFF8B7CF6),
          ledColor: const Color(0xFF8B7CF6),
          importance: NotificationImportance.Max,
          defaultPrivacy: NotificationPrivacy.Public,
          playSound: true,
          enableVibration: true,
          channelShowBadge: true,
          criticalAlerts: false,
        ),
      ],
    );
    await AwesomeNotifications().setListeners(onActionReceivedMethod: _aoTocar);
    unawaited(AwesomeNotifications().removeChannel(_canalAntigo));
  }

  @pragma('vm:entry-point')
  static Future<void> _aoTocar(ReceivedAction acao) async {}

  // ---------------------------------------------------------------- permissões

  static Future<StatusLembretes> status() async {
    if (!_suportado) {
      return const StatusLembretes(
          notificacoes: true, alarmesExatos: true, semRestricaoBateria: true);
    }
    final notificacoes = await AwesomeNotifications().isNotificationAllowed();
    final permitidas = await AwesomeNotifications().checkPermissionList(
      channelKey: _canal,
      permissions: [NotificationPermission.PreciseAlarms],
    );
    var bateria = true;
    if (Platform.isAndroid) {
      try {
        bateria =
            await _sistema.invokeMethod<bool>('ignorandoOtimizacaoBateria') ??
                true;
      } on PlatformException catch (_) {}
    }
    return StatusLembretes(
      notificacoes: notificacoes,
      alarmesExatos: permitidas.contains(NotificationPermission.PreciseAlarms),
      semRestricaoBateria: bateria,
    );
  }

  /// Pede as permissões automaticamente só uma vez. Depois disso, quem pede é
  /// o aviso vermelho da tela inicial, para não abrir diálogos do sistema a
  /// cada abertura do app quando você já recusou algo.
  static Future<void> solicitarNaPrimeiraAbertura() async {
    if (!_suportado) return;
    const chave = 'permissoes_pedidas';
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(chave) ?? false) return;
    await prefs.setBool(chave, true);
    await solicitarPermissoes();
  }

  /// Pede, em sequência, tudo o que ainda falta para os lembretes funcionarem.
  static Future<void> solicitarPermissoes() async {
    if (!_suportado) return;
    final atual = await status();
    if (!atual.notificacoes) {
      await AwesomeNotifications().requestPermissionToSendNotifications();
    }
    if (!atual.alarmesExatos) {
      await AwesomeNotifications().requestPermissionToSendNotifications(
        channelKey: _canal,
        permissions: [NotificationPermission.PreciseAlarms],
      );
    }
    if (!atual.semRestricaoBateria && Platform.isAndroid) {
      try {
        await _sistema.invokeMethod('pedirIgnorarOtimizacaoBateria');
      } on PlatformException catch (_) {}
    }
  }

  // ---------------------------------------------------------------- agendamento

  static Future<void> _fila = Future.value();

  /// Lista mais recente ainda não agendada (null = nada pendente).
  static List<Tarefa>? _pendente;

  /// Recria todos os agendamentos a partir da lista de tarefas. As chamadas são
  /// enfileiradas para que um cancelamento nunca se sobreponha a uma criação,
  /// e várias alterações seguidas viram um único reagendamento com a lista
  /// mais recente, em vez de recriar todos os alarmes a cada toque.
  static Future<void> reagendarTodas(List<Tarefa> tarefas) {
    // Sem notificações (web, testes) não há o que agendar. Retornar antes
    // também evita encadear na fila estática, que nos testes ficaria presa
    // ao relógio simulado de um teste já encerrado.
    if (!_suportado) return Future.value();
    final jaNaFila = _pendente != null;
    _pendente = List<Tarefa>.of(tarefas);
    if (!jaNaFila) {
      _fila = _fila.then((_) {
        final lista = _pendente!;
        _pendente = null;
        return _reagendar(lista);
      }).catchError((Object e) {
        debugPrint('Erro ao agendar notificações: $e');
      });
    }
    return _fila;
  }

  static Future<void> _reagendar(List<Tarefa> tarefas) async {
    if (!_suportado) return;
    await AwesomeNotifications().cancelAllSchedules();

    // IDs sequenciais: o Android exige IDs de 32 bits, e o ID da tarefa
    // (milissegundos desde 1970) não cabe nesse limite.
    var proximoId = 1;
    final agora = DateTime.now();

    Future<void> agendar(Tarefa t, NotificationCalendar quando,
        {required bool previo}) {
      final titulo =
          previo ? 'Em ${_texto(t.lembreteMinutos)}: ${t.titulo}' : t.titulo;
      final corpo = [
        if (!previo)
          'Está na hora · ${t.horaTexto}'
        else
          'Começa às ${t.horaTexto}',
        if (t.projeto.isNotEmpty) t.projeto,
      ].join(' · ');
      return AwesomeNotifications().createNotification(
        content: NotificationContent(
          id: proximoId++,
          channelKey: _canal,
          title: previo ? '⏳ $titulo' : '⏰ $titulo',
          body: corpo,
          category: NotificationCategory.Reminder,
          wakeUpScreen: true,
          color: t.corVisual,
          payload: {'tarefa': '${t.id}'},
        ),
        schedule: quando,
      );
    }

    for (final l
        in planejar(tarefas, agora, limite: Platform.isIOS ? 60 : 300)) {
      await agendar(l.tarefa, _pontual(l.momento), previo: l.previo);
    }
    debugPrint('Notificações agendadas: ${proximoId - 1}');
  }

  /// Lista os lembretes a agendar, do mais próximo ao mais distante.
  ///
  /// Cada ocorrência vira um agendamento próprio (em vez de uma repetição
  /// automática do sistema) para que dias já marcados como concluídos ou não
  /// concluídos não gerem aviso. Cobre [horizonteDias] à frente; o app
  /// reagenda ao abrir, ao voltar para a tela e a cada alteração.
  /// [limite] respeita o teto de alarmes do sistema (cerca de 500 no
  /// Android e 64 no iOS).
  static List<LembretePlanejado> planejar(
    List<Tarefa> tarefas,
    DateTime agora, {
    int horizonteDias = 14,
    int limite = 300,
  }) {
    final lista = <LembretePlanejado>[];
    for (final t in tarefas) {
      if (!t.notificar || t.hora == null) continue;
      for (final dia in t.proximasDatas(agora,
          limite: horizonteDias + 1, horizonteDias: horizonteDias)) {
        if (t.resolvidaEm(dia)) continue;
        final momento = t.momentoEm(dia)!;
        if (momento.isAfter(agora)) {
          lista.add((tarefa: t, momento: momento, previo: false));
        }
        if (t.lembreteMinutos > 0) {
          final antes = momento.subtract(Duration(minutes: t.lembreteMinutos));
          if (antes.isAfter(agora)) {
            lista.add((tarefa: t, momento: antes, previo: true));
          }
        }
      }
    }
    lista.sort((a, b) => a.momento.compareTo(b.momento));
    return lista.take(limite).toList();
  }

  static NotificationCalendar _pontual(DateTime momento) =>
      NotificationCalendar(
        year: momento.year,
        month: momento.month,
        day: momento.day,
        hour: momento.hour,
        minute: momento.minute,
        second: 0,
        millisecond: 0,
        allowWhileIdle: true,
        preciseAlarm: true,
      );

  static String _texto(int minutos) =>
      minutos < 60 ? '$minutos min' : '${minutos ~/ 60} h';

  /// Dispara uma notificação de teste daqui a [segundos], útil para conferir
  /// se o aparelho está entregando os lembretes.
  static Future<void> testar({int segundos = 10}) async {
    if (!_suportado) return;
    final quando = DateTime.now().add(Duration(seconds: segundos));
    await AwesomeNotifications().createNotification(
      content: NotificationContent(
        id: 0,
        channelKey: _canal,
        title: '🔔 Teste de lembrete',
        body: 'Se você está vendo isto, as notificações estão funcionando!',
        category: NotificationCategory.Reminder,
        wakeUpScreen: true,
      ),
      schedule: NotificationCalendar.fromDate(
          date: quando, allowWhileIdle: true, preciseAlarm: true),
    );
  }
}
