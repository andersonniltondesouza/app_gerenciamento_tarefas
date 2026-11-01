import 'package:app_gerenciador_tarefas/models/tarefa.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lê o formato salvo pela versão antiga', () {
    final t = Tarefa.fromJson({
      'id': 1729700000000,
      'titulo': 'Academia',
      'data': '2026-10-20',
      'hora': '07:30',
      'recorrencia': 'Semanal',
      'diaSemana': '2',
    });
    expect(t.hora, const TimeOfDay(hour: 7, minute: 30));
    expect(t.diasSemana, {2});
    expect(t.lembreteMinutos, 60);
    expect(t.ocorreEm(DateTime(2026, 10, 27)), isTrue); // terça
    expect(t.ocorreEm(DateTime(2026, 10, 28)), isFalse);
  });

  test('semanal com vários dias e mensal pela n-ésima semana', () {
    final semanal = Tarefa(
        id: 1, titulo: 'x', data: DateTime(2026, 10, 19), recorrencia: Recorrencia.semanal, diasSemana: {1, 3, 5});
    expect(semanal.proximasDatas(DateTime(2026, 10, 19), limite: 3).toList(),
        [DateTime(2026, 10, 19), DateTime(2026, 10, 21), DateTime(2026, 10, 23)]);

    // 13/10/2026 = 2ª terça-feira de outubro
    final mensal = Tarefa(id: 2, titulo: 'y', data: DateTime(2026, 10, 13), recorrencia: Recorrencia.mensal);
    expect(mensal.proximasDatas(DateTime(2026, 10, 14), limite: 2).toList(),
        [DateTime(2026, 11, 10), DateTime(2026, 12, 8)]);
  });

  test('ida e volta em JSON preserva os campos', () {
    final t = Tarefa(
      id: 3,
      titulo: 'Reunião',
      data: DateTime(2026, 11, 2),
      hora: const TimeOfDay(hour: 9, minute: 5),
      lembreteMinutos: 30,
      cor: 2,
      registros: {
        '2026-11-02': RegistroStatus(status: StatusTarefa.concluida, registradoEm: DateTime(2026, 11, 2, 10)),
        '2026-11-03': RegistroStatus(
            status: StatusTarefa.naoConcluida,
            registradoEm: DateTime(2026, 11, 3, 18),
            justificativa: 'Cliente remarcou'),
      },
    );
    final copia = Tarefa.fromJson(t.toJson());
    expect(copia.horaTexto, '09:05');
    expect(copia.lembreteMinutos, 30);
    expect(copia.cor, 2);
    expect(copia.concluidaEm(DateTime(2026, 11, 2)), isTrue);
    expect(copia.statusEm(DateTime(2026, 11, 3)), StatusTarefa.naoConcluida);
    expect(copia.registroEm(DateTime(2026, 11, 3))!.justificativa, 'Cliente remarcou');
    expect(copia.statusEm(DateTime(2026, 11, 4)), StatusTarefa.pendente);
    expect(copia.historico.first.key, '2026-11-03');
  });

  test('converte a lista "concluidas" da versão anterior em registros', () {
    final t = Tarefa.fromJson({
      'id': 4,
      'titulo': 'Estudar',
      'data': '2026-10-20',
      'concluidas': ['2026-10-21'],
    });
    expect(t.concluidaEm(DateTime(2026, 10, 21)), isTrue);
    expect(t.toJson().containsKey('concluidas'), isFalse);
  });
}
