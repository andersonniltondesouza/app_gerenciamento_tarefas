import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/repositorio_tarefas.dart';
import '../models/projeto.dart';
import '../models/tarefa.dart';
import 'cartao_tarefa.dart';
import 'dialogo_projeto.dart';
import 'editor_tarefa.dart';
import 'folha_inferior.dart';
import 'seletor_status.dart';

/// Visão de um projeto: tarefas a fazer, concluídas e não concluídas.
class TelaProjeto extends StatefulWidget {
  const TelaProjeto(
      {super.key, required this.repositorio, required this.projeto});

  final RepositorioTarefas repositorio;
  final Projeto projeto;

  @override
  State<TelaProjeto> createState() => _TelaProjetoState();
}

class _TelaProjetoState extends State<TelaProjeto> {
  RepositorioTarefas get _repo => widget.repositorio;

  // O nome pode mudar se o projeto for renomeado por aqui.
  late String _nome = widget.projeto.nome;

  Future<void> _novaTarefa() async {
    final r = await abrirEditorTarefa(context,
        repositorio: _repo, dia: soData(DateTime.now()), projetoInicial: _nome);
    if (r != null && !r.excluir) await _repo.salvar(r.tarefa);
  }

  Future<void> _editarTarefa(Ocorrencia o) async {
    final r = await abrirEditorTarefa(context,
        repositorio: _repo, tarefa: o.tarefa, dia: o.dia);
    if (r == null) return;
    if (!r.excluir) {
      await _repo.salvar(r.tarefa);
      return;
    }
    await _repo.remover(r.tarefa.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('"${r.tarefa.titulo}" excluída'),
        action: SnackBarAction(
            label: 'Desfazer', onPressed: () => _repo.salvar(r.tarefa)),
      ));
  }

  Future<void> _mudarStatus(Ocorrencia o) async {
    final escolha =
        await abrirSeletorStatus(context, tarefa: o.tarefa, dia: o.dia);
    if (escolha == null) return;
    await _repo.definirStatus(o.tarefa, o.dia, escolha.status,
        justificativa: escolha.justificativa);
  }

  Future<void> _editarProjeto() async {
    final atual = _repo.projetoPorNome(_nome);
    if (atual == null) return;
    final salvo = await abrirDialogoProjeto(context, _repo, projeto: atual);
    if (salvo != null) setState(() => _nome = salvo.nome);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _repo,
      builder: (context, _) {
        final projeto = _repo.projetoPorNome(_nome) ?? widget.projeto;
        final visao = _repo.visaoDoProjeto(_nome);
        final abas = [
          ('A fazer', visao.aFazer, Icons.pending_actions_rounded),
          ('Concluídas', visao.concluidas, Icons.check_circle_outline_rounded),
          ('Não concluídas', visao.naoConcluidas, Icons.cancel_outlined),
        ];

        return DefaultTabController(
          length: abas.length,
          child: Scaffold(
            appBar: AppBar(
              title: Row(
                children: [
                  Icon(Icons.folder_rounded, color: projeto.corVisual),
                  const SizedBox(width: 10),
                  Expanded(child: Text(_nome, overflow: TextOverflow.ellipsis)),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'Editar projeto',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: _editarProjeto,
                ),
              ],
              // Abas fixas: as três ficam visíveis mesmo em telas estreitas.
              bottom: TabBar(
                labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                tabs: [
                  for (final (rotulo, lista, _) in abas)
                    Tab(
                      height: 58,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${lista.length}',
                              style: const TextStyle(
                                  fontSize: 18, fontWeight: FontWeight.w800)),
                          Text(rotulo,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 12.5)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            floatingActionButton: FloatingActionButton.extended(
              onPressed: _novaTarefa,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Nova tarefa'),
            ),
            body: Column(
              children: [
                _Resumo(visao: visao),
                Expanded(
                  child: TabBarView(
                    children: [
                      for (final (rotulo, lista, icone) in abas)
                        _lista(context, lista, rotulo, icone),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _lista(BuildContext context, List<Ocorrencia> ocorrencias,
      String rotulo, IconData icone) {
    final cores = Theme.of(context).colorScheme;
    if (ocorrencias.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(32, 0, 32, espacoFinalLista(context)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icone, size: 48, color: cores.outline),
              const SizedBox(height: 10),
              Text('Nenhuma tarefa em "$rotulo"',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cores.onSurfaceVariant)),
            ],
          ),
        ),
      );
    }

    final agora = DateTime.now();
    final hoje = soData(agora);
    final formato = DateFormat("EEE, d 'de' MMM", 'pt_BR');
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(16, 12, 16, espacoFinalLista(context)),
      itemCount: ocorrencias.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final o = ocorrencias[i];
        final momento = o.tarefa.momentoEm(o.dia);
        final atrasada = o.dia.isBefore(hoje) ||
            (momento != null && momento.isBefore(agora));
        final rotuloDia = o.dia == hoje
            ? 'Hoje'
            : o.dia == hoje.add(const Duration(days: 1))
                ? 'Amanhã'
                : formato.format(o.dia);
        return CartaoTarefa(
          tarefa: o.tarefa,
          registro: o.tarefa.registroEm(o.dia),
          atrasada: atrasada,
          rotuloDia: atrasada && !o.tarefa.resolvidaEm(o.dia)
              ? '$rotuloDia · atrasada'
              : rotuloDia,
          justificativaCompleta: true,
          aoMudarStatus: () => _mudarStatus(o),
          aoTocar: () => _editarTarefa(o),
        );
      },
    );
  }
}

/// Taxa de conclusão do projeto (as contagens ficam nas abas).
class _Resumo extends StatelessWidget {
  const _Resumo({required this.visao});

  final VisaoProjeto visao;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final texto = Theme.of(context).textTheme;
    final feitas = visao.concluidas.length;
    final registradas = feitas + visao.naoConcluidas.length;
    if (registradas == 0) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: feitas / registradas,
                    minHeight: 6,
                    color: StatusTarefa.concluida.cor(cores),
                    backgroundColor: StatusTarefa.naoConcluida
                        .cor(cores)
                        .withValues(alpha: 0.35),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${(feitas * 100 / registradas).round()}% das tarefas com status foram concluídas',
                  style:
                      texto.labelSmall?.copyWith(color: cores.onSurfaceVariant),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
