import 'package:flutter/material.dart';

import '../data/repositorio_tarefas.dart';
import '../models/projeto.dart';
import 'dialogo_projeto.dart';
import 'folha_inferior.dart';
import 'tela_projeto.dart';

class TelaProjetos extends StatelessWidget {
  const TelaProjetos({super.key, required this.repositorio});

  final RepositorioTarefas repositorio;

  Future<void> _excluir(BuildContext context, Projeto projeto) async {
    final vinculadas = repositorio.quantidadeDeTarefas(projeto.nome);
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Excluir "${projeto.nome}"?'),
        content: Text(vinculadas == 0
            ? 'Nenhuma tarefa está vinculada a este projeto.'
            : vinculadas == 1
                ? 'A tarefa vinculada continuará existindo, mas sem projeto.'
                : 'As $vinculadas tarefas vinculadas continuarão existindo, mas sem projeto.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Excluir')),
        ],
      ),
    );
    if (confirmou == true) await repositorio.removerProjeto(projeto);
  }

  static String _tarefas(int n) => n == 1 ? '1 tarefa' : '$n tarefas';

  String _resumo(String projeto, int qtd) {
    final v = repositorio.visaoDoProjeto(projeto);
    return [
      _tarefas(qtd),
      if (v.aFazer.isNotEmpty) '${v.aFazer.length} a fazer',
      if (v.concluidas.isNotEmpty)
        '${v.concluidas.length} concluída${v.concluidas.length > 1 ? 's' : ''}',
      if (v.naoConcluidas.isNotEmpty)
        '${v.naoConcluidas.length} não concluída${v.naoConcluidas.length > 1 ? 's' : ''}',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final texto = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Projetos')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => abrirDialogoProjeto(context, repositorio),
        icon: const Icon(Icons.create_new_folder_outlined),
        label: const Text('Novo projeto'),
      ),
      body: ListenableBuilder(
        listenable: repositorio,
        builder: (context, _) {
          final projetos = repositorio.projetos;
          if (projetos.isEmpty) {
            return Center(
              child: Padding(
                padding:
                    EdgeInsets.fromLTRB(32, 0, 32, espacoFinalLista(context)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.folder_open_rounded,
                        size: 56, color: cores.primary),
                    const SizedBox(height: 12),
                    Text('Nenhum projeto ainda',
                        style: texto.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                      'Crie projetos para agrupar suas tarefas e escolhê-los na hora de cadastrar.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: cores.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView.separated(
            padding: EdgeInsets.fromLTRB(16, 8, 16, espacoFinalLista(context)),
            itemCount: projetos.length,
            separatorBuilder: (_, __) => const SizedBox(height: 10),
            itemBuilder: (context, i) {
              final p = projetos[i];
              final qtd = repositorio.quantidadeDeTarefas(p.nome);
              return Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.fromLTRB(16, 6, 4, 6),
                  leading: CircleAvatar(
                    backgroundColor: p.corVisual.withValues(alpha: 0.18),
                    child: Icon(Icons.folder_rounded, color: p.corVisual),
                  ),
                  title: Text(p.nome,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle:
                      Text(qtd == 0 ? 'Sem tarefas' : _resumo(p.nome, qtd)),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          TelaProjeto(repositorio: repositorio, projeto: p),
                    ),
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (op) => op == 'editar'
                        ? abrirDialogoProjeto(context, repositorio, projeto: p)
                        : _excluir(context, p),
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'editar',
                        child: ListTile(
                            leading: Icon(Icons.edit_outlined),
                            title: Text('Editar')),
                      ),
                      PopupMenuItem(
                        value: 'excluir',
                        child: ListTile(
                            leading: Icon(Icons.delete_outline_rounded),
                            title: Text('Excluir')),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
