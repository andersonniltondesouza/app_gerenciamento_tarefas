import 'package:app_gerenciador_tarefas/models/tarefa.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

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
        id: 1,
        titulo: 'x',
        data: DateTime(2026, 10, 19),
        recorrencia: Recorrencia.semanal,
        diasSemana: {1, 3, 5});
    expect(semanal.proximasDatas(DateTime(2026, 10, 19), limite: 3).toList(), [
      DateTime(2026, 10, 19),
      DateTime(2026, 10, 21),
      DateTime(2026, 10, 23)
    ]);

    // 13/10/2026 = 2ª terça-feira de outubro
    final mensal = Tarefa(
        id: 2,
        titulo: 'y',
        data: DateTime(2026, 10, 13),
        recorrencia: Recorrencia.mensal);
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
        '2026-11-02': RegistroStatus(
            status: StatusTarefa.concluida,
            registradoEm: DateTime(2026, 11, 2, 10)),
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
    expect(copia.registroEm(DateTime(2026, 11, 3))!.justificativa,
        'Cliente remarcou');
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

  test('formata a duração em horas e minutos', () {
    expect(formatarDuracao(15), '15 min');
    expect(formatarDuracao(60), '1 h');
    expect(formatarDuracao(90), '1 h 30 min');
    expect(formatarDuracao(125), '2 h 5 min');
  });

  test('converte a duração antiga em horas para minutos', () {
    Tarefa ler(Object? duracao) => Tarefa.fromJson(
        {'id': 1, 'titulo': 'x', 'data': '2026-11-08', 'duracao': duracao});
    expect(ler('1.5').duracaoMinutos, 90);
    expect(ler('0,25').duracaoMinutos, 15);
    expect(ler('2').duracaoMinutos, 120);
    expect(ler('').duracaoMinutos, 0);
    expect(ler('abc').duracaoMinutos, 0);
    expect(ler(null).duracaoMinutos, 0);

    final nova = Tarefa.fromJson(ler('1.5').toJson());
    expect(nova.duracaoMinutos, 90);
    expect(nova.toJson().containsKey('duracao'), isFalse);
  });

  test('calcula o horário de término, inclusive passando da meia-noite', () {
    Tarefa com(int h, int m, int dur) => Tarefa(
        id: 1,
        titulo: 'x',
        data: DateTime(2026, 11, 8),
        hora: TimeOfDay(hour: h, minute: m),
        duracaoMinutos: dur);
    expect(com(9, 0, 45).horaFimTexto, '09:45');
    expect(com(23, 30, 90).horaFimTexto, '01:00');
    expect(com(9, 0, 0).horaFimTexto, isNull);
  });

  test('mensal começando na 5ª semana repete na última do mês', () {
    // 29/12/2026 = 5ª (e última) terça de dezembro.
    final t = Tarefa(
        id: 1,
        titulo: 'Fechamento',
        data: DateTime(2026, 12, 29),
        recorrencia: Recorrencia.mensal);
    expect(t.proximasDatas(DateTime(2026, 12, 29), limite: 3).toList(), [
      DateTime(2026, 12, 29),
      DateTime(2027, 1, 26), // janeiro só tem 4 terças
      DateTime(2027, 2, 23),
    ]);
    expect(t.descricaoRecorrencia, 'Todo mês · última terça-feira');
  });

  test('chaveDia formata com zeros à esquerda', () {
    expect(chaveDia(DateTime(2026, 1, 5)), '2026-01-05');
    expect(chaveDia(DateTime(2026, 12, 31, 23, 59)), '2026-12-31');
  });
}
