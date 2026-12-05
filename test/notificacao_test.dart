import 'package:app_gerenciador_tarefas/models/tarefa.dart';
import 'package:app_gerenciador_tarefas/services/servico_notificacao.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Sábado, 5/12/2026, 8h.
  final agora = DateTime(2026, 12, 5, 8);

  RegistroStatus registro(StatusTarefa s) => RegistroStatus(
      status: s, registradoEm: agora, justificativa: 'motivo qualquer');

  List<String> momentos(List<LembretePlanejado> l) => [
        for (final x in l)
          '${chaveDia(x.momento)} ${x.momento.hour}:${x.momento.minute}${x.previo ? ' prévio' : ''}'
      ];

  test('diária não avisa nos dias concluídos nem nos não concluídos', () {
    final t = Tarefa(
      id: 1,
      titulo: 'Academia',
      data: DateTime(2026, 12, 1),
      hora: const TimeOfDay(hour: 18, minute: 0),
      recorrencia: Recorrencia.diaria,
      lembreteMinutos: 0,
      registros: {
        '2026-12-05': registro(StatusTarefa.concluida),
        '2026-12-06': registro(StatusTarefa.naoConcluida),
      },
    );
    final l = ServicoNotificacao.planejar([t], agora, horizonteDias: 3);
    expect(momentos(l), ['2026-12-07 18:0', '2026-12-08 18:0']);
  });

  test('semanal respeita os dias da semana e pula o dia resolvido', () {
    final t = Tarefa(
      id: 1,
      titulo: 'Inglês',
      data: DateTime(2026, 11, 30),
      hora: const TimeOfDay(hour: 19, minute: 30),
      recorrencia: Recorrencia.semanal,
      diasSemana: {1, 3}, // segunda e quarta
      lembreteMinutos: 30,
      registros: {'2026-12-07': registro(StatusTarefa.concluida)},
    );
    final l = ServicoNotificacao.planejar([t], agora, horizonteDias: 7);
    expect(momentos(l), ['2026-12-09 19:0 prévio', '2026-12-09 19:30']);
  });

  test('única já resolvida não gera lembrete; pendente gera os dois', () {
    final resolvida = Tarefa(
      id: 1,
      titulo: 'Dentista',
      data: DateTime(2026, 12, 5),
      hora: const TimeOfDay(hour: 14, minute: 0),
      registros: {'2026-12-05': registro(StatusTarefa.naoConcluida)},
    );
    final pendente = Tarefa(
      id: 2,
      titulo: 'Reunião',
      data: DateTime(2026, 12, 5),
      hora: const TimeOfDay(hour: 10, minute: 0),
      lembreteMinutos: 15,
    );
    final l = ServicoNotificacao.planejar([resolvida, pendente], agora);
    expect(momentos(l), ['2026-12-05 9:45 prévio', '2026-12-05 10:0']);
  });

  test('ignora horários passados, tarefas sem horário e lembrete desligado',
      () {
    final passou = Tarefa(
        id: 1,
        titulo: 'Café',
        data: DateTime(2026, 12, 5),
        hora: const TimeOfDay(hour: 7, minute: 0));
    final semHora = Tarefa(id: 2, titulo: 'Ler', data: DateTime(2026, 12, 5));
    final desligado = Tarefa(
        id: 3,
        titulo: 'Ligar',
        data: DateTime(2026, 12, 5),
        hora: const TimeOfDay(hour: 20, minute: 0),
        notificar: false);
    expect(ServicoNotificacao.planejar([passou, semHora, desligado], agora),
        isEmpty);
  });

  test('respeita o limite, mantendo os lembretes mais próximos', () {
    final t = Tarefa(
      id: 1,
      titulo: 'Remédio',
      data: DateTime(2026, 12, 1),
      hora: const TimeOfDay(hour: 9, minute: 0),
      recorrencia: Recorrencia.diaria,
      lembreteMinutos: 0,
    );
    final l = ServicoNotificacao.planejar([t], agora, limite: 3);
    expect(momentos(l), ['2026-12-05 9:0', '2026-12-06 9:0', '2026-12-07 9:0']);
  });
}
