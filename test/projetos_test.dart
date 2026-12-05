import 'dart:convert';

import 'package:app_gerenciador_tarefas/data/repositorio_tarefas.dart';
import 'package:app_gerenciador_tarefas/models/projeto.dart';
import 'package:app_gerenciador_tarefas/models/tarefa.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<RepositorioTarefas> repoCom(List<Tarefa> tarefas) async {
    SharedPreferences.setMockInitialValues({
      'minhas_tarefas': json.encode(tarefas.map((t) => t.toJson()).toList()),
    });
    final repo = RepositorioTarefas();
    await repo.carregar();
    return repo;
  }

  Tarefa tarefa(int id, String projeto) => Tarefa(
      id: id,
      titulo: 'T$id',
      data: DateTime(2026, 11, 8),
      projeto: projeto,
      cor: 2);

  test('importa projetos digitados nas tarefas antigas, sem duplicar',
      () async {
    final repo = await repoCom(
        [tarefa(1, 'Faculdade'), tarefa(2, 'faculdade'), tarefa(3, 'Casa')]);
    expect(repo.projetos.map((p) => p.nome), ['Casa', 'Faculdade']);
    expect(repo.projetoPorNome('Faculdade')!.cor, 2);
  });

  test('não aceita nome repetido', () async {
    final repo = await repoCom([]);
    expect(await repo.salvarProjeto(const Projeto(nome: 'Trabalho')), isNull);
    expect(
        await repo.salvarProjeto(const Projeto(nome: ' trabalho ')), isNotNull);
    expect(await repo.salvarProjeto(const Projeto(nome: '  ')), isNotNull);
  });

  test('renomear atualiza as tarefas vinculadas', () async {
    final repo = await repoCom(
        [tarefa(1, 'Casa'), tarefa(2, 'Casa'), tarefa(3, 'Outro')]);
    final casa = repo.projetoPorNome('Casa')!;
    expect(await repo.salvarProjeto(casa.copyWith(nome: 'Lar'), anterior: casa),
        isNull);
    expect(repo.quantidadeDeTarefas('Lar'), 2);
    expect(repo.quantidadeDeTarefas('Casa'), 0);
    expect(repo.projetoPorNome('Casa'), isNull);
  });

  test('excluir projeto mantém as tarefas sem projeto', () async {
    final repo = await repoCom([tarefa(1, 'Casa'), tarefa(2, 'Outro')]);
    await repo.removerProjeto(repo.projetoPorNome('Casa')!);
    expect(repo.tarefas.length, 2);
    expect(repo.tarefas.firstWhere((t) => t.id == 1).projeto, '');
    expect(repo.projetos.map((p) => p.nome), ['Outro']);
  });

  test('projetos ficam salvos entre aberturas do app', () async {
    final repo = await repoCom([]);
    await repo.salvarProjeto(const Projeto(nome: 'Academia', cor: 4));
    final reaberto = RepositorioTarefas();
    await reaberto.carregar();
    expect(reaberto.projetoPorNome('academia')!.cor, 4);
  });

  test('visão do projeto separa a fazer, concluídas e não concluídas',
      () async {
    final agora = DateTime(2026, 11, 10, 12); // terça
    final diaria = Tarefa(
      id: 1,
      titulo: 'Ler',
      data: DateTime(2026, 11, 7),
      recorrencia: Recorrencia.diaria,
      projeto: 'Estudos',
      registros: {
        '2026-11-07': RegistroStatus(
            status: StatusTarefa.concluida,
            registradoEm: DateTime(2026, 11, 7)),
        '2026-11-08': RegistroStatus(
            status: StatusTarefa.naoConcluida,
            registradoEm: DateTime(2026, 11, 8),
            justificativa: 'Viagem'),
      },
    );
    final unica = Tarefa(
        id: 2,
        titulo: 'Prova',
        data: DateTime(2026, 11, 20),
        projeto: 'Estudos');
    final unicaFeita = Tarefa(
      id: 3,
      titulo: 'Trabalho',
      data: DateTime(2026, 11, 5),
      projeto: 'Estudos',
      registros: {
        '2026-11-05': RegistroStatus(
            status: StatusTarefa.concluida,
            registradoEm: DateTime(2026, 11, 5)),
      },
    );
    final outroProjeto = Tarefa(
        id: 4,
        titulo: 'Mercado',
        data: DateTime(2026, 11, 10),
        projeto: 'Casa');

    final repo = await repoCom([diaria, unica, unicaFeita, outroProjeto]);
    final v = repo.visaoDoProjeto('Estudos', agora: agora);

    String nome(Ocorrencia o) => '${o.tarefa.titulo} ${chaveDia(o.dia)}';
    // dia 9 ficou sem status (atrasado), dia 10 é hoje, a prova é dia 20
    expect(v.aFazer.map(nome),
        ['Ler 2026-11-09', 'Ler 2026-11-10', 'Prova 2026-11-20']);
    expect(v.concluidas.map(nome), ['Ler 2026-11-07', 'Trabalho 2026-11-05']);
    expect(v.naoConcluidas.map(nome), ['Ler 2026-11-08']);
    expect(
        v.naoConcluidas.single.tarefa
            .registroEm(DateTime(2026, 11, 8))!
            .justificativa,
        'Viagem');
  });

  test('a fazer mostra só os últimos 30 dias de atraso', () async {
    final antiga = Tarefa(
        id: 1,
        titulo: 'Diária',
        data: DateTime(2026, 1, 1),
        recorrencia: Recorrencia.diaria,
        projeto: 'P');
    final repo = await repoCom([antiga]);
    final v = repo.visaoDoProjeto('P', agora: DateTime(2026, 11, 10, 8));
    expect(v.aFazer.length, 31); // 30 dias atrasados + hoje
    expect(v.aFazer.first.dia, DateTime(2026, 10, 11));
  });

  test('uma tarefa salva com defeito não apaga as outras ao salvar', () async {
    final boa = tarefa(1, 'Casa').toJson();
    final defeituosa = {'id': 2, 'titulo': 'X', 'hora': 'ab:cd'};
    SharedPreferences.setMockInitialValues({
      'minhas_tarefas': json.encode([boa, defeituosa]),
    });
    final repo = RepositorioTarefas();
    await repo.carregar();
    expect(repo.tarefas.map((t) => t.id), [1]);

    await repo.salvar(tarefa(3, 'Casa'));
    final salvo = json.decode(
        (await SharedPreferences.getInstance()).getString('minhas_tarefas')!);
    expect(salvo, hasLength(3));
    expect(salvo, contains(equals(defeituosa)));
  });

  test('texto salvo corrompido vira backup em vez de sumir', () async {
    SharedPreferences.setMockInitialValues({'minhas_tarefas': '[{quebrado'});
    final repo = RepositorioTarefas();
    await repo.carregar();
    await repo.salvar(tarefa(1, ''));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('minhas_tarefas_backup'), '[{quebrado');
  });
}
