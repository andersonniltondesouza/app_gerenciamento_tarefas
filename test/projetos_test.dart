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
}
